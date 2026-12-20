#!/usr/bin/env python3
"""
Grype security gate, which fails on findings according to configurable SEVERITIES
and considers a grype-whitelist.yaml that opens the gate for vulnerabilities that
are expressly allowed with documented reason for the decision.

Every entry needs vulnerability, package, severity, reason (10+ chars, not a
placeholder) and expires (YYYY-MM-DD; a past date disables the entry).
A missing or entirely empty grype-whitelist.yaml is a valid, empty register.

Exit codes: 0 pass, 1 blocked, 2 unreadable report / invalid whitelist / bad config.
"""

import datetime
import json
import os
import re
import sys

import yaml

SEVERITIES = ["UNKNOWN", "NEGLIGIBLE", "LOW", "MEDIUM", "HIGH", "CRITICAL"]
SEVERITY_RANK = {severity: rank for rank, severity in enumerate(SEVERITIES)}
REQUIRED_FIELDS = ("vulnerability", "package", "severity", "reason", "expires")
PLACEHOLDER_REASON = re.compile(r"(?i)^(todo|to-do|tbd|fixme|n/?a)\b")
WHITELIST_FILE = "grype-whitelist.yaml"


def fail(message):
    print(f"grype-diff: error: {message}", file=sys.stderr)
    sys.exit(2)


##################
# Preparation
##################

# usage: grype-diff.py grype-report.json
# ensure the script is called with the grype report as an argument
if len(sys.argv) != 2:
    fail("usage: grype-diff.py grype-report.json")
report_path = sys.argv[1]

# The following configurations are set by the workflow's env block.
#   FAIL_ON_SEVERITY   findings at this severity or above fail, fixed or not.
#                      NEGLIGIBLE | LOW | MEDIUM | HIGH | CRITICAL
#   ALLOW_UNFIXED      severities whose not-fixed/wont-fix findings only warn instead.
#                      none | HIGH | CRITICAL | HIGH,CRITICAL (any comma-separated list)
#   IGNORE_WHITELISTED if false, the whitelist is ignored.
#                      true | false

fail_on_severity = os.environ.get("FAIL_ON_SEVERITY", "CRITICAL").strip().upper()
if fail_on_severity not in SEVERITY_RANK:
    fail(
        f"FAIL_ON_SEVERITY must be a severity ({', '.join(SEVERITIES)}), got {fail_on_severity!r}"
    )

allowed_unfixed_severities = os.environ.get("ALLOW_UNFIXED", "none").upper().split(",")
allowed_unfixed_severities = [
    value.strip()
    for value in allowed_unfixed_severities
    if value.strip() not in ("", "NONE")
]
invalid_severities = [
    value for value in allowed_unfixed_severities if value not in SEVERITY_RANK
]
if invalid_severities:
    fail(
        f"ALLOW_UNFIXED must be severities such as HIGH,CRITICAL (or none), got {invalid_severities!r}"
    )

ignore_whitelisted = os.environ.get("IGNORE_WHITELISTED", "true").strip().lower()
if ignore_whitelisted == "true":
    ignore_whitelisted = True
elif ignore_whitelisted == "false":
    ignore_whitelisted = False
else:
    fail("IGNORE_WHITELISTED must be true or false")

##################
# Load whitelist
##################

try:
    with open(WHITELIST_FILE) as file:
        whitelist_document = yaml.safe_load(file)
except FileNotFoundError:
    whitelist_document = None
except (OSError, yaml.YAMLError) as error:
    fail(f"cannot read {WHITELIST_FILE}: {error}")
if whitelist_document is None:
    whitelist_document = {"entries": []}
if not isinstance(whitelist_document, dict) or not isinstance(
    whitelist_document.get("entries"), list
):
    fail(f"{WHITELIST_FILE} must be a mapping with an 'entries' list")

##################
# Validate whitelist
##################

whitelist = {}
for index, raw_entry in enumerate(whitelist_document["entries"]):
    entry_label = f"whitelist entry #{index}"

    # Structure
    if not isinstance(raw_entry, dict):
        fail(f"{entry_label} is not a mapping")
    missing_fields = [field for field in REQUIRED_FIELDS if not raw_entry.get(field)]
    if missing_fields:
        fail(f"{entry_label} is missing {', '.join(missing_fields)}")
    vulnerability_id, package_name = raw_entry["vulnerability"], raw_entry["package"]
    if not isinstance(vulnerability_id, str) or not isinstance(package_name, str):
        fail(f"{entry_label}: vulnerability and package must be strings")

    # Reason: a real justification, not a placeholder
    reason = str(raw_entry["reason"]).strip()
    if len(reason) < 10 or PLACEHOLDER_REASON.match(reason):
        fail(
            f"{entry_label}: reason must explain the acceptance (10+ characters, not a TODO/TBD/FIXME/N/A placeholder), got {reason!r}"
        )

    # Expiry
    try:
        expires = datetime.date.fromisoformat(str(raw_entry["expires"]))
    except ValueError:
        fail(
            f"{entry_label}: expires must be a date like 2026-12-31, got {raw_entry['expires']!r}"
        )

    # Severity at acceptance (normalised once, used everywhere below)
    severity = str(raw_entry["severity"]).strip().upper()
    if severity not in SEVERITY_RANK:
        fail(
            f"{entry_label}: severity must be a severity ({', '.join(SEVERITIES)}), got {raw_entry['severity']!r}"
        )

    # One entry per (vulnerability, package)
    key = (vulnerability_id, package_name)
    if key in whitelist:
        fail(f"{entry_label}: duplicate entry for {vulnerability_id} in {package_name}")
    whitelist[key] = {"severity": severity, "expires": expires}

##################
# Report
##################

try:
    with open(report_path) as file:
        report = json.load(file)
