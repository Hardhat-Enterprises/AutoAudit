# METADATA
# title: Ensure 'Access reviews' for Guest Users are configured
# description: Configure access reviews for guest users.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/accessreviewset
#   description: Access reviews
# custom:
#   control_id: CIS-5.3.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - AccessReview.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_3_2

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
  "message": "Unable to determine guest access reviews",
  "details": {"evidence_available": false},
} if {
  not evidence_complete
}

default compliant := false

compliant if guest_review_count > 0

guest_review_count := count([review |
  some review in input.access_review_definitions
  contains(lower(review.scope.query), "guest")
])

msg := "Guest user access reviews are configured" if compliant
msg := "No guest user access reviews are configured" if not compliant

result := output if {
  evidence_complete

  output := {
    "status": status_for(compliant),
    "reason": null,
    "message": msg,
    "details": {
      "total_reviews": count(input.access_review_definitions),
      "guest_reviews_count": guest_review_count,
    },
  }
}
