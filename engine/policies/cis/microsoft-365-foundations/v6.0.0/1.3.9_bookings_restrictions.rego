package cis.microsoft_365_foundations.v6_0_0.control_1_3_9

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

evidence := input if is_object(input) else := {}

owa_flag := object.get(evidence, "default_policy_bookings_mailbox_creation_enabled", null)

tenant_flag := object.get(evidence, "bookings_enabled", null)

boolean_or_null(value) if is_boolean(value)

boolean_or_null(value) if value == null

# Both flags are known, or one of them already restricts Bookings, which is
# enough to pass as long as the other one isn't malformed.
evidence_complete if {
	is_boolean(owa_flag)
	is_boolean(tenant_flag)
}

evidence_complete if {
	owa_flag == false
	boolean_or_null(tenant_flag)
}

evidence_complete if {
	tenant_flag == false
	boolean_or_null(owa_flag)
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine Bookings configuration",
	"details": {
		"evidence_available": false,
		"default_policy_bookings_mailbox_creation_enabled": owa_flag,
		"bookings_enabled": tenant_flag,
	},
} if {
	not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

# Compliant via the default OWA policy disabling Bookings mailbox creation.
default owa_policy_disabled := false

owa_policy_disabled if owa_flag == false

# Compliant via Bookings disabled tenant-wide (Get-OrganizationConfig) — a
# stronger, still-compliant state regardless of the OWA policy flag.
default tenant_bookings_disabled := false

tenant_bookings_disabled if tenant_flag == false

# Either path satisfies CIS 1.3.9.
default compliant := false

compliant if owa_policy_disabled

compliant if tenant_bookings_disabled

result := output if {
	evidence_complete

	output := {
		"status": status_for(compliant),
		"reason": null,
		"message": generate_message(compliant),
		"details": {
			"default_policy_bookings_mailbox_creation_enabled": owa_flag,
			"bookings_enabled": tenant_flag,
			"policies_with_bookings": object.get(evidence, "policies_with_bookings", []),
			"total_policies": object.get(evidence, "total_policies", null),
		},
	}
}

generate_message(true) := "Shared Bookings is restricted: either the default OWA policy disables Bookings mailbox creation, or Bookings is disabled tenant-wide"

generate_message(false) := "Shared Bookings mailbox creation is enabled by the default OWA policy, and Bookings is not disabled tenant-wide; access is not restricted to select users"