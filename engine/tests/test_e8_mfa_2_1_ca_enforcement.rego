package essential_eight.asd_essential_eight.v2025.test_e8_mfa_2_1

import rego.v1

control := data.essential_eight.asd_essential_eight.v2025.control_e8_mfa_2_1

# Policy summaries shaped like the collector's output
all_users_all_apps := {
	"id": "policy-001",
	"display_name": "Require MFA for all users",
	"state": "enabled",
	"targets_all_users": true,
	"targets_all_apps": true,
	"has_exclusions": false,
	"requires_mfa": true,
}

all_users_with_exclusions := object.union(all_users_all_apps, {
	"id": "policy-002",
	"display_name": "Require MFA - with exclusions",
	"exclude_users": ["breakglass@contoso.com"],
	"has_exclusions": true,
})

privileged_roles_all_apps := object.union(all_users_all_apps, {
	"id": "policy-003",
	"display_name": "Require MFA for privileged roles",
	"targets_all_users": false,
	"include_roles": ["62e90394-69f5-4237-9190-012177145e10"],
})

all_users_specific_apps := object.union(all_users_all_apps, {
	"id": "policy-004",
	"display_name": "Require MFA - specific apps only",
	"targets_all_apps": false,
})

collector(all_users, privileged) := {
	"policies_requiring_mfa_for_all_users": all_users,
	"policies_requiring_mfa_for_privileged_roles": privileged,
}

# --- passed ---

test_passed_all_users_all_apps_no_exclusions if {
	result := control.result with input as collector([all_users_all_apps], [])
	result.status == "passed"
	result.reason == null
	result.details.qualifying_policies_count == 1
	result.details.full_coverage_policy_names == ["Require MFA for all users"]
}

test_passed_when_one_full_policy_sits_beside_a_partial_one if {
	result := control.result with input as collector([all_users_with_exclusions, all_users_all_apps], [])
	result.status == "passed"
}

test_passed_full_policy_in_privileged_list if {
	result := control.result with input as collector([], [all_users_all_apps])
	result.status == "passed"
}

# --- failed ---

test_failed_no_policies if {
	result := control.result with input as collector([], [])
	result.status == "failed"
	result.reason == null
	contains(result.message, "No enabled Conditional Access policy")
}

test_failed_only_specific_apps if {
	result := control.result with input as collector([all_users_specific_apps], [])
	result.status == "failed"
	result.details.qualifying_policies_count == 0
}

test_failed_specific_apps_in_both_lists if {
	result := control.result with input as collector([all_users_specific_apps], [object.union(all_users_specific_apps, {"id": "p5"})])
	result.status == "failed"
}

# --- needs_review ---

test_needs_review_all_apps_policy_has_exclusions if {
	result := control.result with input as collector([all_users_with_exclusions], [])
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.review_policies[0].has_exclusions == true
}

test_needs_review_privileged_roles_only if {
	result := control.result with input as collector([], [privileged_roles_all_apps])
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.review_policies[0].targets_all_users == false
}

test_needs_review_every_all_apps_policy_is_partial if {
	result := control.result with input as collector([all_users_with_exclusions], [privileged_roles_all_apps])
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.qualifying_policies_count == 2
}

test_needs_review_ignores_specific_apps_policy if {
	result := control.result with input as collector([all_users_specific_apps, all_users_with_exclusions], [])
	result.status == "indeterminate"
	result.reason == "needs_review"
}

# --- evidence_unavailable ---

test_evidence_unavailable_input_empty if {
	result := control.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_all_users_list_missing if {
	result := control.result with input as {"policies_requiring_mfa_for_privileged_roles": []}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_privileged_list_not_a_list if {
	result := control.result with input as collector([all_users_all_apps], null)
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_all_apps_policy_missing_exclusion_flag if {
	policy := object.remove(all_users_all_apps, ["has_exclusions"])
	result := control.result with input as collector([policy], [])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_all_apps_policy_missing_all_users_flag if {
	policy := object.remove(all_users_all_apps, ["targets_all_users"])
	result := control.result with input as collector([policy], [])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_targets_all_apps_not_boolean if {
	policy := object.union(all_users_all_apps, {"targets_all_apps": "yes"})
	result := control.result with input as collector([policy], [])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_beats_a_full_coverage_policy if {
	# One unreadable policy stops the control passing on the strength of another
	broken := object.remove(all_users_with_exclusions, ["targets_all_users"])
	result := control.result with input as collector([all_users_all_apps, broken], [])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
