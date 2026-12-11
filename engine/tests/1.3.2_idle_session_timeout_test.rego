package cis.microsoft_365_foundations.v6_0_0.control_1_3_2

import rego.v1

# Passed: timeout is exactly 180 minutes (3 hours)
test_passed_at_180_minutes if {
  r := evaluate_with({"idle_timeout_minutes": 180, "total_policies": 1})
  r.status == "passed"
  r.reason == null
  r.message == "Idle session timeout is set to 3 hours or less"
}

# Passed: timeout is less than 180 minutes
test_passed_at_60_minutes if {
  r := evaluate_with({"idle_timeout_minutes": 60, "total_policies": 1})
  r.status == "passed"
}

# Failed: timeout exceeds 180 minutes
test_failed_at_240_minutes if {
  r := evaluate_with({"idle_timeout_minutes": 240, "total_policies": 1})
  r.status == "failed"
  r.reason == null
  r.message == "Idle session timeout exceeds 3 hours"
}

# Failed: timeout is zero (not a working timeout)
test_failed_when_zero if {
  r := evaluate_with({"idle_timeout_minutes": 0, "total_policies": 1})
  r.status == "failed"
}

# Failed: the collector confirmed there is no timeout policy at all
test_failed_when_no_policy_configured if {
  r := evaluate_with({"idle_timeout_minutes": null, "total_policies": 0})
  r.status == "failed"
  r.message == "No idle session timeout policy is configured"
}

# Indeterminate: a policy exists but its timeout value could not be read
test_indeterminate_when_value_unreadable if {
  r := evaluate_with({"idle_timeout_minutes": null, "total_policies": 1})
  r.status == "indeterminate"
  r.reason == "evidence_unavailable"
  r.message == "Unable to determine the idle session timeout configuration"
}

# Indeterminate: timeout is null and the policy count is missing (missing evidence)
test_indeterminate_when_null if {
  r := evaluate_with({"idle_timeout_minutes": null})
  r.status == "indeterminate"
  r.reason == "evidence_unavailable"
}

# Indeterminate: collector failed to retrieve data
test_indeterminate_on_collector_error if {
  r := evaluate_with({
    "idle_timeout_minutes": null,
    "total_policies": 0,
    "collector_error": "403 Forbidden",
  })
  r.status == "indeterminate"
  r.reason == "evidence_unavailable"
}

# Indeterminate: no evidence at all
test_indeterminate_when_missing if {
  r := evaluate_with({})
  r.status == "indeterminate"
  r.reason == "evidence_unavailable"
}

# Helper: evaluate the policy with a given input
evaluate_with(input_data) := r if {
  r := result with input as input_data
}
