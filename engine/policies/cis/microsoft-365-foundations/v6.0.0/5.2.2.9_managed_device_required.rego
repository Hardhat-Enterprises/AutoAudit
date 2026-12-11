# METADATA
# title: Ensure a managed device is required for authentication
# description: |
#   Requires that at least one enabled Conditional Access policy requires a
#   compliant (managed) device as a grant control for all users across all
#   cloud applications. CIS expects only documented exclusions which the
#   collector can't see, so a policy with any exclusion is sent for review.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/conditionalaccessgrantcontrols
#   description: Conditional Access grant controls - Microsoft Graph API
# custom:
#   control_id: CIS-5.2.2.9
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_2_9

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

policies := input.policies_requiring_compliant_device if is_array(input.policies_requiring_compliant_device)

# 0 when the key is missing or not a list
default policy_count := 0

policy_count := count(policies)

conditions(p) := object.get(p, "conditions", {})

users_of(p) := object.get(conditions(p), "users", {})

apps_of(p) := object.get(conditions(p), "applications", {})

# Each policy needs the include lists that decide whether it covers all users and all apps.
policy_useable(p) if {
	is_array(object.get(users_of(p), "includeUsers", null))
	is_array(object.get(apps_of(p), "includeApplications", null))
}

evidence_complete if {
	is_array(policies)
	every p in policies {
		policy_useable(p)
	}
}

targets_all_users(p) if {
    "All" in users_of(p).includeUsers
}

targets_all_apps(p) if {
    "All" in apps_of(p).includeApplications
}

qualifying_policies := [p |
    some p in policies
    object.get(p, "state", null) == "enabled"
    targets_all_users(p)
    targets_all_apps(p)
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
	"total_policies_requiring_compliant_device": policy_count,
}

# 1. evidence_unavailable - not enough evidence to decide.
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine Conditional Access device requirements (policies_requiring_compliant_device is missing, not a list, or has policies without usable include lists",
	"details": {},
} if {
	not evidence_complete
}

# 2. pass - at least one qualifying policy has no exclusions
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
            "A managed (compliant) device is required for authentication via %d Conditional Access policy(ies), of which %s have no exclusions",
            [count(qualifying_policies), count(clean_policies)],
        ),
    "details": details,
} if {
	evidence_complete
	count(clean_policies) > 0
}

# 3. fail - no policy requires a compliant device for all users across all cloud apps
result := {
	"status": "failed",
	"reason": null,
	"message": "No enabled Conditional Access policy requires a compliant device for all users across all cloud apps",
    "details": details,
} if {
	evidence_complete
	count(qualifying_policies) == 0
}

# 4. needs_review - qualifying policies exist, but every one has exclusions which a person must review
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf(
		"%d Conditional Access policy(ies) require a compliant device for all users across all cloud apps, but each has exclusions; confirm they are documented and reviewed",
		[count(policies_with_exclusions)],
	),
	"details": details,
} if {
	evidence_complete
	count(qualifying_policies) > 0
	count(clean_policies) == 0
}
