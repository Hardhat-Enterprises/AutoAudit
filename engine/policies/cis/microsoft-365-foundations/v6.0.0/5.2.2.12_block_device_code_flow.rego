# METADATA
# title: Ensure the device code sign-in flow is blocked
# description: |
#   Requires that at least one enabled Conditional Access policy blocks the
#   device code authentication flow, which is commonly abused in phishing
#   attacks that trick users into approving sign-ins on attacker-controlled
#   devices.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/conditionalaccessauthenticationflows
#   description: Conditional Access authentication flows - Microsoft Graph API
# custom:
#   control_id: CIS-5.2.2.12
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_2_12

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

policies := input.policies if is_array(input.policies)

# 0 when the key is missing or not a list
default policy_count := 0

policy_count := count(policies)

conditions(p) := object.get(p, "conditions", {})

users_of(p) := object.get(conditions(p), "users", {})

apps_of(p) := object.get(conditions(p), "applications", {})

# Each policy needs the include lists that decide whether it covers all users and all apps
policy_useable(p) if {
	is_array(object.get(users_of(p), "includeUsers", null))
	is_array(object.get(apps_of(p), "includeApplications", null))
}

targets_all_users(p) if "All" in users_of(p).includeUsers

targets_all_apps(p) if "All" in apps_of(p).includeApplications

# `authenticationFlows` is a newer Conditional Access condition and is only
# present in the raw policy object returned by Graph; it is not pre-flattened
# by the collector, so this reads straight off `input.policies`.
# Graph returns transferMethods as one string, and several values are joined
# with commas (for example "deviceCodeFlow,authenticationTransfer"), so split
# it rather than comparing the whole string
transfer_methods(p) := {trim_space(m) |
	raw := object.get(object.get(conditions(p), "authenticationFlows", {}), "transferMethods", "")
	is_string(raw)
	some m in split(raw, ",")
}

# An enabled policy that blocks the device code flow for all users across all cloud apps
blocks_device_code_flow(p) if {
	object.get(p, "state", null) == "enabled"
	"deviceCodeFlow" in transfer_methods(p)
	"block" in object.get(object.get(p, "grantControls", {}), "builtInControls", [])
	targets_all_users(p)
	targets_all_apps(p)
}

evidence_complete if {
	is_array(policies)
	every p in policies {
		policy_useable(p)
	}
}

qualifying_policies := [p |
	some p in policies
	blocks_device_code_flow(p)
]

# Exclusion types, a missing field means no exclusion of that type
excluded_users(p) := object.get(users_of(p), "excludeUsers", [])

excluded_groups(p) := object.get(users_of(p), "excludeGroups", [])

excluded_roles(p) := object.get(users_of(p), "excludeRoles", [])

excluded_apps(p) := object.get(apps_of(p), "excludeApplications", [])

# Graph returns null when no guest or external users are excluded
excludes_guests_or_external(p) if object.get(users_of(p), "excludeGuestsOrExternalUsers", null) != null

has_exclusions(p) if count(excluded_users(p)) > 0

has_exclusions(p) if count(excluded_groups(p)) > 0

has_exclusions(p) if count(excluded_roles(p)) > 0

has_exclusions(p) if excludes_guests_or_external(p)

has_exclusions(p) if count(excluded_apps(p)) > 0

clean_policies := [p |
	some p in qualifying_policies
	not has_exclusions(p)
]

policies_with_exclusions := [p |
	some p in qualifying_policies
	has_exclusions(p)
]

exclusion_details := [{
	"policy_name": object.get(p, "displayName", null),
	"excluded_users_count": count(excluded_users(p)),
	"excluded_groups_count": count(excluded_groups(p)),
	"excluded_roles_count": count(excluded_roles(p)),
	"excludes_guests_or_external_users": excludes_guests_or_external(p),
	"excluded_apps_count": count(excluded_apps(p)),
} |
	some p in policies_with_exclusions
]

# Default keeps this always defined so it can be used in details below
default excludes_guests_or_external(_) := false

details := {
	"qualifying_policy_names": [object.get(p, "displayName", null) | some p in qualifying_policies],
	"policies_with_exclusions": exclusion_details,
	"total_policies": policy_count,
}

# 1. Indeterminate: Not enough evidence to decide.
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine Conditional Access device requirements (policies list is missing, not a list, or has policies without usable include lists)",
	"details": {},
} if {
	not evidence_complete
}

# 2. Pass: At least one qualifying policy with no exclusions
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
		"Device code sign-in flow is blocked via %d Conditional Access policy(ies), of which %s have no exclusions",
		[count(qualifying_policies), count(clean_policies)],
	),
	"details": details,
} if {
	evidence_complete
	count(clean_policies) > 0
}

# 3. Fail: No policy block the device code sign-in flow for all users across all cloud apps
result := {
	"status": "failed",
	"reason": null,
	"message": "No enabled Conditional Access policy blocks the device code sign-in flow",
	"details": details,
} if {
	evidence_complete
	count(qualifying_policies) == 0
}

# 4. Needs review: Qualifying policies exist, but every one has exclusions.
# CIS expects only documented, annually reviewed exclusions, which can't be automatically verified
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf(
		"Device code sign-in flow is blocked via %d Conditional Access policy(ies), but each has exclusions; confirm they are documented and reviewed",
		[count(policies_with_exclusions)],
	),
	"details": details,
} if {
	evidence_complete
	count(qualifying_policies) > 0
	count(clean_policies) == 0
}
