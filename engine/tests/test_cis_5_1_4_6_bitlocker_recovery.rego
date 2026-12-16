package cis.microsoft_365_foundations.v6_0_0.test_control_5_1_4_6

import rego.v1

test_passed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_6.result with input as {"allowed_to_read_bitlocker_keys_for_owned_device": false}
	result.status == "passed"
	result.reason == null
	result.message == "Users are restricted from recovering BitLocker keys (allowedToReadBitlockerKeysForOwnedDevice=false)"
}

test_failed if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_6.result with input as {"allowed_to_read_bitlocker_keys_for_owned_device": true}
	result.status == "failed"
	result.reason == null
	result.message == "Users can recover BitLocker keys (allowedToReadBitlockerKeysForOwnedDevice=true)"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_6.result with input as {"allowed_to_read_bitlocker_keys_for_owned_device": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToReadBitlockerKeysForOwnedDevice"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_6.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToReadBitlockerKeysForOwnedDevice"
}

test_indeterminate_wrong_type if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_5_1_4_6.result with input as {"allowed_to_read_bitlocker_keys_for_owned_device": "false"}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine allowedToReadBitlockerKeysForOwnedDevice"
}
