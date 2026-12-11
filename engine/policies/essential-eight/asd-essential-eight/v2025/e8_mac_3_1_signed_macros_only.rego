# METADATA
# title: Ensure only digitally signed macros from trusted publishers can execute
# description: |
#   Ensure the VBA Macro Notification Setting is set to "Disable all except digitally signed macros" across Word, Excel and Powerpoint (ML3 tightening of E8-MAC-1.1).
#   A good setting that is not assigned to all devices or all users, or that excludes a group, returns
#   indeterminate (needs_review), since the devices it reaches can't be confirmed from configuration.
# related_resources:
# - ref: https://www.cyber.gov.au/resources-business-and-government/essential-cyber-security/essential-eight
#   description: ASD Essential Eight Maturity Model
# custom:
#   control_id: E8-MAC-3.1
#   framework: essential_eight
#   benchmark: asd_essential_eight
#   version: v2025
#   severity: high
#   service: Intune
#   maturity_level: ML3
#   requires_permissions:
#   - DeviceManagementConfiguration.Read.All

package essential_eight.asd_essential_eight.v2025.control_e8_mac_3_1

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# --Matching constants--

# Match on the leaf only, not the full ID. Per-app prefixes are inconsistent.
# Powerpoint's prefix is "ppt16v2" but its category says "powerpoint"
# There's no clean {app} substitution that rebuilds the full string
# Using 'contains' on the leaf sidesteps that.
vba_leaf := "l_vbawarningspolicy"

# Enum "3" on the nested child value = "disable all except digitally signed macros"
# is the only setting that satisfies ML3.
# Unlike E8-MAC-1.1, which accepts {"2","3","4"} as baseline, this control is strict check,
# so only "3" counts.
compliant_levels := {"3"}

# The three office apps this controller covers
required_apps := {"excel", "ppt", "word"}

# Readable messages - maps internal keys to display names
app_display := {"excel": "Excel", "ppt": "PowerPoint", "word": "Word"}

# ---Guard Logic for malformed or wrapped input---

# The worker hands us the collector's output directly, so there's no data wrapper at runtime.
# A data wrapper only shows up in fixture files saved by engine/scripts/test_collector.py.
# This check confirms we got the shape we expect before we try to evaluate it.
input_present if {
    is_array(input.configuration_policies)
}

default configuration_policies := []

configuration_policies := input.configuration_policies if is_array(input.configuration_policies)


# ----Nested Value Extraction----

# Values encode the selection as a trailing "_<enum>". Compare the last segment
# rather than using endswith, since the ID itself can end in a digit.
enum_suffix(value)  := suffix if {
    parts := split(value, "_")
    suffix := parts[count(parts) - 1]
}

# Extracts the app key (excel/ppt/word) from settingDefinitionId's prefix
# by trimming off its first "~" delimited segment.
app_of(definition_id) := app if {
    prefix := split(definition_id, "~")[0]
    app := trim_suffix(trim_prefix(prefix, "user_vendor_msft_policy_config_"), "16v2")
}

app_label(app) := object.get(app_display, app, app)

labels(apps) := sort([app_label(a) | some a in apps])

list_or_none(apps) := "none" if {
    count(apps) == 0
} else := concat(", ", labels(apps))

# The top-level value only means "policy Enabled"; the macro level itself is in
# children[0]. The child's own settingDefinitionId varies per app, so only its
# value is read.
selected_level(instance) := level if {
    children := object.get(instance, ["choiceSettingValue", "children"], [])
    count(children) > 0
    level := enum_suffix(object.get(children[0], ["choiceSettingValue", "value"], ""))
} else := "unset"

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

# Levels the setting can hold: 1 = enable all, 2 = disable with notification,
# 3 = signed only, 4 = disable without notification
readable_levels := {"1", "2", "3", "4"}

# -----Evidence collection across policies-----

