# METADATA
# title: Ensure 'User owned apps and services' is restricted
# description: |
#   Allowing users to own apps and services increases the risk of unauthorized
#   application integrations and data exposure. Restrict this capability so that
#   only approved administrators can enable and manage user apps and services.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.3.4
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - OrgSettings-AppsAndServices.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_1_3_4

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

office := object.get(input, "is_office_store_enabled", null)

trial := object.get(input, "is_app_and_services_trial_enabled", null)

legacy := object.get(input, "user_owned_apps_enabled", null)

# The newer settings: both must be false for the control to pass.
modern_complete if {
  is_boolean(office)
  is_boolean(trial)
}

modern_missing if {
  not is_boolean(office)
  not is_boolean(trial)
}

# Settings that are enabled. Any one fails the control (CIS: restricted means disabled).
enabled_settings contains "Office Store" if office == true

enabled_settings contains "App and services trials" if trial == true

enabled_settings contains "User owned apps and services" if {
  modern_missing
  legacy == true
}

# Runs first. Evidence is complete when both newer settings came back, or
# neither did but the older combined setting did.
evidence_complete if modern_complete

evidence_complete if {
  modern_missing
  is_boolean(legacy)
}

apps_details := {
  "is_office_store_enabled": office,
  "is_app_and_services_trial_enabled": trial,
  "user_owned_apps_enabled": legacy,
  "collector_error": object.get(input, "collector_error", null),
}

# A known failure wins, even if another setting is missing.
result := {
  "status": "failed",
  "reason": null,
  "message": "User owned apps and services are not restricted (enabled)",
  "affected_resources": sort(enabled_settings),
  "details": apps_details,
} if {
  count(enabled_settings) > 0
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine whether user owned apps and services are restricted",
  "affected_resources": [],
  "details": apps_details,
} if {
  count(enabled_settings) == 0
  not evidence_complete
}

result := {
  "status": "passed",
  "reason": null,
  "message": "User owned apps and services are restricted (disabled)",
  "affected_resources": [],
  "details": apps_details,
} if {
  count(enabled_settings) == 0
  evidence_complete
}
