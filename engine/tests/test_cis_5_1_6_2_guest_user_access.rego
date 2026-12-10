package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_6_2

import rego.v1

test_passed_limited if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2.result with input as {"guest_user_role_id": "10dae51f-b6af-4016-8d66-8c2a99b929b3"}
	result.status == "passed"
	result.reason == null
	result.message == "Guest user access is restricted"
}

test_passed_most_restrictive if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2.result with input as {"guest_user_role_id": "2af84b1e-32c8-42b7-82bc-daa82404023b"}
	result.status == "passed"
	result.reason == null
}

test_failed_same_as_members if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2.result with input as {"guest_user_role_id": "a0b1b346-4d3e-4e8b-98f8-753987be4970"}
	result.status == "failed"
	result.reason == null
	result.message == "Guest user access is NOT restricted (guests have member-like permissions)"
}

test_failed_unknown_role if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2.result with input as {"guest_user_role_id": "00000000-0000-0000-0000-000000000000"}
	result.status == "failed"
	result.reason == null
	result.message == "Guest user access is NOT restricted (guestUserRoleId=00000000-0000-0000-0000-000000000000)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2.result with input as {"guest_user_role_id": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine guestUserRoleId"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_2.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
