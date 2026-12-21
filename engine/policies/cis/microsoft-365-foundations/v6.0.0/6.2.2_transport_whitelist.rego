# METADATA
# title: Ensure mail transport rules do not whitelist specific domains
# description: |
#   Transport rules that whitelist specific domains by setting SCL to -1 or
#   bypassing spam filtering based on sender domain create security risks.
#   These rules can be exploited by attackers using spoofed domains.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.2.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_2_2

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

status_for(true) := "passed"
status_for(false) := "failed"

evidence_complete if {
    is_array(input.whitelist_rules)
    every rule in input.whitelist_rules {
        is_string(rule.state)
        rule.state != ""
    }
}

evidence_complete if {
    is_array(input.whitelist_rules)
    count(enabled_whitelist_rules) > 0
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Transport whitelist rules or rule states are missing or invalid",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

result := output if {
    evidence_complete
    whitelist_rules := input.whitelist_rules

    # Compliant when no enabled whitelist rules exist
    compliant := count(enabled_whitelist_rules) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(enabled_whitelist_rules),
        "affected_resources": [r.name | some r in enabled_whitelist_rules],
        "details": {
            "total_transport_rules": object.get(input, "total_rules", null),
            "whitelist_rules_count": count(whitelist_rules),
            "enabled_whitelist_rules": count(enabled_whitelist_rules),
            "whitelist_rules": [{"name": r.name, "domains": r.sender_domain} | some r in enabled_whitelist_rules],
        },
    }
}

generate_message(enabled_whitelist_rules) := msg if {
    count(enabled_whitelist_rules) == 0
    msg := "No enabled transport rules whitelist specific domains"
}

generate_message(enabled_whitelist_rules) := msg if {
    count(enabled_whitelist_rules) > 0
    msg := sprintf("%d enabled transport rule(s) whitelist specific domains (SCL = -1)", [count(enabled_whitelist_rules)])
}

enabled_whitelist_rules := [rule |
    some rule in input.whitelist_rules
    rule.state == "Enabled"
    rule.set_scl == -1
]
