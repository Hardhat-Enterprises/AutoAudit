# METADATA
# title: Ensure 'AuditBypassEnabled' is not enabled on mailboxes
# description: |
#   Mailbox audit bypass allows specified accounts to perform actions without
#   generating audit entries. No mailboxes should have AuditBypassEnabled set
#   to True, as this creates blind spots in security monitoring.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.1.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_1_3

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

exception_note := "CIS allows audit bypass on accounts with a written exception; confirm each account listed has one"

accounts_with_bypass := input.accounts_with_bypass_enabled if is_array(input.accounts_with_bypass_enabled)

evidence_complete if {
    is_array(input.accounts_with_bypass_enabled)
    input.bypass_count == count(accounts_with_bypass)
}

bypassed_names := [object.get(a, "Name", null) | some a in accounts_with_bypass]

# 1. indeterminate - not enough evidence to decide
result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine if any accounts have mailbox audit bypass enabled",
  "details": {},
} if {
  not evidence_complete
}

# 2. pass - no accounts have bypass enabled
result := {
  "status": "passed",
  "reason": null,
  "message": "No accounts have mailbox audit bypass enabled",
  "details": {
        "accounts_with_bypass_enabled": 0,
        "bypassed_accounts": []
    },
} if {
  evidence_complete
  count(accounts_with_bypass) == 0
}

# 3. needs_review - at least one account has bypass enabled, which is allowed with a documented exception
result := {
  "status": "indeterminate",
  "reason": "needs_review",
  "message": sprintf("%d account(s) have mailbox audit bypass enabled. %s", [count(accounts_with_bypass), exception_note]),
  "details": {
        "accounts_with_bypass_enabled": count(accounts_with_bypass),
        "bypassed_accounts": bypassed_names
        },
} if {
  evidence_complete
  count(accounts_with_bypass) > 0
}
