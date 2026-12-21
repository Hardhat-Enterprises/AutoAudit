# METADATA
# title: Ensure password protection is enabled for on-prem Active Directory
# description: Enable password protection for on-premises AD.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/authentication/concept-password-ban-bad
#   description: Password protection and banned passwords (conceptual)
# custom:
#   control_id: CIS-5.2.3.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Directory.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_3_3

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

# Read the raw setting. The collector's on_prem_protection_enabled is false
# both when the setting is off and when it's missing.
on_prem_check := input.settings_values.EnableBannedPasswordCheckOnPremises if is_object(input.settings_values)

# No Password Rule Settings object means the tenant never configured it,
# whatever settings_values says.
settings_absent if input.password_protection_settings == null

settings_present if is_object(input.password_protection_settings)

# CIS needs the check on and in Enforce mode. Entra's other mode is Audit.
on_prem_mode := input.settings_values.BannedPasswordCheckOnPremisesMode if is_object(input.settings_values)

mode_detail := object.get(input.settings_values, "BannedPasswordCheckOnPremisesMode", null) if {
  is_object(input.settings_values)
} else := null

mode_enforce if {
  is_string(on_prem_mode)
  lower(on_prem_mode) == "enforce"
}

mode_audit if {
  is_string(on_prem_mode)
  lower(on_prem_mode) == "audit"
}

evidence_complete if settings_absent

# Off fails whatever the mode.
evidence_complete if {
  settings_present
  setting_off(on_prem_check)
}

# On needs a recognised mode.
evidence_complete if {
  settings_present
  setting_on(on_prem_check)
  mode_enforce
}

# Audit mode fails whatever the check setting says.
evidence_complete if {
  settings_present
  mode_audit
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine on-prem password protection configuration",
  "details": {
    "evidence_available": false,
    "on_prem_protection_enabled": on_prem_enabled_detail,
  },
} if {
  not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

default compliant := false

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

default settings_present_and_on := false

settings_present_and_on if {
  settings_present
  setting_on(on_prem_check)
}

check_off if setting_off(on_prem_check)

compliant if {
  settings_present_and_on
  mode_enforce
}

msg := "On-prem password protection is enabled in Enforce mode" if {
  compliant
} else := "On-prem password protection is enabled but only in Audit mode" if {
  settings_present_and_on
  mode_audit
} else := "On-prem password protection is set to Audit mode, not Enforce" if {
  settings_present
  mode_audit
  not check_off
} else := "On-prem password protection is not enabled"

# null when the Password Rule Settings aren't null but the check setting is
# missing or unreadable, or the settings object is malformed.
on_prem_enabled_detail := true if settings_present_and_on else := null if {
  not settings_absent
  not check_off
} else := false

result := output if {
  evidence_complete

  output := {
    "status": status_for(compliant),
    "reason": null,
    "message": msg,
    "details": {
      "on_prem_protection_enabled": on_prem_enabled_detail,
      "on_prem_protection_mode": mode_detail,
      "enforce_custom_banned_passwords": object.get(input, "enforce_custom_banned_passwords", null),
    },
  }
}

