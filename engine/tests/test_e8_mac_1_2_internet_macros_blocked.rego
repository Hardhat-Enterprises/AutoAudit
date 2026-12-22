package essential_eight.asd_essential_eight.v2025.test_e8_mac_1_2

import rego.v1

control := data.essential_eight.asd_essential_eight.v2025.control_e8_mac_1_2

app_prefix := {
	"word": "user_vendor_msft_policy_config_word16v2~policy~l_microsoftofficeword~l_wordoptions~l_security~l_trustcenter_l_blockmacroexecutionfrominternet",
	"excel": "user_vendor_msft_policy_config_excel16v2~policy~l_microsoftofficeexcel~l_exceloptions~l_security~l_trustcenter_l_blockmacroexecutionfrominternet",
	"ppt": "user_vendor_msft_policy_config_ppt16v2~policy~l_microsoftofficepowerpoint~l_powerpointoptions~l_security~l_trustcenter_l_blockmacroexecutionfrominternet",
}

# A flat setting: the value ends in _1 (block on) or _0 (block off)
internet_setting(app, value) := {"settingInstance": {
	"settingDefinitionId": app_prefix[app],
	"choiceSettingValue": {
		"value": sprintf("%s_%s", [app_prefix[app], value]),
		"children": [],
	},
}}

# A value with no _N suffix - an endswith check would misread it as enabled
internet_setting_unsuffixed(app) := {"settingInstance": {
	"settingDefinitionId": app_prefix[app],
	"choiceSettingValue": {
		"value": app_prefix[app],
		"children": [],
	},
}}

# Assignment objects trimmed to what the policy reads
all_devices := {"id": "a1", "source": "direct", "target": {"@odata.type": "#microsoft.graph.allDevicesAssignmentTarget"}}

all_users := {"id": "a2", "source": "direct", "target": {"@odata.type": "#microsoft.graph.allLicensedUsersAssignmentTarget"}}

group_assignment := {"id": "a3", "source": "direct", "target": {"@odata.type": "#microsoft.graph.groupAssignmentTarget", "groupId": "8f9a0b1c-0000-4000-8000-000000000002"}}

exclusion_assignment := {"id": "a4", "source": "direct", "target": {"@odata.type": "#microsoft.graph.exclusionGroupAssignmentTarget", "groupId": "8f9a0b1c-0000-4000-8000-000000000003"}}

policy_with(name, assignments, settings) := {
	"id": sprintf("id-%s", [name]),
	"name": name,
	"assignments": assignments,
	"settings": settings,
}

all_three(value) := [internet_setting("word", value), internet_setting("excel", value), internet_setting("ppt", value)]

collector(policies) := {"configuration_policies": policies, "total_configuration_policies": count(policies)}

# One policy covering all three apps, assigned to the given targets
one_policy(assignments, settings) := collector([policy_with("E8_MACRO", assignments, settings)])

# --- passed ---

test_passed_all_apps_blocked if {
	result := control.result with input as one_policy([all_devices], all_three("1"))
	result.status == "passed"
	result.reason == null
	result.details.compliant_apps == ["Excel", "PowerPoint", "Word"]
	contains(result.message, "are blocked")
}

test_passed_assigned_to_all_licensed_users if {
	result := control.result with input as one_policy([all_users], all_three("1"))
	result.status == "passed"
}

test_passed_across_multiple_policies if {
	input_data := collector([
		policy_with("Office", [all_devices], [internet_setting("word", "1"), internet_setting("excel", "1")]),
		policy_with("PowerPoint", [all_devices], [internet_setting("ppt", "1")]),
	])
	result := control.result with input as input_data
	result.status == "passed"
	result.details.internet_block_settings_found == 3
}

test_passed_when_a_second_policy_gives_full_coverage if {
	input_data := collector([
		policy_with("Pilot", [group_assignment], all_three("1")),
		policy_with("Tenant", [all_devices], all_three("1")),
	])
	result := control.result with input as input_data
	result.status == "passed"
}

