"""Celery tasks for compliance scanning."""

import asyncio
import json
from datetime import datetime
from pathlib import Path

from worker.celery_app import celery_app
from worker.config import settings
from worker.db import (
    get_db_session,
    get_scan,
    get_pending_scan_results,
    update_scan_status,
    increment_scan_count,
    update_scan_result,
    finalize_scan_if_complete,
)
from worker.policy_result import (
    DEFAULT_MESSAGES,
    INVALID_RESULT_MESSAGE,
    resolve_policy_result,
)


def load_metadata(framework: str, benchmark: str, version: str) -> dict:
    """Load control metadata from the policies directory.

    Args:
        framework: Framework name (e.g., "cis")
        benchmark: Benchmark slug (e.g., "microsoft-365-foundations")
        version: Version (e.g., "v3.1.0")

    Returns:
        The metadata dict containing controls list.
    """
    metadata_path = (
        Path(settings.POLICIES_DIR) / framework / benchmark / version / "metadata.json"
    )
    if not metadata_path.exists():
        raise FileNotFoundError(f"Metadata not found: {metadata_path}")

    with open(metadata_path, encoding="utf-8") as f:
        return json.load(f)


def get_control_metadata(metadata: dict, control_id: str) -> dict | None:
    """Get control metadata by control_id from the metadata dict."""
    for control in metadata.get("controls", []):
        if control["control_id"] == control_id:
            return control
    return None


@celery_app.task(name="worker.tasks.run_scan")
def run_scan(scan_id: int) -> dict:
    """Orchestrator task: Dispatches control evaluation tasks.

    This task:
    1. Updates scan status to "running"
    2. Gets pending ScanResult records
    3. Dispatches evaluate_control tasks for each pending result
    4. Returns immediately (fire-and-forget)

    Each evaluate_control task writes results directly to PostgreSQL.
    The last task to complete will finalize the scan.

    Args:
        scan_id: The scan ID to process

    Returns:
        Summary dict with dispatch info
    """
    with get_db_session() as session:
        # Get scan details
        scan = get_scan(session, scan_id)
        if not scan:
            raise ValueError(f"Scan {scan_id} not found")

        # Update status to running
        update_scan_status(session, scan_id, status="running")
        session.commit()

        # Get pending scan results (controls that need to be evaluated)
        pending_results = get_pending_scan_results(session, scan_id)

    total_pending = len(pending_results)

    if total_pending == 0:
        # No controls to evaluate - scan was created with all controls skipped
        with get_db_session() as session:
            update_scan_status(
                session,
                scan_id,
                status="completed",
                finished_at=datetime.utcnow(),
                compliance_score=None,
            )
            session.commit()
        return {"scan_id": scan_id, "status": "completed", "total_pending": 0}

    # Load metadata to get control details
    metadata = load_metadata(scan["framework"], scan["benchmark"], scan["version"])

    # Build credentials dict for passing to tasks
    credentials = {
        "tenant_id": scan["tenant_id"],
        "client_id": scan["client_id"],
        "client_secret": scan["client_secret"],
    }

    # Dispatch all tasks for parallel execution (fire-and-forget)
    dispatched = 0
    skipped = 0

    for result in pending_results:
        control = get_control_metadata(metadata, result["control_id"])
        if not control:
            # Control not found in metadata (possible ID format mismatch)
            with get_db_session() as session:
                update_scan_result(
                    session,
                    result_id=result["id"],
                    status="error",
                    message=f"Control {result['control_id']} not found in metadata",
                )
                increment_scan_count(session, scan_id, "error")
                session.commit()
            continue

        # Check automation_status before dispatching
        status = control.get("automation_status", "ready")
        collector_id = control.get("data_collector_id") or ""

        if status == "ready":
            # Optional fast-scan mode: allow skipping slow PowerShell-based controls only when
            # explicitly disabled via ENABLE_POWERSHELL_CONTROLS=false.
            if (
                settings.ENABLE_POWERSHELL_CONTROLS is False
                and collector_id.startswith(
                    ("exchange.", "compliance.", "teams.", "sharepoint.pnp.")
                )
                and not collector_id.startswith("exchange.dns.")
            ):
                with get_db_session() as session:
                    update_scan_result(
                        session,
                        result_id=result["id"],
                        status="skipped",
                        message="Skipped (fast scan): PowerShell-based controls disabled (ENABLE_POWERSHELL_CONTROLS=false).",
                    )
                    increment_scan_count(session, scan_id, "skipped")
                    session.commit()
                skipped += 1
                continue

            # Verify collector exists before dispatching
            if not control.get("data_collector_id"):
                with get_db_session() as session:
                    update_scan_result(
                        session,
                        result_id=result["id"],
                        status="error",
                        message="Control marked ready but has no data_collector_id",
                    )
                    increment_scan_count(session, scan_id, "error")
                    session.commit()
                continue

            evaluate_control.delay(
                scan_id=scan_id,
                result_id=result["id"],
                control=control,
                credentials=credentials,
                framework=scan["framework"],
                benchmark=scan["benchmark"],
                version=scan["version"],
            )
            dispatched += 1
        elif status == "manual":
            with get_db_session() as session:
                update_scan_result(
                    session,
                    result_id=result["id"],
                    status="not_assessable",
                    message="This control requires manual assessment.",
                )
                increment_scan_count(session, scan_id, "not_assessable")
        else:
            # Skip non-ready controls (deferred, blocked, not_started)
            with get_db_session() as session:
                update_scan_result(
                    session,
                    result_id=result["id"],
                    status="skipped",
                    message=f"Control {status}: {control.get('notes') or 'Not yet automatable'}",
                )
                increment_scan_count(session, scan_id, "skipped")
                session.commit()
            skipped += 1

    # If no tasks were dispatched, finalize the scan immediately
    # (all controls were skipped due to automation_status)
    if dispatched == 0:
        with get_db_session() as session:
            finalize_scan_if_complete(session, scan_id)
            session.commit()
        return {
            "scan_id": scan_id,
            "status": "completed",
            "dispatched": dispatched,
            "skipped": skipped,
        }

    # Return immediately - don't wait for results
    # Each evaluate_control task will update PostgreSQL directly
    # The last task to complete will finalize the scan
    return {
        "scan_id": scan_id,
        "status": "running",
        "dispatched": dispatched,
        "skipped": skipped,
    }


