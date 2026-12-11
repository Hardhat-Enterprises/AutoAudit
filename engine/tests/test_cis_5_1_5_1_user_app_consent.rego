package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_5_1

import rego.v1

test_passed_empty_list if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": []}}
	result.status == "passed"
	result.reason == null
	result.message == "Users cannot consent to apps (no user-default-low or user-default-legacy consent policy assigned)"
}

test_passed_owned_resource_only if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": ["ManagePermissionGrantsForOwnedResource.microsoft-dynamically-managed-permissions-for-team"]}}
	result.status == "passed"
	result.reason == null
}

test_failed_user_default_low if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": ["ManagePermissionGrantsForSelf.microsoft-user-default-low"]}}
	result.status == "failed"
	result.reason == null
	result.message == "Users can consent to apps (ManagePermissionGrantsForSelf.microsoft-user-default-low assigned)"
}

test_failed_user_default_legacy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": ["ManagePermissionGrantsForSelf.microsoft-user-default-legacy"]}}
	result.status == "failed"
	result.reason == null
}

test_failed_legacy_with_owned_resource if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1.result with input as {"default_user_role_permissions": {"permissionGrantPoliciesAssigned": ["ManagePermissionGrantsForOwnedResource.microsoft-dynamically-managed-permissions-for-team", "ManagePermissionGrantsForSelf.microsoft-user-default-legacy"]}}
	result.status == "failed"
	result.reason == null
	result.message == "Users can consent to apps (ManagePermissionGrantsForSelf.microsoft-user-default-legacy assigned)"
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
