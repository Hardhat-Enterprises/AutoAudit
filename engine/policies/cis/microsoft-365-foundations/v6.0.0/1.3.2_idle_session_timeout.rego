# METADATA
# title: Ensure 'Idle session timeout' is set to '3 hours (or less)' for unmanaged devices
# description: |
#   Idle session timeout signs users out of Microsoft 365 web apps after a period
#   of inactivity. Setting this to 3 hours or less reduces the risk of unauthorized
#   access from unattended or unmanaged devices.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.3.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_1_3_2

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

timeout := object.get(input, "idle_timeout_minutes", null)

total_policies := object.get(input, "total_policies", null)

collector_error := object.get(input, "collector_error", null)

collector_failed if {
  is_string(collector_error)
  collector_error != ""
}

timeout_details := {
  "idle_timeout_minutes": timeout,
  "idle_timeout_hours": timeout_hours,
  "total_policies": total_policies,
  "collector_error": collector_error,
}

timeout_hours := round((timeout / 60) * 100) / 100 if is_number(timeout)

default timeout_hours := null

# The collector returned zero timeout policies, so no idle timeout is configured.
no_policy_configured if {
  not collector_failed
  total_policies == 0
}

# Runs first. Evidence is complete when there is a numeric timeout, or the
# collector confirmed that no timeout policy exists.
evidence_complete if {
  not collector_failed
  is_number(timeout)
}

evidence_complete if no_policy_configured

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine the idle session timeout configuration",
  "affected_resources": [],
  "details": timeout_details,
} if {
  not evidence_complete
}

result := {
  "status": "failed",
  "reason": null,
  "message": "No idle session timeout policy is configured",
  "affected_resources": ["Idle session timeout is not set"],
  "details": timeout_details,
} if {
  no_policy_configured
  not is_number(timeout)
}

result := {
  "status": "passed",
  "reason": null,
  "message": "Idle session timeout is set to 3 hours or less",
  "affected_resources": [],
  "details": timeout_details,
} if {
  evidence_complete
  is_number(timeout)
  timeout > 0
  timeout <= 180
}

result := {
  "status": "failed",
  "reason": null,
  "message": "Idle session timeout exceeds 3 hours",
  "affected_resources": ["Idle session timeout exceeds the maximum of 3 hours (180 minutes)"],
  "details": timeout_details,
} if {
  evidence_complete
  is_number(timeout)
  not timeout_within_limit
}

timeout_within_limit if {
  timeout > 0
  timeout <= 180
}
