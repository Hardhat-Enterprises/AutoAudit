# METADATA
# title: Ensure 'Access reviews' for privileged roles are configured
# description: Configure access reviews for privileged roles.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/accessreviewset
#   description: Access reviews
# custom:
#   control_id: CIS-5.3.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: EntraID
#   requires_permissions:
#   - AccessReview.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_3_3

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

status_for(true) := "passed"
status_for(false) := "failed"

evidence_complete if {
  is_array(input.access_review_definitions)
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine access reviews for privileged roles",
  "details": {"evidence_available": false},
} if {
  not evidence_complete
}

is_role_query(q) if contains(q, "role")
is_role_query(q) if contains(q, "directoryrole")

# Best-effort: compliant if any access review definition query references role-based scope.
default compliant := false

compliant if {
  some d in input.access_review_definitions
  scope := d.scope
  q := lower(scope.query)
  is_role_query(q)
}

msg := sprintf(
  "Found %d access review definition(s) that appear to target roles",
  [count([d | some d in input.access_review_definitions; is_role_query(lower(d.scope.query))])],
) if {
  compliant
}

msg := "No access review definitions appear to target privileged roles" if not compliant

# Best-effort: treat as compliant if any access review definition query references role-based scope.
result := output if {
  evidence_complete
  defs := input.access_review_definitions
  role_reviews := [d |
    some d in defs
    scope := d.scope
    q := lower(scope.query)
    is_role_query(q)
  ]

  output := {
    "status": status_for(compliant),
    "reason": null,
    "message": msg,
    "details": {
      "total_reviews": count(defs),
      "role_reviews_count": count(role_reviews),
      "sample_role_review_ids": [d.id | some d in role_reviews],
    },
  }
}
