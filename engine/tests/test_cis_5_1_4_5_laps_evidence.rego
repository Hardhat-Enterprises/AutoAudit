package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_5

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_5.result with input as {"laps_enabled": true}
	result.status == "passed"
	result.reason == null
	result.message == "Microsoft Entra Local Administrator Password Solution (LAPS) is enabled"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_5.result with input as {"laps_enabled": false}
	result.status == "failed"
	result.reason == null
	result.message == "Microsoft Entra Local Administrator Password Solution (LAPS) is not enabled"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_5.result with input as {"laps_enabled": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine whether LAPS is enabled"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_5.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine whether LAPS is enabled"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_5.result with input as {"laps_enabled": "true"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine whether LAPS is enabled"
}
