# METADATA
# title: Ensure users are restricted from recovering BitLocker keys
# description: Restrict BitLocker key recovery to admins.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-5.1.4.6
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_4_6

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

value := object.get(input, "allowed_to_read_bitlocker_keys_for_owned_device", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(value)

details := {"allowed_to_read_bitlocker_keys_for_owned_device": value}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine allowedToReadBitlockerKeysForOwnedDevice",
	"details": {"allowed_to_read_bitlocker_keys_for_owned_device": value},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Users are restricted from recovering BitLocker keys (allowedToReadBitlockerKeysForOwnedDevice=false)",
	"details": details,
} if {
	value == false
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Users can recover BitLocker keys (allowedToReadBitlockerKeysForOwnedDevice=true)",
	"details": details,
} if {
	value == true
}
