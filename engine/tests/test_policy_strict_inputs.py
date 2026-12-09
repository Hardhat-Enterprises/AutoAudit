"""Migrated policies under `opa eval --strict-builtin-errors`.

`opa test` doesn't raise builtin type errors, so these run OPA directly. A
non-object input must give evidence_unavailable, and a null, string or number
row in a list must not stop a confirmed pass or fail from deciding.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

pytestmark = pytest.mark.skipif(shutil.which("opa") is None, reason="OPA is not on PATH")

POLICIES = Path(__file__).resolve().parents[1] / "policies"
CIS = POLICIES / "cis/microsoft-365-foundations/v6.0.0"
CIS_IDS = [
    "1.1.3", "1.3.7", "1.3.9", "2.1.1", "2.1.8", "2.1.9", "2.1.10", "2.1.12", "2.1.14", "2.4.4",
    "5.1.3.1", "5.1.4.2", "5.2.2.2", "5.2.3.2", "5.2.3.3", "6.5.3", "7.2.9", "7.2.10",
]
E8_POS_1_1 = "E8-POS-1.1"
JUNK = [None, "x", 1]


def _policy(control_id: str) -> tuple[Path, str]:
    if control_id == E8_POS_1_1:
        path = POLICIES / "essential-eight/asd-essential-eight/v2025/e8_pos_1_1_os_patch_timeframe.rego"
        return path, "essential_eight.asd_essential_eight.v2025.control_e8_pos_1_1"
    path = next(CIS.glob(f"{control_id}_*.rego"))
    return path, "cis.microsoft_365_foundations.v6_0_0.control_" + control_id.replace(".", "_")


def _result(control_id: str, input_data: object) -> dict:
    path, package = _policy(control_id)
    process = subprocess.run(
        ["opa", "eval", "--strict-builtin-errors", "--format", "json", "--data", str(path),
         "--stdin-input", f"data.{package}.result"],
        input=json.dumps(input_data),
        capture_output=True,
        text=True,
    )
    assert process.returncode == 0, process.stderr
    return json.loads(process.stdout)["result"][0]["expressions"][0]["value"]


@pytest.mark.parametrize("input_data", [None, [], "x", 1])
@pytest.mark.parametrize("control_id", CIS_IDS + [E8_POS_1_1])
def test_non_object_input_is_unavailable(control_id, input_data):
    result = _result(control_id, input_data)
    assert (result["status"], result["reason"]) == ("indeterminate", "evidence_unavailable")


MFA_POLICY = {
    "id": "p1",
    "displayName": "MFA for all users",
    "state": "enabled",
    "conditions": {
        "users": {"includeUsers": ["All"], "excludeUsers": [], "excludeGroups": [], "excludeRoles": []},
        "applications": {"includeApplications": ["All"], "excludeApplications": []},
    },
    "grantControls": {"operator": "OR", "builtInControls": ["mfa"]},
}
WUFB = "#microsoft.graph.windowsUpdateForBusinessConfiguration"


@pytest.mark.parametrize(
    ("control_id", "input_data", "status"),
    [
        ("2.1.1", {"safe_links_policies": [*JUNK, {"EnableSafeLinksForOffice": True}]}, "passed"),
        ("6.5.3", {"owa_policies": [*JUNK, {"AdditionalStorageProvidersAvailable": True}]}, "failed"),
        ("5.1.3.1", {"dynamic_groups": [*JUNK, {"membershipRule": "user.userType -eq 'Guest'"}]}, "passed"),
        ("5.2.2.2", {"policies_requiring_mfa": [*JUNK, MFA_POLICY]}, "passed"),
        ("2.1.8", {"domains": [*JUNK, {"domain": "contoso.com", "spf_record": None, "spf_error": None}]}, "failed"),
        ("2.1.9", {"dkim_configs": [*JUNK, {"Domain": "contoso.com", "Enabled": False}]}, "failed"),
        ("2.1.10", {"domains": [*JUNK, {"domain": "contoso.com", "dmarc_record": None, "dmarc_error": None}]}, "failed"),
        (E8_POS_1_1, {"profiles_found": 4, "rings": [*JUNK, {"profile_type": WUFB, "quality_updates_paused": True}]}, "failed"),
    ],
)
def test_junk_rows_do_not_stop_a_decision(control_id, input_data, status):
    assert _result(control_id, input_data)["status"] == status
