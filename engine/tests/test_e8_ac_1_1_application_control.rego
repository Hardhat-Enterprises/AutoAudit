package essential_eight.asd_essential_eight.v2025.test_e8_ac_1_1

import rego.v1

control := data.essential_eight.asd_essential_eight.v2025.control_e8_ac_1_1

base_input := {
	"policies_found": 1,
	"weakest_policy_name": "Application Control - Workstations",
	"graph_source_type": "modern_configuration_policy",
	"graph_policy_id": "pol-1",
	"configured_enforcement_state": "enforced",
	"trust_reputation": false,
	"trust_managed_installer": true,
	"assignment_scope": "all_devices",
	"has_exclusions": false,
	"effective_device_state_verified": false,
}

with_fields(fields) := object.union(base_input, fields)

# --- passed ---

test_passed_enforced_and_assigned_tenant_wide if {
	result := control.result with input as base_input
	result.status == "passed"
	result.reason == null
	contains(result.message, "Application Control - Workstations")
	result.details.deployment_confirmed == true
}

test_passed_when_reputation_and_managed_installer_both_trusted if {
	result := control.result with input as with_fields({"trust_reputation": true, "trust_managed_installer": true})
	result.status == "passed"
}

# --- failed ---

test_failed_audit_only if {
	result := control.result with input as with_fields({"configured_enforcement_state": "audit_only"})
	result.status == "failed"
	result.reason == null
	contains(result.message, "not enforced")
}

test_failed_not_configured_state_with_a_policy_present if {
	result := control.result with input as with_fields({"configured_enforcement_state": "not_configured"})
	result.status == "failed"
}

test_failed_reputation_only_trust if {
	result := control.result with input as with_fields({"trust_reputation": true, "trust_managed_installer": false})
	result.status == "failed"
	contains(result.message, "reputation alone")
	result.details.reputation_only_trust == true
}

test_failed_policy_not_assigned if {
	result := control.result with input as with_fields({"assignment_scope": "none"})
	result.status == "failed"
	contains(result.message, "not assigned")
}

test_failed_lists_every_route_that_applies if {
	result := control.result with input as with_fields({
		"configured_enforcement_state": "audit_only",
		"assignment_scope": "none",
	})
	result.status == "failed"
	contains(result.message, "not assigned")
	contains(result.message, "not enforced")
}

test_failed_audit_only_takes_priority_over_group_scope if {
	result := control.result with input as with_fields({
		"configured_enforcement_state": "audit_only",
		"assignment_scope": "group_scoped",
	})
	result.status == "failed"
}

# --- needs_review: enforced, but coverage can't be confirmed ---

test_needs_review_group_scoped_assignment if {
	result := control.result with input as with_fields({"assignment_scope": "group_scoped"})
	result.status == "indeterminate"
	result.reason == "needs_review"
	contains(result.message, "group_scoped")
	result.details.deployment_confirmed == false
}

test_needs_review_assignment_with_exclusions if {
	result := control.result with input as with_fields({"has_exclusions": true})
	result.status == "indeterminate"
	result.reason == "needs_review"
}

test_needs_review_group_scoped_and_exclusions if {
	result := control.result with input as with_fields({"assignment_scope": "group_scoped", "has_exclusions": true})
	result.status == "indeterminate"
	result.reason == "needs_review"
}

# --- evidence_unavailable ---

test_evidence_unavailable_no_policy_found if {
	result := control.result with input as with_fields({
		"policies_found": 0,
		"configured_enforcement_state": "not_configured",
		"assignment_scope": "none",
	})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_no_policy_found_is_never_a_fail if {
	# policies_found of 0 with a fail-looking state must still be evidence_unavailable.
	result := control.result with input as with_fields({
		"policies_found": 0,
		"configured_enforcement_state": "audit_only",
		"assignment_scope": "none",
	})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_unknown_enforcement_state if {
	result := control.result with input as with_fields({"configured_enforcement_state": "unknown"})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_unknown_assignment_scope if {
	result := control.result with input as with_fields({"assignment_scope": "unknown"})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_unknown_beats_fail if {
	result := control.result with input as with_fields({
		"configured_enforcement_state": "unknown",
		"assignment_scope": "none",
	})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_has_exclusions_missing if {
	result := control.result with input as object.remove(base_input, ["has_exclusions"])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_policies_found_missing if {
	result := control.result with input as object.remove(base_input, ["policies_found"])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_when_input_empty if {
	result := control.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
