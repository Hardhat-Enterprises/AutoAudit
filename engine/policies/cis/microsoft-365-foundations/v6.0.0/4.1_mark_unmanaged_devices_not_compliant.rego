# METADATA
# title: Ensure devices without a compliance policy are marked 'not compliant'
# description: Mark devices without compliance policy as non-compliant.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/mem/intune/protect/actions-for-noncompliance
#   description: Intune actions for noncompliance (conceptual)
# custom:
#   control_id: CIS-4.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Intune
#   requires_permissions:
#   - DeviceManagementConfiguration.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_4_1

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

secure_by_default := object.get(input, "secure_by_default", null)

scheduled := object.get(input, "is_scheduled_action_enabled", null)

summaries := object.get(input, "compliance_policy_summaries", [])

# Settings that are known to be wrong. Either one fails the control.
failures contains "secureByDefault is off" if secure_by_default == false

failures contains "Scheduled noncompliance actions are off" if scheduled == false

# Runs first. Both settings must come back as real true/false values.
evidence_complete if {
  is_boolean(secure_by_default)
  is_boolean(scheduled)
}

intune_details := {
  "secure_by_default": secure_by_default,
  "is_scheduled_action_enabled": scheduled,
  "device_compliance_checkin_threshold_days": object.get(input, "device_compliance_on_boarded", null),
  "compliance_policy_summaries_count": summaries_count,
  "failures": sort(failures),
}

summaries_count := count(summaries) if is_array(summaries)

default summaries_count := 0

# A known failure wins, even if the other setting is missing.
result := {
  "status": "failed",
  "reason": null,
  "message": "Intune compliance defaults are not sufficiently strict",
  "details": intune_details,
} if {
  count(failures) > 0
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine Intune compliance defaults",
  "details": intune_details,
} if {
  count(failures) == 0
  not evidence_complete
}

result := {
  "status": "passed",
  "reason": null,
  "message": "Devices without a compliance policy are treated as not compliant (secureByDefault & scheduled actions enabled)",
  "details": intune_details,
} if {
  evidence_complete
  count(failures) == 0
}
