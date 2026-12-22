# METADATA
# title: Ensure administrative accounts use licenses with a reduced application footprint
# description: |
#   Administrative accounts should use licenses that avoid broad user-application workloads
#   such as Exchange Online, Microsoft Teams, or Office desktop suites where identity-only
#   SKUs are sufficient. CIS accepts an administrative account that is elevated through PIM;
#   the collector can't distinguish PIM-activated from permament assignments yet, so a failed
#   result carries a note for the reviewer.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.1.4
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - User.Read.All
#   - RoleManagement.Read.Directory

package cis.microsoft_365_foundations.v6_0_0.control_1_1_4

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

pim_note := "The CIS benchmark accepts PIM-activated accounts; confirm these are not permanent assignments."

# Checks whether admin_accounts as returned by the collector is both present and an array
admins := input.admin_accounts if is_array(input.admin_accounts)

# Default value in case admins array is missing/empty
default admin_count := 0

admin_count := count(admins)
admins_present if admin_count > 0

# Each admin needs the uses_reduced_license_footprint flag set to true or false
all_flags_usable if {
    every a in admins {
        is_boolean(object.get(a, "uses_reduced_license_footprint", null))
    }
}

# Enough evidence to determine a pass or fail result
evidence_complete if {
    admins_present
    all_flags_usable
}

evidence_problem := "No administrative accounts were returned for assessment" if {
    not admins_present
} else := "One or more administrative accounts has no useable uses_reduced_license_footprint value"

# Determine admins with a high-footprint license enabled
violating := [ a |
    some a in admins
    object.get(a, "uses_reduced_license_footprint", null) == false
]

#1. Not enough evidence to decide a pass or fail
result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": evidence_problem,
    "details": {"evidence_complete": false}
} if {
    not evidence_complete
}

# 2. Every admin has no license or an approved identity-only one
result := {
    "status": "passed",
    "reason": null,
    "message": sprintf("All %d administrative account(s) use reduced license footprints", [admin_count]),
    "affected_resources": [],
    "details": {
        "total_admin_accounts": admin_count,
        "violating_admin_count": 0,
    },
} if {
    evidence_complete
    count(violating) == 0
}

# 3. At least one admin has a high-footprint license enabled
result := {
    "status": "failed",
    "reason": null,
	"message": sprintf(
		"%d of %d administrative account(s) have high-footprint application licenses enabled. %s",
		[count(violating), admin_count, pim_note],
	),
    "affected_resources": [upn |
        some a in violating
        upn := object.get(a, "userPrincipalName", null)
        upn != null
    ],
    "details": {
        "total_admin_accounts": admin_count,
        "violating_admin_count": count(violating),
        "note": pim_note,
        "violations": [{
            "userPrincipalName": object.get(a, "userPrincipalName", null),
            "displayName": object.get(a, "displayName", null),
            "admin_roles": object.get(a, "admin_roles", []),
            "high_footprint_service_plans_enabled": object.get(a, "high_footprint_service_plans_enabled", []),
            "sku_part_numbers": object.get(a, "sku_part_numbers", []),
        } |
        some a in violating
        ],
    },
} if {
    evidence_complete
    count(violating) > 0
}
