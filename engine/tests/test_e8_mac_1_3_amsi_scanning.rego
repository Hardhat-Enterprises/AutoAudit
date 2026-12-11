package essential_eight.asd_essential_eight.v2025.test_e8_mac_1_3

import rego.v1

control := data.essential_eight.asd_essential_eight.v2025.control_e8_mac_1_3

amsi_setting_id := "user_vendor_msft_policy_config_office16v2~policy~l_microsoftofficesystem~l_securitysettings_l_macroruntimescanscope"

# Scope values: 0 = scanning off, 1 and 2 = scanning on
amsi_setting(scope_value) := {"settingInstance": {
	"settingDefinitionId": amsi_setting_id,
	"choiceSettingValue": {
		"value": sprintf("%s_1", [amsi_setting_id]),
		"children": [{"choiceSettingValue": {"value": scope_value}}],
	},
}}

# The policy itself switched off (_0)
amsi_setting_policy_disabled(scope_value) := {"settingInstance": {
	"settingDefinitionId": amsi_setting_id,
	"choiceSettingValue": {
		"value": sprintf("%s_0", [amsi_setting_id]),
		"children": [{"choiceSettingValue": {"value": scope_value}}],
	},
}}

amsi_setting_no_children := {"settingInstance": {
	"settingDefinitionId": amsi_setting_id,
	"choiceSettingValue": {
		"value": sprintf("%s_1", [amsi_setting_id]),
		"children": [],
	},
}}

all_devices := {"id": "a1", "target": {"@odata.type": "#microsoft.graph.allDevicesAssignmentTarget"}}

all_users := {"id": "a2", "target": {"@odata.type": "#microsoft.graph.allLicensedUsersAssignmentTarget"}}

group_assignment := {"id": "a3", "target": {"@odata.type": "#microsoft.graph.groupAssignmentTarget", "groupId": "g1"}}

exclusion_assignment := {"id": "a4", "target": {"@odata.type": "#microsoft.graph.exclusionGroupAssignmentTarget", "groupId": "g2"}}

policy_with(name, assignments, settings) := {
	"id": sprintf("id-%s", [name]),
	"name": name,
	"assignments": assignments,
	"settings": settings,
}

collector(policies) := {"configuration_policies": policies}

# --- passed ---

test_passed_scope_1_all_devices if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices], [amsi_setting("amsi_scan_scope_1")])])
	result.status == "passed"
	result.reason == null
	contains(result.message, "AMSI scanning is enabled")
	result.details.fully_covering_settings == 1
}

test_passed_scope_2_all_licensed_users if {
	result := control.result with input as collector([policy_with("Macro security", [all_users], [amsi_setting("amsi_scan_scope_2")])])
	result.status == "passed"
}

test_passed_when_a_second_policy_gives_full_coverage if {
	result := control.result with input as collector([
		policy_with("Pilot", [group_assignment], [amsi_setting("amsi_scan_scope_1")]),
		policy_with("Tenant", [all_devices], [amsi_setting("amsi_scan_scope_2")]),
	])
	result.status == "passed"
}

test_passed_when_unreadable_setting_is_covered_by_another_good_policy if {
	result := control.result with input as collector([
		policy_with("Broken", [all_devices], [amsi_setting_no_children]),
		policy_with("Good", [all_devices], [amsi_setting("amsi_scan_scope_1")]),
	])
	result.status == "passed"
}

# --- failed: readable, but scanning isn't in force ---

test_failed_scope_0_scanning_off if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices], [amsi_setting("amsi_scan_scope_0")])])
	result.status == "failed"
	result.reason == null
	contains(result.message, "not enabled")
}

test_failed_policy_switched_off if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices], [amsi_setting_policy_disabled("amsi_scan_scope_2")])])
	result.status == "failed"
}

test_failed_good_scope_but_policy_unassigned if {
	result := control.result with input as collector([policy_with("Macro security", [], [amsi_setting("amsi_scan_scope_1")])])
	result.status == "failed"
}

test_failed_when_assignments_key_is_absent if {
	policy := {"id": "x", "name": "Macro security", "settings": [amsi_setting("amsi_scan_scope_1")]}
	result := control.result with input as collector([policy])
	result.status == "failed"
}

# --- needs_review: scanning on, coverage unclear ---

test_needs_review_assigned_to_groups_only if {
	result := control.result with input as collector([policy_with("Macro security", [group_assignment], [amsi_setting("amsi_scan_scope_1")])])
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.good_settings == 1
	result.details.fully_covering_settings == 0
}

test_needs_review_all_devices_but_excludes_a_group if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices, exclusion_assignment], [amsi_setting("amsi_scan_scope_2")])])
	result.status == "indeterminate"
	result.reason == "needs_review"
}

# --- evidence_unavailable ---

test_evidence_unavailable_setting_missing if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices], [])])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_no_configuration_policies if {
	result := control.result with input as collector([])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_no_scope_selected if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices], [amsi_setting_no_children])])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.details.unreadable_settings == 1
}

test_evidence_unavailable_scope_not_0_1_2 if {
	result := control.result with input as collector([policy_with("Macro security", [all_devices], [amsi_setting("amsi_scan_scope_9")])])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_missing_collector_output if {
	result := control.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
