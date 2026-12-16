package cis.microsoft_365_foundations.v6_0_0.test_7_2_1

import rego.v1

# ---------------------------------------------------------------------------
# Test: compliant — legacy auth protocols disabled
# ---------------------------------------------------------------------------

test_compliant_legacy_auth_disabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_1.result with input as {"legacy_auth_protocols_enabled": false}
    result.status == "passed"
    result.reason == null
    result.details.legacy_auth_protocols_enabled == false
    count(result.affected_resources) == 0
}

# ---------------------------------------------------------------------------
# Test: non-compliant — legacy auth protocols enabled
# ---------------------------------------------------------------------------

test_non_compliant_legacy_auth_enabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_1.result with input as {"legacy_auth_protocols_enabled": true}
    result.status == "failed"
    result.reason == null
    result.details.legacy_auth_protocols_enabled == true
    count(result.affected_resources) == 1
}

# ---------------------------------------------------------------------------
# Test: indeterminate — evidence missing/null
# ---------------------------------------------------------------------------

test_indeterminate_missing_evidence if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_1.result with input as {"legacy_auth_protocols_enabled": null}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.legacy_auth_protocols_enabled == null
}

# ---------------------------------------------------------------------------
# Test: result structure contains all expected fields
# ---------------------------------------------------------------------------

test_result_details_structure if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_1.result with input as {"legacy_auth_protocols_enabled": false}
    _ = result.status
    _ = result.message
    _ = result.affected_resources
    _ = result.details.legacy_auth_protocols_enabled
}
