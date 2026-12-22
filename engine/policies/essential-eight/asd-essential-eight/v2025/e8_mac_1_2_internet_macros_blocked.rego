# METADATA
# title: Ensure macros in files originating from the internet are blocked
# description: |
#   Ensure the "Block macros from running in Office files from the Internet" setting is enabled across Word, Excel and PowerPoint.
#   A good setting that is not assigned to all devices or all users, or that excludes a group, returns
#   indeterminate (needs_review), since the devices it reaches can't be confirmed from configuration.
# related_resources:
# - ref: https://www.cyber.gov.au/resources-business-and-government/essential-cyber-security/essential-eight
#   description: ASD Essential Eight Maturity Model
# custom:
#   control_id: E8-MAC-1.2
#   framework: essential-eight
#   benchmark: asd-essential-eight
#   version: v2025
#   severity: high
#   service: Intune
#   maturity_level: ML1
#   requires_permissions:
#   - DeviceManagementConfiguration.Read.All

package essential_eight.asd_essential_eight.v2025.control_e8_mac_1_2

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# Per-app prefixes are inconsistent (PowerPoint is ppt16v2 in the prefix but
# 'powerpoint' in the category), so match on the leaf rather than rebuilding
# the full ID per app.
internet_block_leaf := "l_blockmacroexecutionfrominternet"

# This setting is flat: no child enum to descend into. The top-level value ends
# in _1 when the block is enabled.
enabled_suffix := "1"

required_apps := {"excel", "ppt", "word"}

app_display := {"excel": "Excel", "ppt": "PowerPoint", "word": "Word"}

# The worker passes the collector's return value straight to OPA, so the input is
# the collector output itself, with no wrapper around it.
input_present if {
  is_array(input.configuration_policies)
}

default configuration_policies := []

configuration_policies := input.configuration_policies if is_array(input.configuration_policies)

# Compare the last underscore-separated segment, not endswith: the setting ID
# itself ends in "...frominternet", so a suffix check would misread an
# unsuffixed value as enabled.
enum_suffix(value) := suffix if {
  parts := split(value, "_")
  suffix := parts[count(parts) - 1]
}

app_of(definition_id) := app if {
  prefix := split(definition_id, "~")[0]
  app := trim_suffix(trim_prefix(prefix, "user_vendor_msft_policy_config_"), "16v2")
}

app_label(app) := object.get(app_display, app, app)

labels(apps) := sort([app_label(a) | some a in apps])

list_or_none(apps) := "none" if {
  count(apps) == 0
} else := concat(", ", labels(apps))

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

# The value ends in _1 when the block is on and _0 when it is off
readable_values := {"0", "1"}

internet_block_settings contains entry if {
  some policy in configuration_policies
  some setting in object.get(policy, "settings", [])
  instance := object.get(setting, "settingInstance", {})
  definition_id := object.get(instance, "settingDefinitionId", "")
  contains(definition_id, internet_block_leaf)

  types := target_types(policy)
	value := enum_suffix(object.get(instance, ["choiceSettingValue", "value"], ""))

  entry := {
    "app": app_of(definition_id),
    "policy_name": object.get(policy, "name", ""),
    "value": value,
		"enabled": value == enabled_suffix,
		"assigned": count(object.get(policy, "assignments", [])) > 0,
		"all_devices_or_users": count(types & broad_target_types) > 0,
		"excludes_group": exclusion_target_type in types,
  }
}

# An unassigned policy reaches no device, so an enabled setting alone is not evidence of compliance
setting_compliant(entry) if {
  entry.enabled
  entry.assigned
}

# A good setting that also reaches every device or user and excludes no group.
setting_fully_covers(entry) if {
	setting_compliant(entry)
	entry.all_devices_or_users
	not entry.excludes_group
}

apps_unassigned contains entry.app if {
  some entry in internet_block_settings
  not entry.assigned
}

configured_apps contains entry.app if {
  some entry in internet_block_settings
}

compliant_apps contains entry.app if {
  some entry in internet_block_settings
  setting_compliant(entry)
}

fully_covered_apps contains entry.app if {
	some entry in internet_block_settings
	setting_fully_covers(entry)
}

# Apps with a setting whose value can't be read.
apps_unreadable contains entry.app if {
	some entry in internet_block_settings
	not entry.value in readable_values
}

missing_apps := required_apps - compliant_apps

apps_not_configured := required_apps - configured_apps

apps_misconfigured := missing_apps - apps_not_configured

apps_without_full_coverage := required_apps - fully_covered_apps

# An app is judgeable if it has a good setting, or it has settings and all are readable
app_evidence_ok(app) if app in compliant_apps

app_evidence_ok(app) if {
	app in configured_apps
	not app in apps_unreadable
}

evidence_complete if {
	input_present
	every app in required_apps {
		app_evidence_ok(app)
	}
}

details := {
	"total_configuration_policies": count(configuration_policies),
	"internet_block_settings_found": count(internet_block_settings),
	"compliant_apps": labels(compliant_apps & required_apps),
	"apps_not_configured": labels(apps_not_configured),
	"apps_misconfigured": labels(apps_misconfigured),
	"apps_unassigned": labels(apps_unassigned & required_apps),
	"apps_unreadable": labels(apps_unreadable & required_apps),
	"apps_without_full_coverage": labels(apps_without_full_coverage),
	"settings_evidence": sort([e | some e in internet_block_settings]),
}

# 1. evidence_unavailable - the setting is missing for Word, Excel or PowerPoint, or its value cannot be read
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": sprintf(
		"Unable to determine the internet macro block setting. Not configured: %s. Value unreadable: %s.",
		[list_or_none(apps_not_configured), list_or_none(apps_unreadable & required_apps)],
	),
	"details": details,
} if {
	not evidence_complete
}

# 2. pass - good for all three apps, and each has a good setting for all devices or users with no exclusions
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
		"Macros in files originating from the internet are blocked for %s.",
		[concat(", ", labels(required_apps))],
	),
	"details": details,
} if {
	evidence_complete
	count(missing_apps) == 0
	count(apps_without_full_coverage) == 0
}

# 3. fail - evidence is complete but non-compliant: block is off, or policy not assigned
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"Macros from internet-sourced files are not blocked for %d of %d required apps (%s). Present but not in force: %s.",
		[count(missing_apps), count(required_apps), list_or_none(missing_apps), list_or_none(apps_misconfigured)],
	),
	"details": details,
} if {
	evidence_complete
	count(missing_apps) > 0
}

# 4. needs_review - all three apps are good, but for some app no good policy covers all devices or users, or it excludes a group
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf(
		"Internet macros are blocked for all three apps, but no good policy is assigned to all devices or all users without excluding a group for: %s - confirm which devices are covered",
		[list_or_none(apps_without_full_coverage)],
	),
	"details": details,
} if {
	evidence_complete
	count(missing_apps) == 0
	count(apps_without_full_coverage) > 0
}
