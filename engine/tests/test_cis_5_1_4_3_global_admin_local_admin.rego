package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_3

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_3.result with input as {"global_admins_as_local_admin": false}
	result.status == "passed"
	result.reason == null
	result.message == "Global Administrators are not automatically added as local administrators"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_3.result with input as {"global_admins_as_local_admin": true}
	result.status == "failed"
	result.reason == null
	result.message == "Global Administrators are automatically added as local administrators"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_3.result with input as {"global_admins_as_local_admin": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine whether Global Administrators are added as local administrators"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_3.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine whether Global Administrators are added as local administrators"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_3.result with input as {"global_admins_as_local_admin": "false"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine whether Global Administrators are added as local administrators"
}
