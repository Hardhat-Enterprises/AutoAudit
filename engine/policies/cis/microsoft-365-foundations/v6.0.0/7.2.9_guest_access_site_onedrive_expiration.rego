# METADATA
# title: Ensure guest access to a site or OneDrive will expire automatically
# description: Ensure that guest access to a SharePoint Online site or OneDrive is set to automatically expire after 30 days, per the tenant-wide external sharing settings.
# custom:
#   control_id: CIS-7.2.9
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: SharePoint
#   requires_permissions:
#   - SharePoint.Admin

package cis.microsoft_365_foundations.v6_0_0.control_7_2_9

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

evidence := input if is_object(input) else := {}

expiration_required := object.get(evidence, "external_user_expiration_required", null)

expire_in_days := object.get(evidence, "external_user_expire_in_days", null)

# SharePoint accepts 30 to 730 days, so a value outside that range can't be
# the real setting.
evidence_complete if {
	expiration_required == true
	is_number(expire_in_days)
	expire_in_days >= 30
	expire_in_days <= 730
}

# Expiration being off already fails, whatever the day count says.
evidence_complete if expiration_required == false

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine guest access expiration configuration",
	"details": {
		"evidence_available": false,
		"external_user_expiration_required": expiration_required,
		"external_user_expire_in_days": expire_in_days,
	},
} if {
	not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

# CIS recommends ExternalUserExpirationRequired = True and
# ExternalUserExpireInDays <= 30 (the tenant default is False / 60).
# 30 or fewer days is compliant; more than 30 days, or expiration
# disabled entirely, is not.
default compliant := false

compliant if {
	expiration_required == true
	is_number(expire_in_days)
	expire_in_days <= 30
}

result := output if {
	evidence_complete

	output := {
		"status": status_for(compliant),
		"reason": null,
		"message": generate_message(compliant),
		"details": {
			"external_user_expiration_required": expiration_required,
			"external_user_expire_in_days": expire_in_days,
		},
	}
}

generate_message(true) := "Guest access to SharePoint sites and OneDrive is set to expire automatically within 30 days"

generate_message(false) := "Guest access to SharePoint sites and OneDrive is not set to expire within 30 days (expiration is disabled or set to more than 30 days)"