@celery_app.task(
    name="worker.tasks.evaluate_control",
    bind=True,
    max_retries=3,
    default_retry_delay=60,
)
def evaluate_control(
    self,
    scan_id: int,
    result_id: int,
    control: dict,
    credentials: dict,
    framework: str,
    benchmark: str,
    version: str,
) -> dict:
    """Evaluate a single control.

    This task:
    1. Collects data using the appropriate collector
    2. Evaluates the policy using OPA
    3. Updates the ScanResult record with the outcome
    4. Updates scan progress counters
    5. If this was the last pending control, finalizes the scan

    Args:
        scan_id: The scan ID
        result_id: The scan_result.id to update
        control: Control metadata dict from metadata.json
        credentials: M365 credentials dict
        framework: Framework name (e.g., "cis")
        benchmark: Benchmark slug (e.g., "microsoft-365-foundations")
        version: Version string (e.g., "v3.1.0")

    Returns:
        Result dict with control evaluation outcome
    """
    control_id = control["control_id"]
    collector_id = control.get("data_collector_id")
    policy_file = control.get("policy_file")

    try:
        # Run async collector and OPA evaluation
        result = asyncio.run(
            _evaluate_control_async(
                control_id=control_id,
                collector_id=collector_id,
                policy_file=policy_file,
                credentials=credentials,
                framework=framework,
                benchmark=benchmark,
                version=version,
            )
        )

        resolved = resolve_policy_result(result)
        if not isinstance(result, dict):
            result = {}
        message = result.get("message")

        # Update database based on result
        with get_db_session() as session:
            if resolved is None:
                # No rule matched, or the policy returned something invalid.
                # That's a bug in the policy, not a failed control.
                update_scan_result(
                    session,
                    result_id=result_id,
                    status="error",
                    message=(
                        f"{INVALID_RESULT_MESSAGE}. Policy message: {message}"
                        if message
                        else INVALID_RESULT_MESSAGE
                    ),
                    evidence=result.get("details"),
                )
                increment_scan_count(session, scan_id, "error")
                status = "error"
            else:
                status, reason = resolved
                update_scan_result(
                    session,
                    result_id=result_id,
                    status=status,
                    reason=reason,
                    message=message or DEFAULT_MESSAGES[status],
                    evidence=result.get("details"),
                )
                increment_scan_count(session, scan_id, status)

            # Check if this was the last control and finalize scan if complete
            finalize_scan_if_complete(session, scan_id)
            session.commit()

        return {
            "control_id": control_id,
            "status": status,
            "message": message,
        }

    except Exception as exc:
        # self.request.retries is the number of retries already performed.
        # Once the retry limit is reached, persist the terminal error
        # instead of scheduling another retry.
        if self.max_retries is not None and self.request.retries >= self.max_retries:
            with get_db_session() as session:
                update_scan_result(
                    session,
                    result_id=result_id,
                    status="error",
                    message=f"Control evaluation failed after retries: {str(exc)}",
                )
                increment_scan_count(session, scan_id, "error")

                # Check if this was the last control and finalize scan if complete
                finalize_scan_if_complete(session, scan_id)
                session.commit()

            return {
                "control_id": control_id,
                "status": "error",
                "error": str(exc),
            }

        raise self.retry(exc=exc)


