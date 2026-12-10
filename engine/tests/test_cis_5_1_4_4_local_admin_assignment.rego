package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_4

import rego.v1

test_passed_enumerated if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4.result with input as {"local_admin_registering_users_type": "#microsoft.graph.enumeratedDeviceRegistrationMembership", "enable_global_admins": true}
	result.status == "passed"
	result.reason == null
	result.message == "Local administrator assignment during Entra join is limited"
}

test_passed_no_membership if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4.result with input as {"local_admin_registering_users_type": "#microsoft.graph.noDeviceRegistrationMembership", "enable_global_admins": false}
	result.status == "passed"
	result.reason == null
}

test_failed_all_users if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4.result with input as {"local_admin_registering_users_type": "#microsoft.graph.allDeviceRegistrationMembership", "enable_global_admins": true}
	result.status == "failed"
	result.reason == null
	result.message == "All users registering Entra joined devices are assigned local administrator rights"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4.result with input as {"local_admin_registering_users_type": null, "enable_global_admins": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine Entra join local administrator assignment configuration"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_unrecognised_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4.result with input as {"local_admin_registering_users_type": "#microsoft.graph.someFutureNewType"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
