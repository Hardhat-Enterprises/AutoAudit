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

consent_details := {
	"permission_grant_policies_assigned": assigned,
	"permission_grant_policies_assigned_count": assigned_count,
}

assigned_count := count(assigned) if is_array(assigned)

default assigned_count := null

# Runs first. The assigned policy list must come back as a list.
# CIS intent: user consent should be disabled (empty list).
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
	"message": "User consent to apps is disabled (permissionGrantPoliciesAssigned is empty)",
	"details": consent_details,
} if {
	evidence_complete
	count(assigned) == 0
}

result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"User consent to apps is enabled/restricted (permissionGrantPoliciesAssigned has %d entries)",
		[count(assigned)],
	),
	"details": consent_details,
} if {
	evidence_complete
	count(assigned) > 0
}
