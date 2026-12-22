# METADATA
# title: Ensure Microsoft Authenticator is configured to protect against MFA fatigue
# description: Configure Authenticator to prevent MFA fatigue attacks.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/authentication/howto-mfa-number-match
#   description: Number matching (conceptual)
# custom:
#   control_id: CIS-5.2.3.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_3_1

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

# Graph returns "enabled", "disabled" or "default"; undefined if missing or not a string
number_matching_state := input.number_matching_state.state if is_string(input.number_matching_state.state)

evidence_complete if number_matching_state

# All zeros is how Graph says "nobody is excluded"
NOBODY := "00000000-0000-0000-0000-000000000000"

# Groups excluded at the policy level (an empty list when none).
exclude_targets := object.get(input, "exclude_targets", [])

# A real id in numberMatchingRequiredState.excludeTarget. A missing target or the all-zeros id means nobody.
default number_matching_has_exclusion := false

number_matching_has_exclusion if {
	id := object.get(object.get(input.number_matching_state, "excludeTarget", {}), "id", NOBODY)
	id != NOBODY
}

default has_exclusions := false

has_exclusions if count(exclude_targets) > 0

has_exclusions if number_matching_has_exclusion

details := {
	"number_matching_state": object.get(object.get(input, "number_matching_state", {}), "state", null),
	"authenticator_state": object.get(input, "state", null),
	"exclude_targets_count": count(exclude_targets),
	"number_matching_has_exclusion": number_matching_has_exclusion,
	"display_app_information_state": object.get(object.get(input, "display_app_information_state", {}), "state", null),
	"display_location_information_state": object.get(object.get(input, "display_location_information_state", {}), "state", null),
}

# 1. Indeterminate - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine Microsoft Authenticator number matching (number_matching_state.state is missing)",
	"details": {},
} if {
	not evidence_complete
}

# 2. Pass - number matching is enabled for everyone with no exclusions
result := {
	"status": "passed",
	"reason": null,
	"message": "MFA fatigue protection is enabled (number matching required) with no exclusions",
	"details": details,
} if {
  evidence_complete
	number_matching_state == "enabled"
	not has_exclusions
}

# 3. Fail - number matching is explicitly disabled
result := {
	"status": "failed",
	"reason": null,
	"message": "MFA fatigue protection is not enabled (number matching is disabled)",
	"details": details,
} if {
  evidence_complete
	number_matching_state == "disabled"
}

# 4. needs_review - number matching enabled, but someone is excluded. CIS accepts exclusions only if documented, which can't be automatically verified.
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": "Number matching is enabled but some users or groups are excluded; confirm the exclusions are documented and approved",
	"details": details,
} if {
  evidence_complete
	number_matching_state == "enabled"
	has_exclusions
}

# 5. needs_review -"default" means Microsoft-managed, so the effective state isn't visible
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": "Number matching is set to Microsoft-managed (default); confirm it is enforced for all users",
	"details": details,
} if {
  evidence_complete
	number_matching_state == "default"
}
