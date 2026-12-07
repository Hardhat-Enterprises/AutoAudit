# METADATA
# title: Ensure Safe Attachments policy is enabled
# description: |
#   The Safe Attachments policy helps protect users from malware in email attachments
#   by scanning attachments for viruses, malware, and other malicious content.
#
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.4
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_4

default result := {"compliant": false, "message": "Evaluation failed", "details": {}}

safe_attachment_policies := object.get(input, "safe_attachment_policies", [])

# missing, null or empty evidence should never pass
has_evidence if {
    is_array(safe_attachment_policies)
    count(safe_attachment_policies) > 0
    every p in safe_attachment_policies {
        is_object(p)
    }
}

policy_name(p) := name if {
    name := object.get(p, "Name", null)
    name != null
} else := identity if {
    identity := object.get(p, "Identity", null)
    identity != null
} else := "Unknown policy"

built_in_policies := [p |
    p := safe_attachment_policies[_]
    policy_name(p) == "Built-In Protection Policy"
]

other_policies := [p |
    p := safe_attachment_policies[_]
    policy_name(p) != "Built-In Protection Policy"
]

has_policy := count(built_in_policies) > 0

default policy := {}

policy := built_in_policies[0] if { has_policy }

policy_identity := object.get(policy, "Identity", object.get(policy, "Name", null))
policy_enable := object.get(policy, "Enable", null)
policy_action := object.get(policy, "Action", null)
policy_quarantine_tag := object.get(policy, "QuarantineTag", null)

# a setting is wrong if it's the right type but the wrong value
wrong_settings contains "Enable" if {
    is_boolean(policy_enable)
    policy_enable != true
}

wrong_settings contains "Action" if {
    is_string(policy_action)
    policy_action != "Block"
}

wrong_settings contains "QuarantineTag" if {
    is_string(policy_quarantine_tag)
    policy_quarantine_tag != "AdminOnlyAccessPolicy"
}

# missing, null or the wrong type (e.g. an enum that came through as a number)
missing_settings contains "Enable" if {
    has_policy
    not is_boolean(policy_enable)
}

missing_settings contains "Action" if {
    has_policy
    not is_string(policy_action)
}

missing_settings contains "QuarantineTag" if {
    has_policy
    not is_string(policy_quarantine_tag)
}

# custom and preset policies apply before the built-in one, so check them too
policy_is_weaker(p) if {
    enable := object.get(p, "Enable", null)
    is_boolean(enable)
    enable != true
}

policy_is_weaker(p) if {
    action := object.get(p, "Action", null)
    is_string(action)
    action != "Block"
}

policy_is_weaker(p) if {
    tag := object.get(p, "QuarantineTag", null)
    is_string(tag)
    tag != "AdminOnlyAccessPolicy"
}

policy_has_missing_setting(p) if not is_boolean(object.get(p, "Enable", null))

policy_has_missing_setting(p) if not is_string(object.get(p, "Action", null))

policy_has_missing_setting(p) if not is_string(object.get(p, "QuarantineTag", null))

weaker_policies := [policy_name(p) | p := other_policies[_]; policy_is_weaker(p)]

unreadable_policies := [policy_name(p) |
    p := other_policies[_]
    not policy_is_weaker(p)
    policy_has_missing_setting(p)
]

default compliant := false

compliant if {
    has_evidence
    has_policy
    count(wrong_settings) == 0
    count(missing_settings) == 0
    count(weaker_policies) == 0
    count(unreadable_policies) == 0
}

# a wrong setting on the built-in policy is a fail, even if another setting is missing
built_in_fails if {
    has_policy
    count(wrong_settings) > 0
}

# the built-in policy is fine but a custom/preset policy is weaker. We don't collect
# rule priority or state yet, so we can't tell who it applies to.
needs_review if {
    has_evidence
    has_policy
    count(wrong_settings) == 0
    count(missing_settings) == 0
    count(weaker_policies) > 0
}

unable_to_determine if {
    not compliant
    not built_in_fails
    not needs_review
}

evaluation_status := "passed" if {
    compliant
} else := "failed" if {
    built_in_fails
} else := "indeterminate"

default reason := null

reason := "needs_review" if needs_review

reason := "evidence_unavailable" if unable_to_determine

message := "Safe Attachments is enabled, set to Block and uses AdminOnlyAccessPolicy on every policy." if {
    compliant
} else := sprintf("Safe Attachments Built-In Protection Policy has the wrong value for: %s.", [concat(", ", wrong_settings)]) if {
    built_in_fails
} else := "Unable to determine Safe Attachments configuration: Safe Attachments policy data is missing or invalid." if {
    not has_evidence
} else := "Unable to determine Safe Attachments configuration: Built-In Protection Policy was not found." if {
    not has_policy
} else := sprintf("Unable to determine Safe Attachments configuration: Built-In Protection Policy is missing %s.", [concat(", ", missing_settings)]) if {
    count(missing_settings) > 0
} else := sprintf("Built-In Protection Policy is correct, but these policies are weaker and need review: %s.", [concat(", ", weaker_policies)]) if {
    needs_review
} else := sprintf("Unable to determine Safe Attachments configuration: missing settings on %s.", [concat(", ", unreadable_policies)])

affected_resources := [] if {
    compliant
}

affected_resources := [sprintf("Non-compliant Safe Attachments policy: %v", [policy_identity])] if {
    built_in_fails
}

affected_resources := weaker_policies if {
    needs_review
}

affected_resources := [] if {
    unable_to_determine
}

result := {
    "compliant": compliant,
    "message": message,
    "affected_resources": affected_resources,
    "details": {
        "identity": policy_identity,
        "enable": policy_enable,
        "action": policy_action,
        "quarantine_tag": policy_quarantine_tag,
        "wrong_settings": wrong_settings,
        "missing_settings": missing_settings,
        "weaker_policies": weaker_policies,
        "unreadable_policies": unreadable_policies,
        "evaluation_status": evaluation_status,
        "reason": reason
    }
}
