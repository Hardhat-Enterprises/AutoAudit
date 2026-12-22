# METADATA
# title: Ensure external sharing is restricted by security group
# description: |
#   Ensures only members of approved security groups can share SharePoint and
#   OneDrive content externally (GuestSharingGroupAllowListInTenantByPrincipalIdentity).
#
#   Passes only when external sharing is disabled tenant-wide
#   (SharingCapability = 0). SharingCapability is the tenant ceiling: no site
#   or OneDrive can share more openly than it allows, so nobody can share
#   externally and a group restriction adds nothing.
#
#   When groups are set, whether they are an effective restriction depends on
#   who is in them, which needs a person to judge. The result is
#   indeterminate (needs_review), while a null, empty or blank list fails.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-7.2.8
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: SharePoint
#   data_collector_id: sharepoint.pnp.tenant
#   requires_permissions:
#   - SharePoint.Admin

package cis.microsoft_365_foundations.v6_0_0.control_7_2_8

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

ALLOW_LIST_FIELD := "GuestSharingGroupAllowListInTenantByPrincipalIdentity"

# The collector turns a missing field into null, so the raw tenant is checked for the field itself
tenant_has_allow_list if ALLOW_LIST_FIELD in object.keys(input.tenant)

allow_list := object.get(input, "guest_sharing_group_allow_list", null)

sharing_capability := input.sharing_capability if is_number(input.sharing_capability)

sharing_disabled if sharing_capability == 0

# Unset can come back as null; otherwise the list must really be a list to be useable
allow_list_useable if allow_list == null

allow_list_useable if is_array(allow_list)

evidence_complete if sharing_disabled

evidence_complete if {
	is_number(sharing_capability)
	not sharing_disabled
	tenant_has_allow_list
	allow_list_useable
}

default configured_groups := []

configured_groups := [group |
	some group in allow_list
	is_string(group)
	trim_space(group) != ""
] if {
	is_array(allow_list)
}
# Null, empty and blank lists all mean no group is set
no_groups_set if allow_list == null

no_groups_set if {
	is_array(allow_list)
	count(configured_groups) == 0
}

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine which security groups may share externally (sharing_capability is not a number, or sharing is enabled and the tenant has no GuestSharingGroupAllowListInTenantByPrincipalIdentity field)",
	"details": {},
} if {
	not evidence_complete
}

# 2. pass - external sharing is disabled tenant-wide, so nobody can share externally.
result := {
	"status": "passed",
	"reason": null,
	"message": "External sharing is disabled tenant-wide, so no security group restriction is required",
	"details": {"sharing_capability": sharing_capability},
} if {
	evidence_complete
	sharing_disabled
}

# 3. fail - sharing is on and no security group restricts it.
result := {
	"status": "failed",
	"reason": null,
	"message": "External sharing is not restricted to specific security groups",
	"details": {"sharing_capability": sharing_capability},
} if {
	evidence_complete
	not sharing_disabled
	no_groups_set
}

# 4. needs_review - sharing is on and limited to groups. Whether that is an effective restriction depends on who is in them.
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": "External sharing is limited to security groups; review that their membership is restricted to approved users",
	"details": {
		"sharing_capability": sharing_capability,
		"guest_sharing_group_allow_list": configured_groups,
	},
} if {
	evidence_complete
	not sharing_disabled
	count(configured_groups) > 0
}
