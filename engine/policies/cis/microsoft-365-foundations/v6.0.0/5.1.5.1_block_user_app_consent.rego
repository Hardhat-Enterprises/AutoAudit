# METADATA
# title: Ensure user consent to apps accessing company data on their behalf is not allowed
# description: Block user consent to applications for company data.
# related_resources:
# - ref: https://learn.microsoft.com/en-us/entra/identity/enterprise-apps/configure-user-consent
#   description: Configure user consent settings in Entra ID
# custom:
#   control_id: CIS-5.1.5.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_1_5_1

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

perms := object.get(input, "default_user_role_permissions", null)

assigned := object.get(perms, "permissionGrantPoliciesAssigned", null) if is_object(perms)

default assigned := null

# CIS 5.1.5.1 only fails when users can consent to apps themselves, which is
# what these two built-in policies allow. Other entries, such as Teams
# resource-specific consent (ManagePermissionGrantsForOwnedResource.*), are fine.
user_consent_policies := {
	"ManagePermissionGrantsForSelf.microsoft-user-default-low",
	"ManagePermissionGrantsForSelf.microsoft-user-default-legacy",
}

user_consent_assigned := [policy |
	some policy in assigned
	policy in user_consent_policies
] if {
	is_array(assigned)
}

default user_consent_assigned := []

consent_details := {
	"permission_grant_policies_assigned": assigned,
	"permission_grant_policies_assigned_count": assigned_count,
	"user_consent_policies_assigned": user_consent_assigned,
}

assigned_count := count(assigned) if is_array(assigned)

default assigned_count := null

# Runs first. The assigned policy list must come back as a list.
evidence_complete if is_array(assigned)

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine user consent settings (permissionGrantPoliciesAssigned missing)",
	"details": consent_details,
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Users cannot consent to apps (no user-default-low or user-default-legacy consent policy assigned)",
	"details": consent_details,
} if {
	evidence_complete
	count(user_consent_assigned) == 0
}

result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"Users can consent to apps (%s assigned)",
		[concat(", ", user_consent_assigned)],
	),
	"details": consent_details,
} if {
	evidence_complete
	count(user_consent_assigned) > 0
}
