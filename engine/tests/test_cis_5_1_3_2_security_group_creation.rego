package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_3_2

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_3_2.result with input as {"allowed_to_create_security_groups": false}
	result.status == "passed"
	result.reason == null
	result.message == "Users cannot create security groups (allowedToCreateSecurityGroups=false)"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_3_2.result with input as {"allowed_to_create_security_groups": true}
	result.status == "failed"
	result.reason == null
	result.message == "Users can create security groups (allowedToCreateSecurityGroups=true)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_3_2.result with input as {"allowed_to_create_security_groups": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateSecurityGroups"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_3_2.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateSecurityGroups"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_3_2.result with input as {"allowed_to_create_security_groups": "false"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateSecurityGroups"
}