# Scans every policy for the VBA leaf or setting pair and captures what we need to judge each app:
# is the policy on, what level is it set to, is it actually assigned
vba_settings contains entry if {
    some policy in configuration_policies
    some setting in object.get(policy, "settings", [])
    instance := object.get(setting, "settingInstance", {})
    definition_id := object.get(instance, "settingDefinitionId", "")
    contains(definition_id, vba_leaf)

    types := target_types(policy)

    entry := {
        "app": app_of(definition_id),
        "policy_name": object.get(policy, "name", ""),
        "policy_enabled": enum_suffix(object.get(instance, ["choiceSettingValue", "value"], "")) == "1",
        "assigned": count(object.get(policy, "assignments", [])) > 0,
        "level": selected_level(instance),
        "all_devices_or_users": count(types & broad_target_types) > 0,
		"excludes_group": exclusion_target_type in types,
    }
}

# -----Compliance Rules-----

# Compliant only if the policy is on, locked to level 3, and assigned.
# A correct but unassigned policy reaches no device, so it doesn't count.
setting_compliant(entry) if {
    entry.policy_enabled
    entry.level in compliant_levels
    entry.assigned
}

# A good setting that also reaches every device or user and excludes no group
setting_fully_covers(entry) if {
	setting_compliant(entry)
	entry.all_devices_or_users
	not entry.excludes_group
}

configured_apps contains entry.app if {
    some entry in vba_settings
}

compliant_apps contains entry.app if {
    some entry in vba_settings
    setting_compliant(entry)
}

fully_covered_apps contains entry.app if {
	some entry in vba_settings
	setting_fully_covers(entry)
}

apps_unassigned contains entry.app if {
    some entry in vba_settings
    not entry.assigned
}

# Apps with a setting whose level can't be read (no child value, or not 1 to 4).
apps_unreadable contains entry.app if {
	some entry in vba_settings
	not entry.level in readable_levels
}

missing_apps = required_apps - compliant_apps

unconfigured_apps = required_apps - configured_apps

misconfigured_apps := missing_apps - unconfigured_apps

apps_without_full_coverage := required_apps - fully_covered_apps

# An app is judgeable if it has a good setting, or it has settings and none of them are unreadable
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
	"vba_settings_found": count(vba_settings),
	"compliant_apps": labels(compliant_apps & required_apps),
	"unconfigured_apps": labels(unconfigured_apps),
	"misconfigured_apps": labels(misconfigured_apps),
	"apps_unassigned": labels(apps_unassigned & required_apps),
	"apps_unreadable": labels(apps_unreadable & required_apps),
	"apps_without_full_coverage": labels(apps_without_full_coverage),
	"settings_evidence": sort([e | some e in vba_settings]),
}

# 1. evidence_unavailable - a VBA macro setting is missing for Word, Excel or PowerPoint, or its level can't be read
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": sprintf(
		"Unable to determine the VBA Macro Notification Setting. Not configured: %s. Level unreadable: %s.",
		[list_or_none(unconfigured_apps), list_or_none(apps_unreadable & required_apps)],
	),
	"details": details,
} if {
	not evidence_complete
}

# 2. pass - good for all three apps, and each has a good setting for all devices or users with no excluded group
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
		"Only digitally signed macros are allowed for %s.",
		[concat(", ", labels(required_apps))],
	),
	"details": details,
} if {
	evidence_complete
	count(missing_apps) == 0
	count(apps_without_full_coverage) == 0
}

# 3. failed - setting is readable but non-compliant: macros enabled, policy off, or not assigned
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"Only digitally signed macros are not enforced for %d of %d required apps (%s). Present but not in force: %s.",
		[count(missing_apps), count(required_apps), list_or_none(missing_apps), list_or_none(misconfigured_apps)],
	),
	"details": details,
} if {
	evidence_complete
	count(missing_apps) > 0
}

# 4. needs_review - all three apps are good, but for some app no good policy covers all devices or users without excluding a group
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf(
		"Only digitally signed macros are enforced for all three apps, but no good policy is assigned to all devices or all users without excluding a group for: %s - confirm which devices are covered",
		[list_or_none(apps_without_full_coverage)],
	),
	"details": details,
} if {
	evidence_complete
	count(missing_apps) == 0
	count(apps_without_full_coverage) > 0
}
