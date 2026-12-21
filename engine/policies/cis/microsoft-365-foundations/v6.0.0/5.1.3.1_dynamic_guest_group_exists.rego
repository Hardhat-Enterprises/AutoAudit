# METADATA
# title: Ensure a dynamic group for guest users is created
# description: Create a dynamic group to manage guest users.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/users/groups-dynamic-membership
#   description: Dynamic membership rules (conceptual)
# custom:
#   control_id: CIS-5.1.3.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Group.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_3_1

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

# The rule has to select guests: user.userType -eq "Guest" (any case). A
# regex can't tell what a -not or -or governs, so a rule with any negation
# (-not, a standalone not, or a negated operator on userType) or any -or
# doesn't count, even if it doesn't touch the guest clause.
#
# Operators are only looked for outside quoted values, so a value like "NOT"
# isn't read as one. A "Guest" value becomes @guest@ first, then every other
# quoted value is blanked.
guest_literal := `(?i)"guest"|'guest'`

quoted_value := `"[^"]*"|'[^']*'`

guest_clause := `(?i)user\.usertype\s+-eq\s+@guest@`

negation := `(?i)(^|[^a-z])-?not([^a-z]|$)`

disjunction := `(?i)(^|[^a-z.])-?or([^a-z]|$)`

negated_user_type := `(?i)user\.usertype\s+-(ne|notin|notcontains|notmatch|notstartswith)\b`

unquoted(rule) := regex.replace(regex.replace(rule, guest_literal, "@guest@"), quoted_value, `""`)

is_guest_rule(rule) if {
  is_string(rule)
  text := unquoted(rule)
  regex.match(guest_clause, text)
  not regex.match(negation, text)
  not regex.match(disjunction, text)
  not regex.match(negated_user_type, text)
}

matching := [g |
  some g in input.dynamic_groups
  rule := g.membershipRule
  rule != null
  is_guest_rule(rule)
]

# Every dynamic group has a membership rule to check. An empty list is
# known evidence: there's no dynamic group at all.
evidence_complete if {
  is_array(input.dynamic_groups)
  every g in input.dynamic_groups {
    is_string(g.membershipRule)
  }
}

# Or one group in the list already targets guests, which is enough to pass.
evidence_complete if {
  is_array(input.dynamic_groups)
  count(matching) > 0
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to check for a dynamic guest user group because group data was missing",
  "details": {"evidence_available": false},
} if {
  not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

compliant_value := count(matching) > 0

msg := sprintf("Found %d dynamic group(s) targeting guest users", [count(matching)]) if {
  count(matching) > 0
} else := "No dynamic guest user group detected"

result := output if {
  evidence_complete

  output := {
    "status": status_for(compliant_value),
    "reason": null,
    "message": msg,
    "details": {
      "dynamic_groups_count": object.get(input, "dynamic_groups_count", count(input.dynamic_groups)),
      "matching_groups": [{"id": g.id, "displayName": g.displayName, "membershipRule": g.membershipRule} | some g in matching],
    },
  }
}

