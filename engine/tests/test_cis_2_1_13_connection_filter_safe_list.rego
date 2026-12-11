package cis.microsoft_365_foundations.v6_0_0.test_control_2_1_13

import rego.v1

test_passed_off if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {"enable_safe_list": false}
	result.status == "passed"
	result.reason == null
	result.message == "EnableSafeList is False for Exchange Online Hosted Connection Filter"
}

test_passed_from_default_policy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {"default_policy": {"EnableSafeList": false}}
	result.status == "passed"
	result.reason == null
}

test_failed_on if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {"enable_safe_list": true}
	result.status == "failed"
	result.reason == null
	result.message == "EnableSafeList is not False for Exchange Online Hosted Connection Filter"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine the EnableSafeList status in Exchange Online Hosted Connection Filter"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {"enable_safe_list": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_default_policy_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {"default_policy": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_failed_default_policy_null_safe_list_on if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_13.result with input as {"default_policy": null, "enable_safe_list": true}
	result.status == "failed"
	result.reason == null
}
