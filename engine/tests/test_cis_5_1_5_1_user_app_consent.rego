package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_5_1

import rego.v1

test_passed_empty_list if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": []}}
	result.status == "passed"
	result.reason == null
	result.message == "User consent to apps is disabled (permissionGrantPoliciesAssigned is empty)"
}

test_failed_policy_assigned if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": ["ManagePermissionGrantsForSelf.microsoft-user-default-legacy"]}}
	result.status == "failed"
	result.reason == null
	result.message == "User consent to apps is enabled/restricted (permissionGrantPoliciesAssigned has 1 entries)"
}

test_indeterminate_list_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {}}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine user consent settings (permissionGrantPoliciesAssigned missing)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
