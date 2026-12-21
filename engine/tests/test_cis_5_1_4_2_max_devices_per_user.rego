package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_2

import rego.v1

test_compliant_at_maximum if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2.result with input as {"user_device_quota": 20}

	result.status == "passed"
	result.details.user_device_quota == 20
	result.details.recommended_maximum == 20
}

test_compliant_below_maximum if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2.result with input as {"user_device_quota": 10}

	result.status == "passed"
}

test_non_compliant_above_maximum if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2.result with input as {"user_device_quota": 21}

	result.status == "failed"
	result.message == "Maximum devices per user exceeds the CIS recommended limit"
	result.details.user_device_quota == 21
	result.details.recommended_maximum == 20
}

test_evidence_unavailable_null_quota if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2.result with input as {"user_device_quota": null}

	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine maximum devices per user"
}

test_evidence_unavailable_missing_quota if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2.result with input as {}

	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine maximum devices per user"
}

test_evidence_unavailable_invalid_quota_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2.result with input as {"user_device_quota": "twenty"}

	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Maximum devices per user value is invalid"
	result.details.user_device_quota == "twenty"
}
