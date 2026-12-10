package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_1

import rego.v1

test_passed_selected_users if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_users": ["user-1"], "azure_ad_join_allowed_groups": []}
	result.status == "passed"
	result.reason == null
	result.message == "Device join is restricted to selected users/groups"
}

test_failed_all_users if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_users": "all"}
	result.status == "failed"
	result.reason == null
	result.message == "Device join is allowed for all users (allowedUsers=all)"
}

test_failed_all_users_any_case if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_users": "All"}
	result.status == "failed"
	result.reason == null
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {"azure_ad_join_allowed_users": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine device join restrictions"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine device join restrictions"
}