except (OSError, json.JSONDecodeError) as error:
    fail(f"cannot read {report_path}: {error}")
report_matches = report.get("matches") if isinstance(report, dict) else None
if not isinstance(report_matches, list):
    fail(f"{report_path} is not a Grype JSON report (no 'matches' list)")

fail_on_rank = SEVERITY_RANK[fail_on_severity]
# grype reports one match per lockfile, so the same vulnerability in the same package version
# found in several places is merged into one finding that lists every path.
findings_by_key = {}
try:
    for report_match in report_matches:
        vulnerability = report_match["vulnerability"]
        package_artifact = report_match["artifact"]

        severity = vulnerability["severity"].upper()
        if severity not in SEVERITY_RANK:
            fail(
                f"{report_path}: unknown severity {severity!r} on {vulnerability['id']}"
            )
        if SEVERITY_RANK[severity] < fail_on_rank:
            continue  # below the gate's level; not evaluated, not reported

        # A fix exists if grype says "fixed" or lists fixed versions. "unknown" (DB does not
        # know yet) is deliberately NOT unfixed: a fresh CVE must not qualify for ALLOW_UNFIXED.
        fix_information = vulnerability.get("fix") or {}
        if fix_information.get("state") == "fixed" or fix_information.get("versions"):
            fix_status = "yes"
        elif fix_information.get("state") in ("not-fixed", "wont-fix"):
            fix_status = "no"
        else:
            fix_status = "unknown"

        package_location = (package_artifact.get("locations") or [{}])[0].get(
            "path", ""
        )
        workspace = os.getcwd() + os.sep
        if package_location.startswith(workspace):
            package_location = package_location[len(workspace) :]
        package_location = package_location.lstrip("/")

        if fix_status == "yes":
            fixed_in = ", ".join(fix_information.get("versions") or []) or "yes"
        elif fix_status == "no":
            fixed_in = "no fix"
        else:
            fixed_in = "unknown"

        finding_key = (
            vulnerability["id"],
            package_artifact["name"],
            package_artifact.get("version") or "",
        )
        if finding_key in findings_by_key:
            findings_by_key[finding_key]["location"].append(package_location)
            continue
        findings_by_key[finding_key] = {
            "id": vulnerability["id"],
            "severity": severity,
            "package": package_artifact["name"],
            "version": package_artifact.get("version") or "",
            "fix": fix_status,
            "fixed_in": fixed_in,
            "location": [package_location],
        }
except (KeyError, IndexError, TypeError, AttributeError) as error:
    fail(f"{report_path}: malformed Grype match ({error!r})")
findings = list(findings_by_key.values())

##################
# Classification
##################

# FAIL at set severity level, unless ALLOW_UNFIXED applies
# A finding more severe than its whitelist entry will fail (it has been escalated since it was
# allowed which should be made apparent)
# Expired entries don't FAIL.

current_date = datetime.date.today()
classified_findings = []  # (finding, verdict, verdict_note) for every finding not suppressed
suppressed_findings = 0
for finding in sorted(
    findings,
    key=lambda f: (-SEVERITY_RANK[f["severity"]], f["id"], f["package"], f["version"]),
):
    whitelist_entry = whitelist.get((finding["id"], finding["package"]))
    whitelist_is_active = (
        whitelist_entry is not None and whitelist_entry["expires"] >= current_date
    )
    verdict_note = ""

    if whitelist_entry is not None and not whitelist_is_active:
        verdict_note = f"expired {whitelist_entry['expires']}"

    exceeds_approved_severity = (
        whitelist_is_active
        and SEVERITY_RANK[finding["severity"]]
        > SEVERITY_RANK[whitelist_entry["severity"]]
    )
    if exceeds_approved_severity:
        verdict = "FAIL"
        verdict_note = f"escalated {whitelist_entry['severity']}->{finding['severity']}"
    elif whitelist_is_active and ignore_whitelisted:
        suppressed_findings += 1
        continue
    else:
        if whitelist_is_active:
            verdict_note = "whitelisted"
        unfixed_exception_applies = (
            finding["fix"] == "no" and finding["severity"] in allowed_unfixed_severities
        )
        verdict = "WARN" if unfixed_exception_applies else "FAIL"

    classified_findings.append((finding, verdict, verdict_note))

##################
# Report and exit
##################

blocking_findings = sum(1 for _, verdict, _ in classified_findings if verdict == "FAIL")
warning_findings = len(classified_findings) - blocking_findings
overall_verdict = "PASS" if blocking_findings == 0 else "FAIL"
allowed_unfixed_text = ",".join(allowed_unfixed_severities) or "none"

print("## Grype whitelist gate")
print()
print(
    f"**{overall_verdict}** — {len(findings)} findings at {fail_on_severity} or above: "
    f"{suppressed_findings} whitelisted, {blocking_findings} blocking, {warning_findings} warnings "
    f"(FAIL_ON_SEVERITY={fail_on_severity}, ALLOW_UNFIXED={allowed_unfixed_text}, "
    f"IGNORE_WHITELISTED={str(ignore_whitelisted).lower()})"
)
print()
if classified_findings:
    print("| Verdict | ID | Severity | Fixed in | Package | Version | Location |")
    print("|---|---|---|---|---|---|---|")
    for finding, verdict, verdict_note in classified_findings:
        verdict_label = f"{verdict} ({verdict_note})" if verdict_note else verdict
        cells = [
            verdict_label,
            finding["id"],
            finding["severity"],
            finding["fixed_in"],
            finding["package"],
            finding["version"],
            ", ".join(finding["location"]),
        ]
        print("| " + " | ".join(str(cell).replace("|", "\\|") for cell in cells) + " |")
else:
    print(f"No findings at {fail_on_severity} or above outside the whitelist.")

sys.exit(1 if blocking_findings else 0)
