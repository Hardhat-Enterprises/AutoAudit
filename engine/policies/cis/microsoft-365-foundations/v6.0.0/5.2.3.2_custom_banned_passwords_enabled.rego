# METADATA
# title: Ensure custom banned passwords lists are used
# description: Configure custom banned password list. The check must be on and the list populated. A blank list fails whatever the check setting says.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/authentication/concept-password-ban-bad
#   description: Password protection and banned passwords (conceptual)
# custom:
#   control_id: CIS-5.2.3.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Directory.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_3_2

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

# Read the raw setting. The collector's banned_password_list_enabled is false
# both when the setting is off and when it's missing.
banned_password_check := input.settings_values.EnableBannedPasswordCheck if is_object(input.settings_values)

# No Password Rule Settings object means the tenant never turned the list on,
# whatever settings_values says.
settings_absent if input.password_protection_settings == null

settings_present if is_object(input.password_protection_settings)

# CIS needs the check on and the custom list populated. The list is a string
# of tab-separated words.
banned_password_list := input.settings_values.BannedPasswordList if is_object(input.settings_values)

list_known if is_string(banned_password_list)

list_populated if {
  list_known
  trim_space(banned_password_list) != ""
}

evidence_complete if settings_absent

# Off fails whatever the list holds.
evidence_complete if {
  settings_present
  setting_off(banned_password_check)
}

# On needs the list to judge.
evidence_complete if {
  settings_present
  setting_on(banned_password_check)
  list_known
}

# A blank list fails whatever the check setting says, even when the settings
# object is malformed.
evidence_complete if {
  list_known
  not list_populated
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine custom banned password list configuration",
  "details": {"evidence_available": false},
} if {
  not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

# Directory setting values are strings ("True" / "False").
setting_on(value) if value == true

setting_on(value) if {
  is_string(value)
  lower(value) == "true"
}

setting_off(value) if value == false

setting_off(value) if {
  is_string(value)
  lower(value) == "false"
}

check_on if {
  settings_present
  setting_on(banned_password_check)
}

check_off if setting_off(banned_password_check)

compliant_value := true if {
  check_on
  list_populated
} else := false

msg := "Custom banned password list is enabled" if {
  compliant_value
} else := "Custom banned password list is enabled but empty" if {
  check_on
} else := "Custom banned password list is empty" if {
  not settings_absent
  list_known
  not list_populated
  not check_off
} else := "Custom banned password list is not enabled"

# null when the Password Rule Settings aren't null but the check setting is
# missing or unreadable, or the settings object is malformed.
check_on_value := true if check_on else := null if {
  not settings_absent
  not check_off
} else := false

banned_list_present := true if list_populated else := false

result := output if {
  evidence_complete

  output := {
    "status": status_for(compliant_value),
    "reason": null,
    "message": msg,
    "details": {
      "banned_password_list_enabled": check_on_value,
      "banned_password_list_present": banned_list_present,
    },
  }
}

