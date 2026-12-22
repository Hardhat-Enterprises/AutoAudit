# METADATA
# title: Ensure system-preferred multifactor authentication is enabled
# description: Enable system-preferred MFA.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/authentication/howto-mfa-system-preferred
#   description: System-preferred MFA (conceptual)
# custom:
#   control_id: CIS-5.2.3.6
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_3_6

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

preferences := input.authentication_methods_policy.systemCredentialPreferences

pref_state := preferences.state if is_string(preferences.state)

# Groups excluded from system-preferred MFA
exclude_targets := preferences.excludeTargets if is_array(preferences.excludeTargets)

# The pref_state must be present, and when enabled the exclusion list must be present too, otherwise we can't tell whether anyone is excluded
evidence_complete if {
	pref_state
	pref_state != "enabled"
}

evidence_complete if {
	pref_state == "enabled"
	exclude_targets
}

default exclude_targets_count := 0

exclude_targets_count := count(exclude_targets)

details := {
	"system_credential_preferences_state": object.get(object.get(object.get(input, "authentication_methods_policy", {}), "systemCredentialPreferences", {}), "state", null),
	"exclude_targets_count": exclude_targets_count,
}

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine system-preferred MFA configuration (systemCredentialPreferences.state is missing, or is enabled and excludeTargets is missing)",
	"details": {},
} if {
	not evidence_complete
}

# 2. Pass - enabled for everyone
result := {
	"status": "passed",
	"reason": null,
	"message": "System-preferred MFA is enabled with no exclusions",
	"details": details,
} if {
	evidence_complete
	pref_state == "enabled"
	exclude_targets_count == 0
}

# 3. Fail - explicitly disabled
result := {
	"status": "failed",
	"reason": null,
	"message": "System-preferred MFA is disabled",
	"details": details,
} if {
	evidence_complete
	pref_state == "disabled"
}

# 4. needs_review - enabled, but some groups are excluded. CIS accepts exclusions only if documented, which the engine can't verify.
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf("System-preferred MFA is enabled but %d group(s) are excluded; confirm the exclusions are documented and approved", [exclude_targets_count]),
	"details": details,
} if {
	evidence_complete
	pref_state == "enabled"
	exclude_targets_count > 0
}

# 5. needs_review -"default" means Microsoft-managed, so the effective state isn't visible
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": "System-preferred MFA is set to Microsoft-managed (default); confirm it is enforced for all users",
	"details": details,
} if {
	evidence_complete
	pref_state == "default"
}
