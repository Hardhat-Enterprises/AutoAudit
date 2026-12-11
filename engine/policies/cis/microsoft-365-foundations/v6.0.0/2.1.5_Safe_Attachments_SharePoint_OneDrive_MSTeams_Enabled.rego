# METADATA
# title: Ensure Safe Attachments for SharePoint, OneDrive, and Microsoft Teams is Enabled
# description: |
#   Safe Attachments for SharePoint, OneDrive, and Microsoft Teams scans these services for malicious files.
#
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.5
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_5

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

# Runs first. Without the ATP policy object nothing can be assessed.
result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine Safe Attachments configuration for SharePoint, OneDrive, and Teams",
    "affected_resources": [],
    "details": {"policies_evaluated": []},
} if {
    not policy_present
}

# The values CIS 2.1.5 requires for each setting.
required_settings := {
    "EnableATPForSPOTeamsODB": true,
    "EnableSafeDocs": true,
    "AllowSafeDocsOpen": false,
}

# The evidence is usable only when atp_policy is an object. Empty cmdlet
# output ({}) is still an object, so it is handled by missing_settings below.
policy_present if is_object(input.atp_policy)

# Settings that were collected as a real true/false value but do not match
# what CIS requires. Any one of these fails the control.
wrong_settings contains setting if {
    policy_present
    some setting, required in required_settings
    value := object.get(input.atp_policy, setting, null)
    is_boolean(value)
    value != required
}

# Settings that are missing or not a true/false value, so they cannot be checked.
missing_settings contains setting if {
    policy_present
    some setting, _ in required_settings
    not is_boolean(object.get(input.atp_policy, setting, null))
}

default compliant := false

compliant if {
    policy_present
    count(wrong_settings) == 0
    count(missing_settings) == 0
}

policy_name := object.get(input.atp_policy, "Name", "Default") if policy_present

setting_details := {
    "policies_evaluated": [input.atp_policy],
    "non_compliant_settings": sort(wrong_settings),
    "missing_settings": sort(missing_settings),
} if policy_present

# A known failure takes priority over missing settings: if any collected
# setting is wrong, fail and name it, even when other settings are missing.
result := {
    "status": "failed",
    "reason": null,
    "message": sprintf(
        "Safe Attachments for SharePoint, OneDrive, or Teams is not configured securely: %s",
        [concat(", ", sort(wrong_settings))],
    ),
    "affected_resources": [policy_name],
    "details": setting_details,
} if {
    count(wrong_settings) > 0
}

# No known failure, but at least one setting could not be checked.
result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": sprintf(
        "Unable to determine Safe Attachments configuration for SharePoint, OneDrive, and Teams: missing %s",
        [concat(", ", sort(missing_settings))],
    ),
    "affected_resources": [],
    "details": setting_details,
} if {
    count(wrong_settings) == 0
    count(missing_settings) > 0
}

result := {
    "status": "passed",
    "reason": null,
    "message": "Safe Attachments for SharePoint, OneDrive, and Teams is configured securely",
    "affected_resources": [],
    "details": setting_details,
} if {
    compliant
}
