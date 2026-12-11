package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_2_2

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_2.result with input as {"allowed_to_create_apps": false}
	result.status == "passed"
	result.reason == null
	result.message == "Third party integrated applications are not allowed (allowedToCreateApps=false)"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_2.result with input as {"allowed_to_create_apps": true}
	result.status == "failed"
	result.reason == null
	result.message == "Third party integrated applications are allowed (allowedToCreateApps=true)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_2.result with input as {"allowed_to_create_apps": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateApps"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_2.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateApps"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_2.result with input as {"allowed_to_create_apps": "false"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateApps"
}
