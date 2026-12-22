# METADATA
# title: Ensure all member users are 'MFA capable'
# description: Ensure all users have registered MFA methods.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/graph/api/reportroot-list-authenticationmethods-userregistrationdetails
#   description: Authentication methods user registration details report
# custom:
#   control_id: CIS-5.2.3.4
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: EntraID
#   requires_permissions:
#   - AuditLog.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_3_4

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# Directory sync accounts are expected not to be MFA capable. Compared in lower case,
# since user principal names aren't case sensitive.
SYNC_ACCOUNT_PREFIXES := {"sync_", "adtoaadsyncserviceaccount"}

users := input.registration_details if is_array(input.registration_details)

# There must be users to judge, and each must say whether it is MFA capable
evidence_complete if {
	count(users) > 0
	every u in users {
		is_boolean(object.get(u, "isMfaCapable", null))
	}
}

not_capable_users := [u | some u in users; u.isMfaCapable == false]

is_sync_account(u) if {
	upn := object.get(u, "userPrincipalName", null)
	is_string(upn)
	some prefix in SYNC_ACCOUNT_PREFIXES
	startswith(lower(upn), prefix)
}

# Users that aren't capable and aren't sync accounts: the ones that fail the control
non_sync_not_capable := [u | some u in not_capable_users; not is_sync_account(u)]

upns(list) := [object.get(u, "userPrincipalName", null) | some u in list]

# Counts come from the lists rather than the collector's totals
details := {
	"total_users": count(users),
	"mfa_capable_users": count(users) - count(not_capable_users),
	"not_capable_users": count(not_capable_users),
	"not_capable_sync_accounts": count(not_capable_users) - count(non_sync_not_capable),
	"not_capable_user_principal_names": upns(not_capable_users),
}

# 1. evidence_unavailable - Not enough evidence to decide compliance
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine MFA capability (registration_details is missing or empty, or a user has no isMfaCapable value)",
	"details": {},
} if {
	not evidence_complete
}

# 2. pass - every user is MFA capable.
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf("All %d users are MFA capable", [count(users)]),
	"details": details,
} if {
	evidence_complete
	count(not_capable_users) == 0
}

# 3. fail - at least one user who isn't a sync account is not MFA capable
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf("%d of %d users are not MFA capable", [count(non_sync_not_capable), count(users)]),
	"details": details,
} if {
	evidence_complete
	count(non_sync_not_capable) > 0
}

# 4. needs_review - only sync accounts are not MFA capable. Whether they are exempt needs a person to confirm
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf("Only directory sync account(s) are not MFA capable (%d); please verify whether they are exempt.", [count(not_capable_users)]),
	"details": details,
} if {
	evidence_complete
	count(not_capable_users) > 0
	count(non_sync_not_capable) == 0
}