test_passed_when_unreadable_setting_is_covered_by_another_good_policy if {
	input_data := collector([
		policy_with("Broken", [all_devices], [internet_setting_unsuffixed("word")]),
		policy_with("Good", [all_devices], all_three("1")),
	])
	result := control.result with input as input_data
	result.status == "passed"
}

# --- failed: a setting is readable but not in force ---

test_failed_block_switched_off_for_all_apps if {
	result := control.result with input as one_policy([all_devices], all_three("0"))
	result.status == "failed"
	result.reason == null
	result.details.apps_misconfigured == ["Excel", "PowerPoint", "Word"]
}

test_failed_one_app_off if {
	settings := [internet_setting("word", "1"), internet_setting("excel", "0"), internet_setting("ppt", "1")]
	result := control.result with input as one_policy([all_devices], settings)
	result.status == "failed"
	result.details.apps_misconfigured == ["Excel"]
}

test_failed_enabled_but_policy_unassigned if {
	result := control.result with input as one_policy([], all_three("1"))
	result.status == "failed"
	result.details.apps_unassigned == ["Excel", "PowerPoint", "Word"]
}

test_failed_one_app_in_an_unassigned_policy if {
	input_data := collector([
		policy_with("Assigned", [all_devices], [internet_setting("word", "1"), internet_setting("excel", "1")]),
		policy_with("Unassigned", [], [internet_setting("ppt", "1")]),
	])
	result := control.result with input as input_data
	result.status == "failed"
	result.details.apps_unassigned == ["PowerPoint"]
}

test_failed_when_assignments_key_is_absent if {
	policy := {"id": "x", "name": "E8_MACRO", "settings": all_three("1")}
	result := control.result with input as collector([policy])
	result.status == "failed"
}

# --- needs_review: all three apps blocked, coverage unclear ---

test_needs_review_assigned_to_groups_only if {
	result := control.result with input as one_policy([group_assignment], all_three("1"))
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.apps_without_full_coverage == ["Excel", "PowerPoint", "Word"]
}

test_needs_review_all_devices_but_excludes_a_group if {
	result := control.result with input as one_policy([all_devices, exclusion_assignment], all_three("1"))
	result.status == "indeterminate"
	result.reason == "needs_review"
}

test_needs_review_only_one_app_lacks_full_coverage if {
	input_data := collector([
		policy_with("Word and Excel", [all_devices], [internet_setting("word", "1"), internet_setting("excel", "1")]),
		policy_with("PowerPoint pilot", [group_assignment], [internet_setting("ppt", "1")]),
	])
	result := control.result with input as input_data
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.apps_without_full_coverage == ["PowerPoint"]
}

# --- evidence_unavailable ---

test_evidence_unavailable_only_excel_configured if {
	result := control.result with input as one_policy([all_devices], [internet_setting("excel", "1")])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.details.apps_not_configured == ["PowerPoint", "Word"]
}

test_evidence_unavailable_no_internet_block_setting_present if {
	other := {"settingInstance": {"settingDefinitionId": "user_vendor_msft_policy_config_word16v2~policy~l_x_l_other", "choiceSettingValue": {"value": "x_1", "children": []}}}
	result := control.result with input as one_policy([all_devices], [other])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_no_configuration_policies if {
	result := control.result with input as collector([])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_unsuffixed_value if {
	settings := [internet_setting_unsuffixed("word"), internet_setting("excel", "1"), internet_setting("ppt", "1")]
	result := control.result with input as one_policy([all_devices], settings)
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.details.apps_unreadable == ["Word"]
}

test_evidence_unavailable_value_not_zero_or_one if {
	settings := [internet_setting("word", "7"), internet_setting("excel", "1"), internet_setting("ppt", "1")]
	result := control.result with input as one_policy([all_devices], settings)
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_beats_failed_for_other_apps if {
	settings := [internet_setting("word", "0"), internet_setting("ppt", "1")]
	result := control.result with input as one_policy([all_devices], settings)
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_missing_collector_output if {
	result := control.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_harness_wrapped_input if {
	result := control.result with input as {"data": one_policy([all_devices], all_three("1"))}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
