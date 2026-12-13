package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_6_3

import rego.v1

test_passed_admins_and_inviters if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3.result with input as {"allow_invites_from": "adminsAndGuestInviters"}
	result.status == "passed"
	result.reason == null
	result.message == "Guest invitations are limited to admins and Guest Inviter role or more restrictive (allowInvitesFrom=adminsAndGuestInviters)"
}

test_failed_everyone if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3.result with input as {"allow_invites_from": "everyone"}
	result.status == "failed"
	result.reason == null
	result.message == "Guest invitations are not sufficiently restricted (allowInvitesFrom=everyone)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3.result with input as {"allow_invites_from": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowInvitesFrom"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_empty if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3.result with input as {"allow_invites_from": ""}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_passed_none if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_6_3.result with input as {"allow_invites_from": "none"}
	result.status == "passed"
	result.reason == null
	result.message == "Guest invitations are limited to admins and Guest Inviter role or more restrictive (allowInvitesFrom=none)"
}
