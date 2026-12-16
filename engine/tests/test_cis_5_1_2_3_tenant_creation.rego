package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_2_3

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_3.result with input as {"allowed_to_create_tenants": false}
	result.status == "passed"
	result.reason == null
	result.message == "Non-admin users cannot create tenants (allowedToCreateTenants=false)"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_3.result with input as {"allowed_to_create_tenants": true}
	result.status == "failed"
	result.reason == null
	result.message == "Non-admin users can create tenants (allowedToCreateTenants=true)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_3.result with input as {"allowed_to_create_tenants": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateTenants"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_3.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateTenants"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_2_3.result with input as {"allowed_to_create_tenants": "false"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToCreateTenants"
}
