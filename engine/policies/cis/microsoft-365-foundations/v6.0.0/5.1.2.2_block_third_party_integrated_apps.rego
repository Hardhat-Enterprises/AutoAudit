# METADATA
# title: Ensure third party integrated applications are not allowed
# description: Block third-party application registration.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-5.1.2.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_2_2

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

value := object.get(input, "allowed_to_create_apps", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(value)

details := {"allowed_to_create_apps": value}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine allowedToCreateApps",
	"details": {"allowed_to_create_apps": value},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Third party integrated applications are not allowed (allowedToCreateApps=false)",
	"details": details,
} if {
	value == false
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Third party integrated applications are allowed (allowedToCreateApps=true)",
	"details": details,
} if {
	value == true
}
