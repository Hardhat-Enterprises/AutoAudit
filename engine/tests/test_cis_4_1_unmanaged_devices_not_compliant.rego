package cis.microsoft_365_foundations.v6_0_0.test_control_4_1

import rego.v1

test_passed_both_enabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_4_1.result with input as {"secure_by_default": true, "is_scheduled_action_enabled": true, "compliance_policy_summaries": [{}]}
	result.status == "passed"
	result.reason == null
	result.message == "Devices without a compliance policy are treated as not compliant (secureByDefault & scheduled actions enabled)"
}

test_failed_secure_by_default_off if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_4_1.result with input as {"secure_by_default": false, "is_scheduled_action_enabled": true}
	result.status == "failed"
	result.reason == null
	result.message == "Intune compliance defaults are not sufficiently strict"
}

test_failed_scheduled_off if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_4_1.result with input as {"secure_by_default": true, "is_scheduled_action_enabled": false}
	result.status == "failed"
	result.reason == null
}

test_failed_wins_over_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_4_1.result with input as {"secure_by_default": false}
	result.status == "failed"
	result.reason == null
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_4_1.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine Intune compliance defaults"
}

test_indeterminate_one_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_4_1.result with input as {"secure_by_default": true, "is_scheduled_action_enabled": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
