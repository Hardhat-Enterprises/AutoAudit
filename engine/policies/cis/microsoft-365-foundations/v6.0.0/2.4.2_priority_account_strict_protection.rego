# METADATA
# title: Ensure Priority accounts have 'Strict protection' presets applied
# description: |
#   Ensure the built-in Strict Preset Security Policy is enabled and scoped to specific recipients (priority accounts/groups) for both Defender for Office 365 (ATP) and Exchange Online Protection (EOP).
#   The engine can confirm both rules exist, are enabled and cover the same recipients. It can't confirm those
#   recipients are the organisation's priority accounts, so a correctly configured tenant returns
#   indeterminate (needs_review) rather than passed.
# custom:
#   control_id: CIS-2.4.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Defender
#   requires_permissions:
#   - Exchange.ManageAsApp

package cis.microsoft_365_foundations.v6_0_0.control_2_4_2

import rego.v1

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

rule_evidence_ok(prefix) if {
	found := object.get(input, concat("", [prefix, "_strict_rule_found"]), null)
	found == false
}

rule_evidence_ok(prefix) if {
	found := object.get(input, concat("", [prefix, "_strict_rule_found"]), null)
	found == true
	is_string(object.get(input, concat("", [prefix, "_strict_rule_state"]), null))
}

evidence_complete if {
	rule_evidence_ok("atp")
	rule_evidence_ok("eop")
}

# --- ATP (Defender for Office 365) strict preset rule ---

atp_found := input.atp_strict_rule_found

atp_enabled if input.atp_strict_rule_state == "Enabled"

atp_has_target if count(object.get(input, "atp_strict_rule_sent_to", [])) > 0

atp_has_target if count(object.get(input, "atp_strict_rule_sent_to_member_of", [])) > 0

atp_has_target if count(object.get(input, "atp_strict_rule_recipient_domain_is", [])) > 0

default atp_ok := false

atp_ok if {
	atp_found == true
	atp_enabled
	atp_has_target
}

# --- EOP (Exchange Online Protection) strict preset rule ---

eop_found := input.eop_strict_rule_found

eop_enabled if input.eop_strict_rule_state == "Enabled"

eop_has_target if count(object.get(input, "eop_strict_rule_sent_to", [])) > 0

eop_has_target if count(object.get(input, "eop_strict_rule_sent_to_member_of", [])) > 0

eop_has_target if count(object.get(input, "eop_strict_rule_recipient_domain_is", [])) > 0

default eop_ok := false

eop_ok if {
	eop_found == true
	eop_enabled
	eop_has_target
}

# --- Cross-check: both rules must protect the SAME priority accounts/groups ---
# Two rules scoped to different accounts (e.g. ATP -> ceo, EOP -> cfo) would each look
# scoped on their own, but neither account would receive the full Strict preset

to_set(arr) := {x | some x in arr}

default same_recipients := false

same_recipients if {
	to_set(object.get(input, "atp_strict_rule_sent_to", [])) == to_set(object.get(input, "eop_strict_rule_sent_to", []))
	to_set(object.get(input, "atp_strict_rule_sent_to_member_of", [])) == to_set(object.get(input, "eop_strict_rule_sent_to_member_of", []))
	to_set(object.get(input, "atp_strict_rule_recipient_domain_is", [])) == to_set(object.get(input, "eop_strict_rule_recipient_domain_is", []))
}

# Reasons this control definitely fails: a rule isn't found, isn't enabled, isn't scoped,
# or the two rules cover different recipients.
failure_reasons := array.concat(
	array.concat(
		rule_reasons("Defender for Office 365 (ATP)", "atp", atp_ok),
		rule_reasons("Exchange Online Protection (EOP)", "eop", eop_ok),
	),
	["the ATP and EOP strict rules are scoped to different recipients" |
		atp_ok
		eop_ok
		not same_recipients
	],
)

rule_reasons(label, prefix, ok) := [sprintf("the %s strict preset rule was not found", [label])] if {
	not ok
	object.get(input, concat("", [prefix, "_strict_rule_found"]), null) == false
}

rule_reasons(label, prefix, ok) := [sprintf("the %s strict preset rule is not enabled (state: %s)", [label, object.get(input, concat("", [prefix, "_strict_rule_state"]), null)])] if {
	not ok
	object.get(input, concat("", [prefix, "_strict_rule_found"]), null) == true
	object.get(input, concat("", [prefix, "_strict_rule_state"]), null) != "Enabled"
}

rule_reasons(label, prefix, ok) := [sprintf("the %s strict preset rule is not scoped to specific recipients", [label])] if {
	not ok
	object.get(input, concat("", [prefix, "_strict_rule_found"]), null) == true
	object.get(input, concat("", [prefix, "_strict_rule_state"]), null) == "Enabled"
}

rule_reasons(_, _, ok) := [] if ok

details := {
	"atp_strict_rule_found": object.get(input, "atp_strict_rule_found", null),
	"atp_strict_rule_state": object.get(input, "atp_strict_rule_state", null),
	"atp_strict_rule_scoped": atp_ok,
	"eop_strict_rule_found": object.get(input, "eop_strict_rule_found", null),
	"eop_strict_rule_state": object.get(input, "eop_strict_rule_state", null),
	"eop_strict_rule_scoped": eop_ok,
	"same_priority_accounts_covered": same_recipients,
}

# 1. indeterminate - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine Strict Preset Security Policy configuration (atp_strict_rule_found or eop_strict_rule_found is not true or false, or a found rule has no state)",
	"details": {},
} if {
	not evidence_complete
}

# 2. fail - a rule is missing, disabled or unscoped, or the two cover different recipients
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf("Strict Preset Security Policy is not applied: %s", [concat("; ", failure_reasons)]),
	"details": details,
} if {
	evidence_complete
	count(failure_reasons) > 0
}

# 3. needs_review - both rules are enabled, scoped and cover the same recipients. The engine can't tell
# whether those recipients are the organisation's priority accounts, so a person has to verify
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": "Strict Preset Security Policy is enabled for both Defender (ATP) and Exchange Online Protection (EOP) and scoped to the same recipients; confirm they are the organisation's priority accounts/groups",
	"details": details,
} if {
	evidence_complete
	count(failure_reasons) == 0
}
