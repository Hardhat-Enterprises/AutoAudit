# METADATA
# title: Ensure local administrator assignment is limited during Entra join
# description: Ensure users registering Microsoft Entra joined devices are not automatically granted local administrator privileges.
# custom:
#   control_id: CIS-5.1.4.4
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.DeviceConfiguration

package cis.microsoft_365_foundations.v6_0_0.control_5_1_4_4

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

membership_type := object.get(input, "local_admin_registering_users_type", null)

known_membership_types := {
	"#microsoft.graph.enumeratedDeviceRegistrationMembership",
	"#microsoft.graph.noDeviceRegistrationMembership",
	"#microsoft.graph.allDeviceRegistrationMembership",
}

local_admin_details := {
	"local_admin_registering_users_type": membership_type,
	"global_admins_enabled": object.get(input, "enable_global_admins", null),
}

# Runs first. The membership type must be one we recognise.
evidence_complete if membership_type in known_membership_types

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine Entra join local administrator assignment configuration",
	"details": local_admin_details,
} if {
	not evidence_complete
}

result := {
	"status": "failed",
	"reason": null,
	"message": "All users registering Entra joined devices are assigned local administrator rights",
	"details": local_admin_details,
} if {
	membership_type == "#microsoft.graph.allDeviceRegistrationMembership"
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Local administrator assignment during Entra join is limited",
	"details": local_admin_details,
} if {
	evidence_complete
	membership_type != "#microsoft.graph.allDeviceRegistrationMembership"
}
