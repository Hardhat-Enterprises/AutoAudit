# METADATA
# title: Ensure AMSI scanning is enabled for Office macros
# description: |
#   Ensure Microsoft Office macros are scanned by AMSI before execution.
#   A good setting that is not assigned to all devices or all users, or that excludes a group, returns
#   indeterminate (needs_review), since the devices it reaches can't be confirmed from configuration.
# custom:
#   control_id: E8-MAC-1.3
#   framework: essential-eight
#   benchmark: asd-essential-eight
#   version: v2025
#   severity: high
#   service: Intune
#   maturity_level: ML1
#   requires_permissions:
#   - DeviceManagementConfiguration.Read.All

package essential_eight.asd_essential_eight.v2025.control_e8_mac_1_3

import rego.v1

amsi_setting_id := "user_vendor_msft_policy_config_office16v2~policy~l_microsoftofficesystem~l_securitysettings_l_macroruntimescanscope"

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

default configuration_policies := []

configuration_policies := input.configuration_policies if is_array(input.configuration_policies)

input_present if is_array(input.configuration_policies)

# Values end in "_<enum>". Compare the last segment rather than using endswith
enum_suffix(value) := suffix if {
	parts := split(value, "_")
	suffix := parts[count(parts) - 1]
}

# The top-level value only shows that the policy is enabled (_1) or not (_0).
# The actual AMSI scan scope is stored in choiceSettingValue.children[0].choiceSettingValue.value
selected_scope(instance) := scope if {
	children := object.get(instance, ["choiceSettingValue", "children"], [])
	count(children) > 0
	scope := enum_suffix(object.get(children[0], ["choiceSettingValue", "value"], ""))
} else := "unset"

# Scope values: 0 = scanning off, 1 and 2 = scanning on. Anything else can't be read.
readable_scopes := {"0", "1", "2"}

compliant_scopes := {"1", "2"}

# Assignment target types from Graph
broad_target_types := {
	"#microsoft.graph.allDevicesAssignmentTarget",
	"#microsoft.graph.allLicensedUsersAssignmentTarget",
}

exclusion_target_type := "#microsoft.graph.exclusionGroupAssignmentTarget"

target_types(policy) := {t |
	some a in object.get(policy, "assignments", [])
	t := object.get(object.get(a, "target", {}), "@odata.type", "")
}

amsi_settings contains entry if {
	some policy in configuration_policies
	some setting in object.get(policy, "settings", [])
	instance := object.get(setting, "settingInstance", {})
	object.get(instance, "settingDefinitionId", "") == amsi_setting_id

	types := target_types(policy)

	entry := {
		"policy_name": object.get(policy, "name", ""),
		"policy_enabled": enum_suffix(object.get(instance, ["choiceSettingValue", "value"], "")) == "1",
		"assigned": count(object.get(policy, "assignments", [])) > 0,
		"scope": selected_scope(instance),
		"all_devices_or_users": count(types & broad_target_types) > 0,
		"excludes_group": exclusion_target_type in types,
	}
}

# A setting that is on, scanning, and assigned to something
setting_compliant(entry) if {
	entry.policy_enabled
	entry.scope in compliant_scopes
	entry.assigned
}

# A good setting that also reaches every device or user and excludes no group
setting_fully_covers(entry) if {
	setting_compliant(entry)
	entry.all_devices_or_users
	not entry.excludes_group
}

good_settings := [e | some e in amsi_settings; setting_compliant(e)]

fully_covering_settings := [e | some e in amsi_settings; setting_fully_covers(e)]

unreadable_settings := [e | some e in amsi_settings; not e.scope in readable_scopes]

# A good setting exists
evidence_complete if {
	input_present
	count(good_settings) > 0
}

# No good settings, but all have readable values
evidence_complete if {
	input_present
	count(amsi_settings) > 0
	count(unreadable_settings) == 0
}

details := {
	"setting_id": amsi_setting_id,
	"total_configuration_policies": count(configuration_policies),
	"amsi_settings_found": count(amsi_settings),
	"good_settings": count(good_settings),
	"unreadable_settings": count(unreadable_settings),
	"fully_covering_settings": count(fully_covering_settings),
	"settings_evidence": sort([e | some e in amsi_settings]),
}

# 1. evidence_unavailable - the setting is missing, or its value can't be read.
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine AMSI macro scanning (no macroruntimescanscope setting found, or its value can't be read)",
	"details": details,
} if {
	not evidence_complete
}

# 2. pass - scanning is on, and a good setting covers all devices or users with no excluded group
result := {
	"status": "passed",
	"reason": null,
	"message": "AMSI scanning is enabled for Office macros",
	"details": details,
} if {
	evidence_complete
	count(fully_covering_settings) > 0
}

# 3. fail - a setting is readable but non-compliant: scope off, policy off, or not assigned
result := {
	"status": "failed",
	"reason": null,
	"message": "AMSI scanning is not enabled with a compliant scan scope",
	"details": details,
} if {
	evidence_complete
	count(good_settings) == 0
}

# 4. needs_review - scanning is on, but no good policy covers all devices or users without excluding a group
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": "AMSI scanning is enabled, but no good policy is assigned to all devices or all users without excluding a group - confirm which devices are covered",
	"details": details,
} if {
	evidence_complete
	count(good_settings) > 0
	count(fully_covering_settings) == 0
}
