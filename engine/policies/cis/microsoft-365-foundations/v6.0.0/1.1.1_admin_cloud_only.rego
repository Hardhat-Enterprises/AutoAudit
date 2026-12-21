# METADATA
# title: Ensure Administrative accounts are cloud-only
# description: |
#   Administrative accounts should not be synced from on-premises Active Directory.
#   Cloud-only accounts reduce the attack surface by not being tied to on-premises
#   infrastructure, preventing lateral movement from compromised on-prem environments.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.1.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: critical
#   service: EntraID
#   requires_permissions:
#   - User.Read.All
#   - RoleManagement.Read.Directory

package cis.microsoft_365_foundations.v6_0_0.control_1_1_1

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

# Runs first. A tenant always has at least one administrator, so a missing,
# null or empty admin list means the data didn't come back.
evidence_complete if {
    is_array(input.admin_accounts)
    count(input.admin_accounts) > 0
}

admin_accounts := input.admin_accounts if evidence_complete

synced_admins := [a | some a in admin_accounts; a.on_premises_sync_enabled == true]

admin_details := {
    "total_admin_accounts": count(admin_accounts),
    "synced_admin_count": count(synced_admins),
    "cloud_only_admin_count": count(admin_accounts) - count(synced_admins),
    "synced_admins": [{"userPrincipalName": a.userPrincipalName, "displayName": a.displayName, "admin_roles": a.admin_roles} | some a in synced_admins],
} if evidence_complete

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to check administrative accounts because no admin account data was returned",
    "affected_resources": [],
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

result := {
    "status": "failed",
    "reason": null,
    "message": sprintf("%d of %d administrative account(s) are synced from on-premises AD", [count(synced_admins), count(admin_accounts)]),
    "affected_resources": [a.userPrincipalName | some a in synced_admins],
    "details": admin_details,
} if {
    evidence_complete
    count(synced_admins) > 0
}

result := {
    "status": "passed",
    "reason": null,
    "message": sprintf("All %d administrative account(s) are cloud-only", [count(admin_accounts)]),
    "affected_resources": [],
    "details": admin_details,
} if {
    evidence_complete
    count(synced_admins) == 0
}
