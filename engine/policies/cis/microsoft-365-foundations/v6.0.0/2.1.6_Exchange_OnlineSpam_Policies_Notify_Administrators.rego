# METADATA
# title: Ensure Exchange Online Spam Policies are set to notify administrators
# description: |
#   In Microsoft 365 organizations with mailboxes in Exchange Online or
#   standalone Exchange Online Protection organizations without Exchange
#   Online mailboxes, email messages are automatically protected against spam (junk email) by EOP.
#
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.6
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_6

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# The collector sends "default_policy": null when the cmdlet returns nothing.
# object.get() errors on null, so only read it when it's an object.
default_policy := p if {
	p := object.get(input, "default_policy", null)
	is_object(p)
} else := {}

bcc_suspicious_outbound_mail := object.get(
	input,
	"bcc_suspicious_outbound_mail",
	object.get(default_policy, "BccSuspiciousOutboundMail", null),
)

notify_outbound_spam := object.get(
	input,
	"notify_outbound_spam",
	object.get(default_policy, "NotifyOutboundSpam", null),
)

bcc_additional_recipients := object.get(default_policy, "BccSuspiciousOutboundAdditionalRecipients", null)

notify_outbound_spam_recipients := object.get(default_policy, "NotifyOutboundSpamRecipients", null)

valid_recipients(list) if {
	is_array(list)
	every value in list { is_string(value) }
}

has_recipients(list) if {
	valid_recipients(list)
	count(list) > 0
	every value in list { trim_space(value) != "" }
}

# Settings that are known to be wrong. Any one fails the control.
failures contains "BccSuspiciousOutboundMail is off" if bcc_suspicious_outbound_mail == false

failures contains "NotifyOutboundSpam is off" if notify_outbound_spam == false

failures contains "No Bcc recipients are set" if {
	bcc_suspicious_outbound_mail == true
	valid_recipients(bcc_additional_recipients)
	not has_recipients(bcc_additional_recipients)
}

failures contains "No notification recipients are set" if {
	notify_outbound_spam == true
	valid_recipients(notify_outbound_spam_recipients)
	not has_recipients(notify_outbound_spam_recipients)
}

# Runs first. All four settings must come back with the right types, with no collector error.
evidence_complete if {
	is_object(input)
	not evidence_error
	is_boolean(bcc_suspicious_outbound_mail)
	is_boolean(notify_outbound_spam)
	valid_recipients(bcc_additional_recipients)
	valid_recipients(notify_outbound_spam_recipients)
}

# A nested collector error invalidates a partial response as well as a top-level error.
evidence_error if {
	some path, value
	walk(input, [path, value])
	count(path) > 0
	path[count(path) - 1] in {"collector_error", "error"}
	value != null
}

spam_details := {
	"bcc_suspicious_outbound_mail": bcc_suspicious_outbound_mail,
	"bcc_additional_recipients": bcc_additional_recipients,
	"notify_outbound_spam": notify_outbound_spam,
	"notify_outbound_spam_recipients": notify_outbound_spam_recipients,
	"failures": sort(failures),
}

# A known failure wins, even if another setting is missing. A collector error
# means the response can't be trusted, so that stays indeterminate.
result := {
	"status": "failed",
	"reason": null,
	"message": "Outbound spam Bcc or notification settings are disabled or missing recipients",
	"affected_resources": ["HostedOutboundSpamFilterPolicy"],
	"details": spam_details,
} if {
	not evidence_error
	count(failures) > 0
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine outbound spam Bcc or notification configuration",
	"affected_resources": [],
	"details": spam_details,
} if {
	not evidence_complete
	not known_failure
}

known_failure if {
	not evidence_error
	count(failures) > 0
}

result := {
	"status": "passed",
	"reason": null,
	"message": "Outbound spam Bcc and notification settings are enabled and recipients are configured",
	"affected_resources": [],
	"details": spam_details,
} if {
	evidence_complete
	count(failures) == 0
}
