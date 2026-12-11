package cis.microsoft_365_foundations.v6_0_0.test_control_2_1_2

import rego.v1

test_passed_enabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"enable_file_filter": true}
	result.status == "passed"
	result.reason == null
	result.message == "The 'Enable the common attachments filter' is On."
}

test_passed_from_default_policy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"default_policy": {"EnableFileFilter": true}}
	result.status == "passed"
	result.reason == null
}

test_failed_disabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"enable_file_filter": false}
	result.status == "failed"
	result.reason == null
	result.message == "The 'Enable the common attachments filter' is Off."
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine the 'Enable the common attachments filter' status."
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"enable_file_filter": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_collector_error if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"enable_file_filter": false, "collector_error": "Access denied"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_default_policy_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"default_policy": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_failed_default_policy_null_top_level_off if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_2.result with input as {"default_policy": null, "enable_file_filter": false}
	result.status == "failed"
	result.reason == null
}
