package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_1

import rego.v1

test_passed_selected_users if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_to_join_type": "#microsoft.graph.enumeratedDeviceRegistrationMembership", "azure_ad_join_allowed_users": ["user-1"], "azure_ad_join_allowed_groups": []}
	result.status == "passed"
	result.reason == null
	result.message == "Device join is restricted to selected users/groups or no one"
}

test_passed_no_one if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_to_join_type": "#microsoft.graph.noDeviceRegistrationMembership"}
	result.status == "passed"
	result.reason == null
}

test_failed_all_users if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_to_join_type": "#microsoft.graph.allDeviceRegistrationMembership"}
	result.status == "failed"
	result.reason == null
	result.message == "Device join is allowed for all users (allowedToJoin=allDeviceRegistrationMembership)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_to_join_type": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine device join restrictions"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_unrecognised_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_to_join_type": "#microsoft.graph.someFutureNewType"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
