# METADATA
# title: Ensure the admin consent workflow is enabled
# description: Enable admin consent workflow for apps.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/configure-admin-consent-workflow
#   description: Configure the admin consent workflow
# custom:
#   control_id: CIS-5.1.5.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

value := object.get(input, "is_enabled", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(value)

reviewers := object.get(input, "reviewers", [])

reviewers_count := count(reviewers) if is_array(reviewers)

default reviewers_count := 0

details := {
	"is_enabled": value,
	"reviewers_count": reviewers_count,
	"has_reviewers": reviewers_count > 0,
	"notify_reviewers": object.get(input, "notify_reviewers", null),
	"reminders_enabled": object.get(input, "reminders_enabled", null),
	"request_duration_in_days": object.get(input, "request_duration_in_days", null),
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine admin consent workflow state",
	"details": {"is_enabled": value},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Admin consent workflow is enabled",
	"details": details,
} if {
	value == true
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Admin consent workflow is disabled",
	"details": details,
} if {
	value == false
}
