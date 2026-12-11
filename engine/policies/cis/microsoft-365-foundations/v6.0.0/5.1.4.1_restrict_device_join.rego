# METADATA
# title: Ensure the ability to join devices to Entra is restricted
# description: Restrict device join to authorized users.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/devices/device-join
#   description: Device join settings (conceptual)
# custom:
#   control_id: CIS-5.1.4.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.DeviceConfiguration

package cis.microsoft_365_foundations.v6_0_0.control_5_1_4_1

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

membership_type := object.get(input, "azure_ad_join_allowed_to_join_type", null)

known_membership_types := {
	"#microsoft.graph.enumeratedDeviceRegistrationMembership",
	"#microsoft.graph.noDeviceRegistrationMembership",
	"#microsoft.graph.allDeviceRegistrationMembership",
}

join_details := {
	"allowed_to_join_type": membership_type,
	"allowed_users": object.get(input, "azure_ad_join_allowed_users", null),
	"allowed_groups": object.get(input, "azure_ad_join_allowed_groups", null),
	"user_device_quota": object.get(input, "user_device_quota", null),
}

# Runs first. The allowedToJoin membership type must be one we recognise,
# the same way 5.1.4.4 handles registeringUsers.
evidence_complete if membership_type in known_membership_types

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine device join restrictions",
	"details": join_details,
} if {
	not evidence_complete
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Device join is allowed for all users (allowedToJoin=allDeviceRegistrationMembership)",
	"details": join_details,
} if {
	membership_type == "#microsoft.graph.allDeviceRegistrationMembership"
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Device join is restricted to selected users/groups or no one",
	"details": join_details,
} if {
	evidence_complete
	membership_type != "#microsoft.graph.allDeviceRegistrationMembership"
}