async def _evaluate_control_async(
    control_id: str,
    collector_id: str,
    policy_file: str,
    credentials: dict,
    framework: str,
    benchmark: str,
    version: str,
) -> dict:
    """Async helper to collect data and evaluate policy.

    Args:
        control_id: The control ID (e.g., "CIS-1.1.1")
        collector_id: The data collector ID from registry
        policy_file: The Rego policy filename (e.g., "1.1.1_admin_cloud_only.rego")
        credentials: M365 credentials
        framework: Framework name (e.g., "cis")
        benchmark: Benchmark slug (e.g., "microsoft-365-foundations")
        version: Version string (e.g., "v3.1.0")

    Returns:
        OPA evaluation result
    """
    # Import here to avoid circular imports
    from collectors.registry import get_collector
    from collectors.graph_client import GraphClient
    from collectors.powershell_client import PowerShellClient
    from collectors.multi_client_base import BaseMultiClientCollector
    from opa_client import opa_client

    # Get collector
    collector = get_collector(collector_id)

    # Multi-client collectors (need more than one API at once, e.g. a
    # control needing both Graph and DVM) are checked first. This is
    # additive: existing single-client collectors are unaffected, this
    # branch only fires for collectors that explicitly inherit
    # BaseMultiClientCollector.
    if isinstance(collector, BaseMultiClientCollector):
        clients: dict = {}
        for client_name in collector.required_clients:
            if client_name == "graph":
                clients["graph"] = GraphClient(
                    tenant_id=credentials["tenant_id"],
                    client_id=credentials["client_id"],
                    client_secret=credentials["client_secret"],
                )
            elif client_name == "powershell":
                clients["powershell"] = PowerShellClient(
                    tenant_id=credentials["tenant_id"],
                    client_id=credentials["client_id"],
                    client_secret=credentials["client_secret"],
                    service_url=settings.POWERSHELL_SERVICE_URL,
                    sharepoint_admin_url=settings.SHAREPOINT_ADMIN_URL,
                    certificate_alias=settings.SHAREPOINT_CERT_ALIAS,
                    compliance_organization=settings.COMPLIANCE_ORGANIZATION,
                    compliance_cert_alias=settings.COMPLIANCE_CERT_ALIAS,
                )
            elif client_name == "dvm":
                # UNVERIFIED: DVM credentials. Report 26T2-SEC-EG-003
                # states DVM needs a SEPARATE app registration from the
                # one in `credentials`. Using placeholder separate
                # settings here, NOT `credentials`. These settings
                # (DVM_TENANT_ID etc.) do not exist yet in
                # worker/config.py, need adding once confirmed against
                # the live tenant.
                from collectors.dvm_client import DVMClient
                clients["dvm"] = DVMClient(
                    tenant_id=settings.DVM_TENANT_ID,
                    client_id=settings.DVM_CLIENT_ID,
                    client_secret=settings.DVM_CLIENT_SECRET,
                )
            else:
                raise ValueError(
                    f"Unknown required client '{client_name}' for "
                    f"collector {collector_id}"
                )
        collected_data = await collector.collect(clients)

    else:
        # Determine client type based on collector_id prefix.
        #
        # Most Exchange and Compliance collectors require PowerShell, but a few Exchange
        # collectors use Graph (e.g. domain metadata).
        client: PowerShellClient | GraphClient
        if collector_id.startswith(
            ("exchange.", "compliance.", "sharepoint.pnp.")
        ) and not collector_id.startswith("exchange.dns."):
            client = PowerShellClient(
                tenant_id=credentials["tenant_id"],
                client_id=credentials["client_id"],
                client_secret=credentials["client_secret"],
                service_url=settings.POWERSHELL_SERVICE_URL,
                sharepoint_admin_url=settings.SHAREPOINT_ADMIN_URL,
                certificate_alias=settings.SHAREPOINT_CERT_ALIAS,
                compliance_organization=settings.COMPLIANCE_ORGANIZATION,
                compliance_cert_alias=settings.COMPLIANCE_CERT_ALIAS,
            )
        else:
            # Entra and other collectors use Graph API
            client = GraphClient(
                tenant_id=credentials["tenant_id"],
                client_id=credentials["client_id"],
                client_secret=credentials["client_secret"],
            )

        # Collect data using the appropriate client. collect() is typed
        # for GraphClient specifically, but PowerShell-based collectors
        # override this at runtime; cast to satisfy the type checker
        # without changing existing behaviour.
        from typing import cast
        collected_data = await collector.collect(cast(GraphClient, client))

    # Build OPA package path to match the Rego package declaration
    # Rego package: "cis.microsoft_365_foundations.v3_1_0.control_1_1_1"
    # OPA REST API path: "cis/microsoft_365_foundations/v3_1_0/control_1_1_1"
    #
    # Transform:
    # - framework: "essential-eight" -> "essential_eight"
    # - benchmark: "microsoft-365-foundations" -> "microsoft_365_foundations"
    # - version: "v3.1.0" -> "v3_1_0"
    # - control_id: "1.1.1" -> "control_1_1_1", "E8-MAC-2.1" -> "control_e8_mac_2_1"
    framework_normalized = framework.replace("-", "_")
    benchmark_normalized = benchmark.replace("-", "_")
    version_normalized = version.replace(".", "_")

    # Convert control_id to a valid Rego identifier (lowercase, hyphens/dots to underscores)
    control_suffix = control_id.replace(".", "_").replace("-", "_").lower()
    control_package = f"control_{control_suffix}"

    package_path = f"{framework_normalized}/{benchmark_normalized}/{version_normalized}/{control_package}"

    # Evaluate policy with OPA
    result = await opa_client.evaluate_policy(package_path, collected_data)

    return result
