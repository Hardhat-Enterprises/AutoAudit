# METADATA
# title: Ensure the maximum number of devices per user is limited
# description: Limit the maximum number of devices a user can register.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/devices/device-management-azure-portal
#   description: Microsoft Entra device settings
# custom:
#   control_id: CIS-5.1.4.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.DeviceConfiguration

package cis.microsoft_365_foundations.v6_0_0.control_5_1_4_2

import rego.v1

recommended_maximum := 20

evidence := input if is_object(input) else := {}

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

evidence_complete if is_number(object.get(evidence, "user_device_quota", null))

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": message,
	"details": {
		"evidence_available": false,
		"user_device_quota": object.get(evidence, "user_device_quota", null),
		"recommended_maximum": recommended_maximum,
	},
} if {
	not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

default compliant := false

compliant if {
	evidence.user_device_quota != null
	is_number(evidence.user_device_quota)
	evidence.user_device_quota <= recommended_maximum
}

result := {
	"status": status_for(compliant),
	"reason": null,
	"message": message,
	"details": {
		"user_device_quota": object.get(evidence, "user_device_quota", null),
		"recommended_maximum": recommended_maximum,
	},
} if {
	evidence_complete
}

message := "Maximum devices per user is within the CIS recommended limit" if {
	compliant
}

message := "Maximum devices per user exceeds the CIS recommended limit" if {
	evidence.user_device_quota != null
	is_number(evidence.user_device_quota)
	evidence.user_device_quota > recommended_maximum
}

message := "Unable to determine maximum devices per user" if {
	object.get(evidence, "user_device_quota", null) == null
}

message := "Maximum devices per user value is invalid" if {
	evidence.user_device_quota != null
	not is_number(evidence.user_device_quota)
}
