# METADATA
# title: Ensure guest user invitations are limited to the Guest Inviter role
# description: Limit who can invite guest users into the tenant.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/graph/api/authorizationpolicy-get
#   description: authorizationPolicy resource type
# custom:
#   control_id: CIS-5.1.6.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

allow_invites_from := object.get(input, "allow_invites_from", null)

# Runs first. The setting must come back as a non-empty string.
evidence_complete if {
	is_string(allow_invites_from)
	trim_space(allow_invites_from) != ""
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine allowInvitesFrom",
	"details": {"allow_invites_from": allow_invites_from},
} if {
	not evidence_complete
}

# Expected: only admins and the Guest Inviter role can invite, or something
# more restrictive. "none" (nobody can invite) is the most restrictive setting.
compliant_values := {"adminsAndGuestInviters", "none"}

result := {
	"status": "passed",
	"reason": null,
	"message": sprintf("Guest invitations are limited to admins and Guest Inviter role or more restrictive (allowInvitesFrom=%v)", [allow_invites_from]),
	"details": {"allow_invites_from": allow_invites_from},
} if {
	allow_invites_from in compliant_values
}

result := {
	"status": "failed",
	"reason": null,
	"message": sprintf("Guest invitations are not sufficiently restricted (allowInvitesFrom=%v)", [allow_invites_from]),
	"details": {"allow_invites_from": allow_invites_from},
} if {
	evidence_complete
	not allow_invites_from in compliant_values
}
