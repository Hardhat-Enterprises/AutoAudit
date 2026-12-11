# METADATA
# title: Ensure the GA role is not added as a local administrator during Entra join
# description: Prevent Global Administrators from automatically receiving local administrator access on Entra-joined devices.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/devices/assign-local-admin
#   description: Microsoft Entra joined device local administrator management
# custom:
#   control_id: CIS-5.1.4.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.DeviceConfiguration

package cis.microsoft_365_foundations.v6_0_0.control_5_1_4_3

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

value := object.get(input, "global_admins_as_local_admin", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(value)

details := {"enable_global_admins": value}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine whether Global Administrators are added as local administrators",
	"details": {"enable_global_admins": value},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Global Administrators are not automatically added as local administrators",
	"details": details,
} if {
	value == false
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Global Administrators are automatically added as local administrators",
	"details": details,
} if {
	value == true
}
