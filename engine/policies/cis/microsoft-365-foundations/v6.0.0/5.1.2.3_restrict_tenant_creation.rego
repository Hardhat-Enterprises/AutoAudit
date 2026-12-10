# METADATA
# title: Ensure 'Restrict non-admin users from creating tenants' is set to 'Yes'
# description: Prevent non-admin users from creating tenants.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-5.1.2.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_2_3

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

value := object.get(input, "allowed_to_create_tenants", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(value)

details := {"allowed_to_create_tenants": value}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine allowedToCreateTenants",
	"details": {"allowed_to_create_tenants": value},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Non-admin users cannot create tenants (allowedToCreateTenants=false)",
	"details": details,
} if {
	value == false
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Non-admin users can create tenants (allowedToCreateTenants=true)",
	"details": details,
} if {
	value == true
}
