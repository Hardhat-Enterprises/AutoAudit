package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_5_2

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2.result with input as {"is_enabled": true}
	result.status == "passed"
	result.reason == null
	result.message == "Admin consent workflow is enabled"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2.result with input as {"is_enabled": false}
	result.status == "failed"
	result.reason == null
	result.message == "Admin consent workflow is disabled"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2.result with input as {"is_enabled": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine admin consent workflow state"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine admin consent workflow state"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2.result with input as {"is_enabled": "true"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine admin consent workflow state"
}

test_passed_with_reviewers if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_2.result with input as {"is_enabled": true, "reviewers": [{"query": "/users/1"}]}
	result.status == "passed"
	result.reason == null
}
