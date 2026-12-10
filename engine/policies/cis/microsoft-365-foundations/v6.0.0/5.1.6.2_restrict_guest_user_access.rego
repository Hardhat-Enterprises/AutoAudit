# METADATA
# title: Ensure that guest user access is restricted
# description: Restrict guest user access permissions in Entra ID.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/users/users-restrict-guest-permissions
#   description: Restrict guest access permissions
# custom:
#   control_id: CIS-5.1.6.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# Known guestUserRoleId values (Microsoft docs):
# - Same as members: a0b1b346-4d3e-4e8b-98f8-753987be4970 (NOT compliant)
# - Limited access (default): 10dae51f-b6af-4016-8d66-8c2a99b929b3 (compliant)
# - Most restrictive: 2af84b1e-32c8-42b7-82bc-daa82404023b (compliant)
same_as_member := "a0b1b346-4d3e-4e8b-98f8-753987be4970"

restricted_roles := {
	"10dae51f-b6af-4016-8d66-8c2a99b929b3",
	"2af84b1e-32c8-42b7-82bc-daa82404023b",
}

role_id := object.get(input, "guest_user_role_id", null)

# Runs first. The guest role id must come back as a non-empty string.
evidence_complete if {
	is_string(role_id)
	trim_space(role_id) != ""
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine guestUserRoleId",
	"details": {"guest_user_role_id": role_id},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Guest user access is restricted",
	"details": {"guest_user_role_id": role_id},
} if {
	role_id in restricted_roles
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Guest user access is NOT restricted (guests have member-like permissions)",
	"details": {"guest_user_role_id": role_id},
} if {
	role_id == same_as_member
}

# Any other role id keeps the original behaviour: not restricted.
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf("Guest user access is NOT restricted (guestUserRoleId=%v)", [role_id]),
	"details": {"guest_user_role_id": role_id},
} if {
	evidence_complete
	not role_id in restricted_roles
	role_id != same_as_member
}
