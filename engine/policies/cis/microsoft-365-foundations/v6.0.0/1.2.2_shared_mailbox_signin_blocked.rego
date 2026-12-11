# METADATA
# title: Ensure sign-in to shared mailboxes is blocked
# description: |
#   Shared mailboxes should not allow direct sign-in. Users should access them
#   through their own accounts using delegated permissions.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.2.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.ManageAsApp

package cis.microsoft_365_foundations.v6_0_0.control_1_2_2

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

default compliant := false

# Runs first. Missing or malformed shared mailbox evidence cannot be assessed.
result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine shared mailbox sign-in status: shared mailbox evidence is missing",
  "affected_resources": [],
  "details": {}
} if {
  not evidence_present
}

# Fail closed: shared_mailboxes must be present as a list. An empty list is
# valid (the tenant has no shared mailboxes), but a missing or malformed value
# is missing evidence and must not pass.
evidence_present if is_array(input.shared_mailboxes)

shared_mailboxes := input.shared_mailboxes if evidence_present

non_compliant_mailboxes := [
  mailbox |
  some mailbox in shared_mailboxes
  object.get(mailbox, "account_disabled", null) == false
]

blocked_mailboxes := [
  mailbox |
  some mailbox in shared_mailboxes
  object.get(mailbox, "account_disabled", null) == true
]

unknown_status_mailboxes := [
  mailbox |
  some mailbox in shared_mailboxes
  not is_boolean(object.get(mailbox, "account_disabled", null))
]

compliant if {
  evidence_present
  count(unknown_status_mailboxes) == 0
  count(non_compliant_mailboxes) == 0
}

status_details := {
  "total_shared_mailboxes": count(shared_mailboxes),
  "blocked_sign_in_count": count(blocked_mailboxes),
  "direct_sign_in_enabled_count": count(non_compliant_mailboxes),
  "unknown_status_count": count(unknown_status_mailboxes)
} if evidence_present

# A known failure takes priority over unknown status: if any mailbox allows
# direct sign-in, fail and list it, even when other mailboxes are unknown.
result := output if {
  evidence_present
  count(non_compliant_mailboxes) > 0

  output := {
    "status": "failed",
    "reason": null,
    "message": sprintf(
      "%d of %d shared mailbox(es) allow direct sign-in.",
      [count(non_compliant_mailboxes), count(shared_mailboxes)]
    ),
    "affected_resources": non_compliant_mailboxes,
    "details": status_details
  }
}

# No known failure, but some mailboxes could not be checked.
result := output if {
  evidence_present
  count(non_compliant_mailboxes) == 0
  count(unknown_status_mailboxes) > 0

  output := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": sprintf(
      "Unable to determine sign-in status for %d shared mailbox(es).",
      [count(unknown_status_mailboxes)]
    ),
    "affected_resources": unknown_status_mailboxes,
    "details": status_details
  }
}

# Every shared mailbox has sign-in blocked, or there are none.
result := output if {
  compliant

  output := {
    "status": "passed",
    "reason": null,
    "message": pass_message(count(shared_mailboxes)),
    "affected_resources": [],
    "details": status_details
  }
}

pass_message(0) := "No shared mailboxes found."

pass_message(total) := msg if {
  total > 0
  msg := sprintf("Sign-in is blocked for all %d shared mailbox(es).", [total])
}
