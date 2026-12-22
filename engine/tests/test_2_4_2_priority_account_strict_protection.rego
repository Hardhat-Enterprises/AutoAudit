package cis.microsoft_365_foundations.v6_0_0.test_control_2_4_2

import rego.v1

control := data.cis.microsoft_365_foundations.v6_0_0.control_2_4_2

# --- Both rules found, enabled and scoped to the same recipients ---
base_input := {
	"atp_strict_rule_found": true,
	"atp_strict_rule_state": "Enabled",
	"atp_strict_rule_sent_to": ["ceo@contoso.com", "cfo@contoso.com"],
	"atp_strict_rule_sent_to_member_of": [],
	"atp_strict_rule_recipient_domain_is": [],
	"eop_strict_rule_found": true,
	"eop_strict_rule_state": "Enabled",
	"eop_strict_rule_sent_to": ["cfo@contoso.com", "ceo@contoso.com"],
	"eop_strict_rule_sent_to_member_of": [],
	"eop_strict_rule_recipient_domain_is": [],
}

# --- needs_review: both rules enabled, scoped, and covering same recipients ---
# No pass result, the engine cannot tell if the recipients are priority accounts.

test_needs_review_matching_sent_to if {
	result := control.result with input as base_input
	result.status == "indeterminate"
	result.reason == "needs_review"
	contains(result.message, "confirm they are the organisation's priority accounts")
	result.details.same_priority_accounts_covered == true
}

test_needs_review_matching_sent_to_member_of if {
	result := control.result with input as object.union(base_input, {
		"atp_strict_rule_sent_to": [],
		"atp_strict_rule_sent_to_member_of": ["Executives"],
		"eop_strict_rule_sent_to": [],
		"eop_strict_rule_sent_to_member_of": ["Executives"],
	})
	result.status == "indeterminate"
	result.reason == "needs_review"
}

test_never_passes_when_correctly_configured if {
	result := control.result with input as base_input
	result.status != "passed"
}

# --- failed: a rule is missing, disabled, or unscoped, or they cover different recipients ---

test_failed_mismatched_recipients if {
	result := control.result with input as object.union(base_input, {
		"atp_strict_rule_sent_to": ["ceo@contoso.com"],
		"eop_strict_rule_sent_to": ["cfo@contoso.com"],
	})
	result.status == "failed"
	result.reason == null
	contains(result.message, "different recipients")
	result.details.atp_strict_rule_scoped == true
	result.details.eop_strict_rule_scoped == true
	result.details.same_priority_accounts_covered == false
}

test_failed_partial_overlap if {
	result := control.result with input as object.union(base_input, {
		"atp_strict_rule_sent_to": ["ceo@contoso.com", "cfo@contoso.com"],
		"eop_strict_rule_sent_to": ["ceo@contoso.com"],
	})
	result.status == "failed"
	result.details.same_priority_accounts_covered == false
}

test_failed_atp_rule_disabled if {
	result := control.result with input as object.union(base_input, {"atp_strict_rule_state": "Disabled"})
	result.status == "failed"
	contains(result.message, "Defender for Office 365 (ATP)")
	contains(result.message, "not enabled")
	result.details.atp_strict_rule_scoped == false
}

test_failed_eop_rule_disabled if {
	result := control.result with input as object.union(base_input, {"eop_strict_rule_state": "Disabled"})
	result.status == "failed"
	contains(result.message, "Exchange Online Protection (EOP)")
}

test_failed_unscoped_rules if {
	result := control.result with input as object.union(base_input, {
		"atp_strict_rule_sent_to": [],
		"eop_strict_rule_sent_to": [],
	})
	result.status == "failed"
	contains(result.message, "not scoped to specific recipients")
}

test_failed_eop_rule_not_found if {
	result := control.result with input as object.union(base_input, {
		"eop_strict_rule_found": false,
		"eop_strict_rule_state": null,
		"eop_strict_rule_sent_to": [],
	})
	result.status == "failed"
	contains(result.message, "Exchange Online Protection (EOP) strict preset rule was not found")
}

test_failed_atp_rule_not_found if {
	result := control.result with input as object.union(base_input, {
		"atp_strict_rule_found": false,
		"atp_strict_rule_state": null,
		"atp_strict_rule_sent_to": [],
	})
	result.status == "failed"
	contains(result.message, "Defender for Office 365 (ATP) strict preset rule was not found")
}

test_failed_both_rules_not_found_lists_both_reasons if {
	result := control.result with input as object.union(base_input, {
		"atp_strict_rule_found": false,
		"atp_strict_rule_state": null,
		"atp_strict_rule_sent_to": [],
		"eop_strict_rule_found": false,
		"eop_strict_rule_state": null,
		"eop_strict_rule_sent_to": [],
	})
	result.status == "failed"
	contains(result.message, "Defender for Office 365 (ATP)")
	contains(result.message, "Exchange Online Protection (EOP)")
}

# --- evidence_unavailable ---

test_evidence_unavailable_when_input_empty if {
	result := control.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_found_flag_null if {
	result := control.result with input as object.union(base_input, {"atp_strict_rule_found": null})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_found_flag_not_boolean if {
	result := control.result with input as object.union(base_input, {"eop_strict_rule_found": "yes"})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_found_rule_has_no_state if {
	result := control.result with input as object.union(base_input, {"eop_strict_rule_state": null})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_state_key_missing if {
	result := control.result with input as object.remove(base_input, ["atp_strict_rule_state"])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
