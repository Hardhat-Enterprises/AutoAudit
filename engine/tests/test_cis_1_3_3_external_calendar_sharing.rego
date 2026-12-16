package cis.microsoft_365_foundations.v6_0_0.test_control_1_3_3

import rego.v1

# ---------------------------------------------------------------------------
# Helpers: build minimal policy entries matching what the collector emits
# ---------------------------------------------------------------------------

_policy_external_disabled := {
	"name": "Default Sharing Policy",
	"domains": ["*:CalendarSharingFreeBusySimple", "Anonymous:CalendarSharingFreeBusyReviewer"],
	"enabled": false,
}

_policy_external_enabled := {
	"name": "Default Sharing Policy",
	"domains": ["*:CalendarSharingFreeBusySimple"],
	"enabled": true,
}

_second_policy_external_enabled := {
	"name": "Custom External Policy",
	"domains": ["Anonymous:CalendarSharingFreeBusyReviewer"],
	"enabled": true,
}

_default_policy_disabled := {"Name": "Default Sharing Policy", "Enabled": false}

# ---------------------------------------------------------------------------
# Test: compliant — no sharing policies at all
# ---------------------------------------------------------------------------

test_compliant_no_policies if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled, "policies_allowing_external": []}
	result.status == "passed"
	result.reason == null
	contains(result.message, "No sharing policies")
}

# ---------------------------------------------------------------------------
# Test: compliant — external policy exists but is disabled
# ---------------------------------------------------------------------------

test_compliant_external_policy_disabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled, "policies_allowing_external": [_policy_external_disabled]}
	result.status == "passed"
	result.reason == null
	count(result.details.enabled_external_policies) == 0
}

# ---------------------------------------------------------------------------
# Test: non-compliant — one enabled policy allows external sharing
# ---------------------------------------------------------------------------

test_non_compliant_one_enabled_policy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled, "policies_allowing_external": [_policy_external_enabled]}
	result.status == "failed"
	result.reason == null
	count(result.details.enabled_external_policies) == 1
	contains(result.message, "1 sharing policy")
}

# ---------------------------------------------------------------------------
# Test: non-compliant — multiple enabled policies, affected resources listed
# ---------------------------------------------------------------------------

test_non_compliant_multiple_enabled_policies if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled, "policies_allowing_external": [_policy_external_enabled, _second_policy_external_enabled]}
	result.status == "failed"
	result.reason == null
	count(result.details.enabled_external_policies) == 2
	count(result.affected_resources) == 2
}

# ---------------------------------------------------------------------------
# Test: mixed — one enabled and one disabled, only enabled counts
# ---------------------------------------------------------------------------

test_mixed_enabled_and_disabled_policies if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled, "policies_allowing_external": [_policy_external_disabled, _policy_external_enabled]}
	result.status == "failed"
	result.reason == null
	count(result.details.enabled_external_policies) == 1
}

# ---------------------------------------------------------------------------
# Test: missing data — no evidence at all must fail closed
# ---------------------------------------------------------------------------

test_missing_policies_field if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine external calendar sharing configuration: sharing policy evidence is missing"
	result.details == {}
}

# ---------------------------------------------------------------------------
# Test: result structure contains expected fields
# ---------------------------------------------------------------------------

test_result_structure if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled, "policies_allowing_external": [_policy_external_enabled]}
	_ = result.status
	_ = result.reason
	_ = result.message
	_ = result.affected_resources
	_ = result.details.policies_allowing_external
	_ = result.details.enabled_external_policies
}

# ---------------------------------------------------------------------------
# NEW (codex fix): non-compliant — Default Sharing Policy enabled with NO domains
# ---------------------------------------------------------------------------

test_non_compliant_default_policy_enabled_no_domains if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {
		"policies_allowing_external": [],
		"default_policy": {"Name": "Default Sharing Policy", "Enabled": true},
	}
	result.status == "failed"
	result.reason == null
	contains(result.message, "Default Sharing Policy is enabled")
}

# ---------------------------------------------------------------------------
# NEW (codex fix): compliant — Default Sharing Policy explicitly disabled
# ---------------------------------------------------------------------------

test_compliant_default_policy_disabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {
		"policies_allowing_external": [],
		"default_policy": {"Name": "Default Sharing Policy", "Enabled": false},
	}
	result.status == "passed"
	result.reason == null
}

# ---------------------------------------------------------------------------
# Missing evidence: Default Sharing Policy not collected must fail closed
# ---------------------------------------------------------------------------

test_non_compliant_default_policy_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"policies_allowing_external": []}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine the Default Sharing Policy configuration"
	result.details.default_policy_status == "unknown"
	result.affected_resources == []
}

test_non_compliant_default_policy_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {
		"policies_allowing_external": [],
		"default_policy": null,
	}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine the Default Sharing Policy configuration"
	result.details.default_policy_status == "unknown"
	result.affected_resources == []
}

test_non_compliant_default_policy_enabled_flag_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {
		"policies_allowing_external": [],
		"default_policy": {"Name": "Default Sharing Policy"},
	}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine the Default Sharing Policy configuration"
	result.details.default_policy_status == "unknown"
	result.affected_resources == []
}

# ---------------------------------------------------------------------------
# A known failure takes priority over missing evidence
# ---------------------------------------------------------------------------

# An enabled Partners policy allows external sharing and the Default Sharing
# Policy has no Enabled field: fail and name the Partners policy.
test_non_compliant_external_policy_beats_unknown_default_policy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {
		"policies_allowing_external": [{
			"name": "Partners",
			"domains": ["partner.com:CalendarSharingFreeBusySimple"],
			"enabled": true,
		}],
		"default_policy": {"Name": "Default Sharing Policy"},
	}
	result.status == "failed"
	result.reason == null
	result.message == "1 sharing policy(ies) allow external calendar sharing"
	result.affected_resources == ["Partners"]
	result.details.default_policy_status == "unknown"
}

# The policies list itself is missing: unable to determine, even if the
# Default Sharing Policy is disabled.
test_non_compliant_policies_list_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_3.result with input as {"default_policy": _default_policy_disabled}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine external calendar sharing configuration: sharing policy evidence is missing"
	result.details == {}
}
