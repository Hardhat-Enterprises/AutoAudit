# METADATA
# title: Essential Eight - MFA required for privileged users and Microsoft 365 services
# description: |
#   Checks whether Conditional Access policies exist that require Multi-Factor
#   Authentication (MFA) for privileged users and for access to Microsoft 365
#   services, as required by the Essential Eight MFA mitigation strategy.
#
#   This control addresses the enforcement gap between the CIS MFA controls
#   (which check authentication capability and configuration) and the Essential
#   Eight requirement, which requires MFA to be applied in specific access
#   scenarios.
#
#   A passed result requires at least one enabled Conditional Access policy that
#   requires MFA, targets all users, applies to all cloud apps (covering M365
#   services) and has no exclusions. If the only qualifying policies have
#   exclusions or target a subset of users (roles or groups), the collector
#   can't confirm full coverage, so the result is sent for review.
#
#   Research reference: 26T1-SEC-EG-001, 26T1-SEC-EG-003
#
# related_resources:
# - ref: https://www.cyber.gov.au/resources-business-and-government/essential-cybersecurity/essential-eight
#   description: Australian Cyber Security Centre - Essential Eight
# - ref: https://learn.microsoft.com/en-us/entra/identity/conditional-access/overview
#   description: Microsoft Entra ID - Conditional Access overview
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/conditionalaccesspolicy
#   description: Conditional Access policies - Microsoft Graph API
# custom:
#   control_id: E8-MFA-2.1
#   framework: essential-eight
#   benchmark: asd-essential-eight
#   version: v2025
#   severity: critical
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All
#   - RoleManagement.Read.Directory

package essential_eight.asd_essential_eight.v2025.control_e8_mfa_2_1

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# ---------------------------------------------------------------------------
# Evidence
# ---------------------------------------------------------------------------

# Undefined when the key is missing or not a list
all_users_policies := input.policies_requiring_mfa_for_all_users if is_array(input.policies_requiring_mfa_for_all_users)

privileged_role_policies := input.policies_requiring_mfa_for_privileged_roles if is_array(input.policies_requiring_mfa_for_privileged_roles)

lists_present if {
	all_users_policies
	privileged_role_policies
}

all_policies := array.concat(all_users_policies, privileged_role_policies)

# Every policy must say whether it covers all apps. Those that do must also say
# whether they have exclusions and whether they target all users
policy_flags_usable(p) if {
	is_boolean(object.get(p, "targets_all_apps", null))
	object.get(p, "targets_all_apps", null) == false
}

policy_flags_usable(p) if {
	object.get(p, "targets_all_apps", null) == true
	is_boolean(object.get(p, "has_exclusions", null))
	is_boolean(object.get(p, "targets_all_users", null))
}

all_flags_usable if {
	every p in all_policies {
		policy_flags_usable(p)
	}
}

# Enough evidence to decide passed, failed or needs_review
evidence_complete if {
	lists_present
	all_flags_usable
}

evidence_problem := "policies_requiring_mfa_for_all_users or policies_requiring_mfa_for_privileged_roles is missing or not a list" if {
	not lists_present
} else := "One or more MFA policies are missing a usable targets_all_apps, has_exclusions or targets_all_users value"

# ---------------------------------------------------------------------------
# Classification
# ---------------------------------------------------------------------------

# MFA policies that apply to all cloud apps (covers Microsoft 365 services)
qualifying_policies := [p |
	some p in all_policies
	object.get(p, "targets_all_apps", null) == true
]

# Qualifying policies that also target all users with no exclusions AKA full coverage
full_coverage_policies := [p |
	some p in qualifying_policies
	object.get(p, "targets_all_users", null) == true
	object.get(p, "has_exclusions", null) == false
]

# Qualifying policies that can't be confirmed as full coverage: they have
# exclusions, or target only some users (roles or groups)
review_policies := [p |
	some p in qualifying_policies
	not is_full_coverage(p)
]

is_full_coverage(p) if {
	object.get(p, "targets_all_users", null) == true
	object.get(p, "has_exclusions", null) == false
}

policy_name(p) := object.get(p, "display_name", null)

# Counts and names shared by every evaluated result.
details := {
	"total_ca_policies": object.get(input, "total_policies", null),
	"enabled_ca_policies": object.get(input, "enabled_policies_count", null),
	"mfa_policies_count": object.get(input, "mfa_policies_count", null),
	"qualifying_policies_count": count(qualifying_policies),
	"full_coverage_policy_names": [policy_name(p) | some p in full_coverage_policies],
	"review_policies": [{
		"display_name": policy_name(p),
		"has_exclusions": object.get(p, "has_exclusions", null),
		"targets_all_users": object.get(p, "targets_all_users", null),
	} |
		some p in review_policies
	],
	"privileged_roles_in_tenant": object.get(input, "privileged_roles_count", null),
	"all_mfa_policy_names": object.get(input, "all_mfa_policy_names", []),
}

# ---------------------------------------------------------------------------
# Results
# ---------------------------------------------------------------------------

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": evidence_problem,
	"details": {},
} if {
	not evidence_complete
}

# 2. pass - at least one policy requires MFA for all users on all apps with no exclusions
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
		"MFA is enforced via %d Conditional Access policy(ies) covering all users and Microsoft 365 services with no exclusions",
		[count(full_coverage_policies)],
	),
	"details": details,
} if {
	evidence_complete
	count(full_coverage_policies) > 0
}

# 3. fail - No MFA policy covers all cloud apps
result := {
	"status": "failed",
	"reason": null,
	"message": "No enabled Conditional Access policy found that requires MFA for privileged users or all users and covers Microsoft 365 services (all cloud apps)",
	"details": details,
} if {
	evidence_complete
	count(qualifying_policies) == 0
}

# 4. needs_review - MFA policies cover all cloud apps, but every one has exclusions
# or targets only some users (roles or groups), so full coverage can't be confirmed
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf(
		"%d MFA Conditional Access policy(ies) cover all cloud apps but each has exclusions or targets only some users; confirm privileged users and all required users are covered",
		[count(review_policies)],
	),
	"details": details,
} if {
	evidence_complete
	count(qualifying_policies) > 0
	count(full_coverage_policies) == 0
}
