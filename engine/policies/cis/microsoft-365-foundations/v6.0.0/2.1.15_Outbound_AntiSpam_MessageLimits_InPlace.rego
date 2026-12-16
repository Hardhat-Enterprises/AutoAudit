# METADATA
# title: Ensure outbound anti-spam message limits are in place
# description: |
#   The default outbound anti-spam policy in Microsoft Defender automatically applies
#   to all users and is designed to detect and limit suspicious email-sending behavior.
#   The recommended state is:
#    • External: Restrict sending to external recipients (per hour) - 500
#    • Internal: Restrict sending to internal recipients (per hour) - 1000
#    • Daily: Maximum recipient limit per day - 1000
#    • Action: Over limit action - Restrict the user from sending mail
#
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.15
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_15

default result := {"compliant": false, "message": "Evaluation failed", "details": {}}

policy := object.get(input, "default_policy", null)

has_policy if is_object(policy)

# CIS allows the recommended value or anything more restrictive.
# 0 means Microsoft's own default, which is higher, so it isn't allowed.
max_limits := {
  "RecipientLimitExternalPerHour": 500,
  "RecipientLimitInternalPerHour": 1000,
  "RecipientLimitPerDay": 1000
}

required_policy_fields := {
  "RecipientLimitExternalPerHour": "1 to 500",
  "RecipientLimitInternalPerHour": "1 to 1000",
  "RecipientLimitPerDay": "1 to 1000",
  "ActionWhenThresholdReached": "BlockUser",
  "NotifyOutboundSpamRecipients": "at least one monitored mailbox"
}

setting(name) := object.get(policy, name, null) if {
  has_policy
} else := null

limit_ok(value, max) if {
  value >= 1
  value <= max
}

bad_settings contains name if {
  some name, max in max_limits
  value := setting(name)
  is_number(value)
  not limit_ok(value, max)
}

missing_settings contains name if {
  some name, _ in max_limits
  not is_number(setting(name))
}

action := setting("ActionWhenThresholdReached")

bad_settings contains "ActionWhenThresholdReached" if {
  is_string(action)
  action != "BlockUser"
}

# also catches the action coming through as a number instead of text
missing_settings contains "ActionWhenThresholdReached" if {
  not is_string(action)
}

recipients := setting("NotifyOutboundSpamRecipients")

recipients_readable if {
  is_array(recipients)
  every r in recipients {
    is_string(r)
  }
}

# ignore blank entries
valid_recipients := [r | some r in recipients; is_string(r); trim_space(r) != ""]

validate_notify_outbound_spam_recipients if {
  count(valid_recipients) > 0
}

bad_settings contains "NotifyOutboundSpamRecipients" if {
  recipients_readable
  not validate_notify_outbound_spam_recipients
}

missing_settings contains "NotifyOutboundSpamRecipients" if {
  not recipients_readable
}

default compliant := false

compliant if {
  has_policy
  count(bad_settings) == 0
  count(missing_settings) == 0
}

# a known bad setting is a fail even if another value is missing
fails if {
  has_policy
  count(bad_settings) > 0
}

unable_to_determine if {
  not compliant
  not fails
}

evaluation_status := "passed" if {
  compliant
} else := "failed" if {
  fails
} else := "indeterminate"

reason := "evidence_unavailable" if {
  unable_to_determine
} else := null

problems contains sprintf("%s is %v (should be 1 to %v)", [name, setting(name), max]) if {
  some name, max in max_limits
  name in bad_settings
}

problems contains sprintf("ActionWhenThresholdReached is %v (should be BlockUser)", [action]) if {
  "ActionWhenThresholdReached" in bad_settings
}

problems contains "NotifyOutboundSpamRecipients has no recipients (should have a monitored mailbox)" if {
  "NotifyOutboundSpamRecipients" in bad_settings
}

message := sprintf("Outbound spam filter policy meets the required limits and notifies %d recipient(s).", [count(valid_recipients)]) if {
  compliant
} else := sprintf("Outbound spam filter policy is misconfigured: %s.", [concat(", ", problems)]) if {
  fails
} else := "Unable to determine outbound spam filter policy configuration: default policy was not returned." if {
  not has_policy
} else := sprintf("Unable to determine outbound spam filter policy configuration: missing or invalid %s.", [concat(", ", missing_settings)])

affected_resources := [] if {
  compliant
}

affected_resources := ["Outbound Spam Filter Policy"] if {
  fails
}

affected_resources := ["Outbound Spam Filter Policy configuration status unknown"] if {
  unable_to_determine
}

result := {
  "compliant": compliant,
  "message": message,
  "affected_resources": affected_resources,
  "details": {
    "RecipientLimitExternalPerHour": setting("RecipientLimitExternalPerHour"),
    "RecipientLimitInternalPerHour": setting("RecipientLimitInternalPerHour"),
    "RecipientLimitPerDay": setting("RecipientLimitPerDay"),
    "ActionWhenThresholdReached": action,
    "NotifyOutboundSpamRecipients": recipients,
    "required_policy_settings": required_policy_fields,
    "bad_settings": bad_settings,
    "missing_settings": missing_settings,
    "evaluation_status": evaluation_status,
    "reason": reason,
    "note": "AutoAudit can't confirm the notification mailbox is monitored, so check it manually."
  }
}
