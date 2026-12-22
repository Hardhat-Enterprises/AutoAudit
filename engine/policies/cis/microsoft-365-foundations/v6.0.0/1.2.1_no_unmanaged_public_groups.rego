# METADATA
# title: Ensure that only organizationally managed/approved public groups exist
# description: |
#   Public groups should be reviewed and managed by the organization.
#   The collector can't tell whether a public group is approved, so any public
#   groups are sent for review and this control cannot fail automatically.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.2.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Group.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_1_2_1

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

publics := input.public_groups if is_array(input.public_groups)

evidence_complete if is_array(input.public_groups)

compliant_value := true if { count(publics) == 0 } else := false if { true }

#1. public_groups is missing or not a list
result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine public group configuration (public_groups is missing or not a list)",
  "details": {},
} if {
  not evidence_complete
}

# 2. No public groups exist
result := {
  "status": "passed",
  "reason": null,
  "message": "No public groups exist",
  "details": {
    "total_groups": object.get(input, "total_groups", null),
    "public_groups_count": 0,
    "public_groups": [],
  },
} if {
  evidence_complete
  compliant_value == true
}

# 3. Public groups exist and need to be reviewed by a person to see if they are organisationally approved
result := {
  "status": "indeterminate",
  "reason": "needs_review",
  "message": sprintf("%d public group(s) exist and require organisational approval", [count(publics)]),
  "details": {
    "total_groups": object.get(input, "total_groups", null),
    "public_groups_count": count(publics),
    "public_groups": [{"id": g.id, "displayName": g.displayName} | some g in publics],
  },
} if {
  evidence_complete
  compliant_value == false
}
