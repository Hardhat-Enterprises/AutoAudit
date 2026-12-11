# METADATA
# title: Ensure MailTips are enabled for end users
# description: |
#   MailTips provide informational messages to users as they compose emails,
#   helping prevent accidental data disclosure and improving email hygiene.
#   Key settings include tips for external recipients and large audiences.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.5.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: low
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_5_2

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# CIS benchmark recommends the default large audience threshold of 25 or lower
MAX_THRESHOLD := 25

config := input.organization_config

all_tips := config.MailTipsAllTipsEnabled if is_boolean(config.MailTipsAllTipsEnabled)

external_tips := config.MailTipsExternalRecipientsTipsEnabled if is_boolean(config.MailTipsExternalRecipientsTipsEnabled)

group_metrics := config.MailTipsGroupMetricsEnabled if is_boolean(config.MailTipsGroupMetricsEnabled)

threshold := config.MailTipsLargeAudienceThreshold if is_number(config.MailTipsLargeAudienceThreshold)

# All four settings must be present
evidence_complete if {
	is_boolean(all_tips)
	is_boolean(external_tips)
	is_boolean(group_metrics)
	is_number(threshold)
}

# Lists every tip type that is switched off, if any
disabled_settings := [name |
	some name, value in {
		"MailTipsAllTipsEnabled": all_tips,
		"MailTipsExternalRecipientsTipsEnabled": external_tips,
		"MailTipsGroupMetricsEnabled": group_metrics,
	}
	value == false
]

details := {
	"mail_tips_all_tips_enabled": object.get(object.get(input, "organization_config", {}), "MailTipsAllTipsEnabled", null),
	"mail_tips_external_recipients_enabled": object.get(object.get(input, "organization_config", {}), "MailTipsExternalRecipientsTipsEnabled", null),
	"mail_tips_group_metrics_enabled": object.get(object.get(input, "organization_config", {}), "MailTipsGroupMetricsEnabled", null),
	"mail_tips_large_audience_threshold": object.get(object.get(input, "organization_config", {}), "MailTipsLargeAudienceThreshold", null),
}

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine MailTips configuration - one or more MailTips settings are missing from organization_config",
	"details": {},
} if {
	not evidence_complete
}

# 2. pass - all three tips on and the large audience threshold is within the recommended limit of 25
result := {
	"status": "passed",
	"reason": null,
	"message": "MailTips are properly configured for end users",
	"details": details,
} if {
	evidence_complete
	count(disabled_settings) == 0
	threshold <= MAX_THRESHOLD
}

# 3. fail - at least one tip type is switched off
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf("MailTips are not fully enabled: %s disabled", [concat(", ", disabled_settings)]),
	"details": details,
} if {
	evidence_complete
	count(disabled_settings) > 0
}

# 4. needs_review - everything is on, but the large audience threshold is above the recommended value
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf("All MailTips are enabled but MailTipsLargeAudienceThreshold is %v, above the recommended %d; confirm the value is intentional", [threshold, MAX_THRESHOLD]),
	"details": details,
} if {
	evidence_complete
	count(disabled_settings) == 0
	threshold > MAX_THRESHOLD
}
