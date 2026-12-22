# METADATA
# title: Ensure all forms of mail forwarding are blocked and/or disabled
# description: |
#   Transport rules that automatically forward or redirect mail to external
#   recipients pose a significant data exfiltration risk. Additionally,
#   outbound spam filter policies must have AutoForwardingMode set to Off.
#   Rules that whitelist domains by setting SCL to -1 also pose security risks.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.2.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_2_1

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {}
}

outbound_policies := input.outbound_spam_filter_policies if is_array(input.outbound_spam_filter_policies)

forwarding_rules := input.forwarding_rules if is_array(input.forwarding_rules)

whitelist_rules := input.whitelist_rules if is_array(input.whitelist_rules)

# "Default" is the name of the built-in outbound spam filter
default_policies := [p | some p in outbound_policies; object.get(p, "name", null) == "Default"]

# Every policy needs an AutoForwardingMode, and the Default policy must also be present for comparison
evidence_complete if {
	count(outbound_policies) > 0
	every p in outbound_policies {
		is_string(object.get(p, "auto_forwarding_mode", null))
	}
	count(default_policies) > 0
	is_array(forwarding_rules)
	is_array(whitelist_rules)
}

# Policies where AutoForwardingMode is not Off, split by whether they are the Default policy
default_not_off if {
	some p in default_policies
	p.auto_forwarding_mode != "Off"
}

default default_not_off := false

other_policies_not_off := [p.name |
	some p in outbound_policies
	object.get(p, "name", null) != "Default"
	p.auto_forwarding_mode != "Off"
]

enabled_forwarding_rules := [r.name | some r in forwarding_rules; r.state == "Enabled"]

enabled_whitelist_rules := [r.name | some r in whitelist_rules; r.state == "Enabled"]

details := {
	"default_policy_auto_forwarding_mode": [p.auto_forwarding_mode | some p in default_policies],
	"other_policies_not_off": other_policies_not_off,
	"enabled_forwarding_rules": enabled_forwarding_rules,
	"enabled_whitelist_rules": enabled_whitelist_rules,
}
fail_reasons := array.concat(
	["The Default outbound spam filter policy does not have AutoForwardingMode set to Off" | default_not_off],
	[sprintf("%d enabled transport rule(s) whitelist domains with SCL=-1", [count(enabled_whitelist_rules)]) | count(enabled_whitelist_rules) > 0],
)

review_reasons := array.concat(
	[sprintf("AutoForwardingMode is not Off in %d other outbound policy(ies): %s", [count(other_policies_not_off), concat(", ", other_policies_not_off)]) | count(other_policies_not_off) > 0],
	[sprintf("%d enabled transport rule(s) forward or redirect mail; confirm they only go to approved recipients", [count(enabled_forwarding_rules)]) | count(enabled_forwarding_rules) > 0],
)

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine mail forwarding configuration (outbound policies are missing, empty or have no auto_forwarding_mode or Default policy; Or forwarding_rules or whitelist_rules is not a list)",
	"details": {},
} if {
	not evidence_complete
}

# 2. Pass - forwarding is off everywhere and no enabled forwarding or whitelist rules exist
result := {
	"status": "passed",
	"reason": null,
	"message": "All forms of mail forwarding are blocked and no enabled domain whitelist rules exist",
	"details": details,
} if {
	evidence_complete
	count(fail_reasons) == 0
	count(review_reasons) == 0
}

# 3. Fail - one of the two failure reasons was met
result := {
	"status": "failed",
	"reason": null,
	"message": concat("; ", fail_reasons),
	"details": details,
} if {
	evidence_complete
	count(fail_reasons) > 0
}

# 4. needs_review - one of the two review reasons was met and no failure reasons
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": concat("; ", review_reasons),
	"details": details,
} if {
	evidence_complete
	count(fail_reasons) == 0
	count(review_reasons) > 0
}
