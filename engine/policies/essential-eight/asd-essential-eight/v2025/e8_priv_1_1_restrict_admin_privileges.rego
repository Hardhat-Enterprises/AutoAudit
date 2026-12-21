# METADATA
# title: Essential Eight - Privileged access restricted and appropriately assigned
# description: |
#   Checks whether administrative privileges are limited to an appropriate set
#   of users by evaluating Entra ID directory role assignments.
#   Assesses two dimensions: whether all privileged accounts are cloud-only,
#   and whether the number of privileged users is within an appropriate threshold.
#   Research reference: 26T1-SEC-EG-002, 26T1-SEC-EG-004
# custom:
#   control_id: E8-PRIV-1.1
#   framework: essential-eight
#   benchmark: asd-essential-eight
#   version: v2025
#   severity: critical
#   service: EntraID
#   requires_permissions:
#   - RoleManagement.Read.Directory
#   - User.Read.All

package essential_eight.asd_essential_eight.v2025.control_e8_priv_1_1

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

MAX_ADMIN_ACCOUNTS := 5

# Checks whether admin_accounts as returned by the collector is both present and an array
admins := input.admin_accounts if is_array(input.admin_accounts)

# Default value in case admins array is missing/empty
default admin_count := 0

admin_count := count(admins)

admins_present if admin_count > 0

# Each admin needs the on_premises_sync_enabled flag set to true or false
all_flags_usable if {
    every a in admins {
        is_boolean(object.get(a, "on_premises_sync_enabled", null))
    }
}

# Enough evidence to determine a pass or fail result
evidence_complete if {
    admins_present
    all_flags_usable
}

evidence_problem := "No administrative accounts were returned for assessment" if {
    not admins_present
} else := "One or more administrative accounts has no useable on_premises_sync_enabled value"

synced_accounts := [a |
    some a in admins
    a.on_premises_sync_enabled == true
]

# Two paths to failure, which are checked together so a tenant only ever gets one result.
# They default to false so that they are always defined when used as values in details below.
default synced_present := false
default threshold_exceeded := false

synced_present if count(synced_accounts) > 0

threshold_exceeded if admin_count > MAX_ADMIN_ACCOUNTS

failure_reasons := array.concat(
	[sprintf("%d privileged account(s) are synced from on-premises Active Directory and are not cloud-only", [count(synced_accounts)]) | synced_present],
	[sprintf("Privileged access appears excessive: %d admin account(s) found, exceeding the threshold of %d", [admin_count, MAX_ADMIN_ACCOUNTS]) | threshold_exceeded],
)

details := {
	"total_admin_accounts": admin_count,
	"cloud_only_admin_count": admin_count - count(synced_accounts),
	"synced_admin_count": count(synced_accounts),
	"synced_accounts": [upn |
		some a in synced_accounts
		upn := object.get(a, "userPrincipalName", object.get(a, "id", null))
	],
	"threshold": MAX_ADMIN_ACCOUNTS,
	"threshold_exceeded": threshold_exceeded,
	"synced_accounts_present": synced_present,
}

# 1. Indeterminate: Not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": evidence_problem,
	"details": {"evidence_complete": false, "total_admin_accounts": admin_count},
} if {
	not evidence_complete
}

# 2. Pass: All admins are cloud-only and number of admins is within the threshold
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
		"The tenant passes AutoAudit's automated checks: %d admin account(s) found, all cloud-only. Full Essential Eight compliance should be verified manually based on your business's circumstances",
		[admin_count]
	),
	"details": details,
} if {
	evidence_complete
	count(failure_reasons) == 0
}

# 3. Fail: Synced admins present, too many admins configured, or both.
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"The tenant does not meet AutoAudit's automated checks: %s. Full Essential Eight compliance should be verified manually based on your business's circumstances.",
		[concat("; ", failure_reasons)]
	),
	"details": details,
} if {
	evidence_complete
	count(failure_reasons) > 0
}
