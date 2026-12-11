# METADATA
# title: Ensure Local Administrator Password Solution is enabled
# description: Ensure Microsoft Entra Local Administrator Password Solution (LAPS) is enabled
# control_id: CIS-5.1.4.5
# framework: cis
# benchmark: microsoft-365-foundations
# version: v6.0.0
# severity: high
# service: EntraID
# requires_permissions:
#   - Policy.Read.DeviceConfiguration

package cis.microsoft_365_foundations.v6_0_0.control_5_1_4_5

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

value := object.get(input, "laps_enabled", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(value)

details := {
	"laps_enabled": value,
	"local_admin_password_settings": object.get(input, "local_admin_password_settings", null),
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine whether LAPS is enabled",
	"details": {"laps_enabled": value},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Microsoft Entra Local Administrator Password Solution (LAPS) is enabled",
	"details": details,
} if {
	value == true
}

result := {
	"status": "failed",
	"reason": null,
	"message": "Microsoft Entra Local Administrator Password Solution (LAPS) is not enabled",
	"details": details,
} if {
	value == false
}
