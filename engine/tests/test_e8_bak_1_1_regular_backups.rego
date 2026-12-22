package essential_eight.asd_essential_eight.v2025.test_e8_bak_1_1

import rego.v1

control := data.essential_eight.asd_essential_eight.v2025.control_e8_bak_1_1

# Dates are built from the current time so the tests don't go stale
day_ns := ((24 * 60) * 60) * 1000000000

days_ago(n) := time.format(time.now_ns() - (n * day_ns))

role(name, members) := {"role_name": name, "member_count": count(members), "members": members}

users(n) := [{"id": sprintf("u%d", [i])} | some i in numbers.range(1, n)]

good_policies := [
	{"id": "p1", "service": "exchangeProtectionPolicy", "status": "active"},
	{"id": "p2", "service": "sharePointProtectionPolicy", "status": "active"},
	{"id": "p3", "service": "oneDriveForBusinessProtectionPolicy", "status": "active"},
]

good_restore_points := [
	{"id": "rp1", "protectionUnitType": "mailboxProtectionUnit"},
	{"id": "rp2", "protectionUnitType": "siteProtectionUnit"},
	{"id": "rp3", "protectionUnitType": "driveProtectionUnit"},
]

good_roles := [
	role("Microsoft 365 Backup Administrator", [{"id": "1"}, {"id": "2"}]),
	role("SharePoint Backup Administrator", [{"id": "3"}]),
	role("Exchange Backup Administrator", []),
]

good_sessions := [{"id": "s1", "status": "completed", "createdDateTime": days_ago(30)}]

base_input := {
	"protection_policies": good_policies,
	"recent_restore_points": good_restore_points,
	"restore_sessions": good_sessions,
	"backup_admin_roles": good_roles,
	"roles_not_found": [],
}

with_fields(fields) := object.union(base_input, fields)

# --- passed ---

test_passed_all_conditions_met if {
	result := control.result with input as base_input
	result.status == "passed"
	result.reason == null
	result.details.services_missing_active_policy == set()
	result.details.services_missing_recent_restore_point == set()
	result.details.has_recent_restore_session == true
	result.details.backup_admin_access_excessive == false
}

test_passed_at_admin_threshold if {
	roles := [role("Microsoft 365 Backup Administrator", users(5)), role("SharePoint Backup Administrator", []), role("Exchange Backup Administrator", [])]
	result := control.result with input as with_fields({"backup_admin_roles": roles})
	result.status == "passed"
	result.details.total_backup_admin_members == 5
}

# --- needs_review (there is no failed outcome for this control) ---

test_needs_review_missing_active_policy if {
	policies := [
		{"id": "p1", "service": "exchangeProtectionPolicy", "status": "active"},
		{"id": "p2", "service": "sharePointProtectionPolicy", "status": "inactive"},
		{"id": "p3", "service": "oneDriveForBusinessProtectionPolicy", "status": "active"},
	]
	result := control.result with input as with_fields({"protection_policies": policies})
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.services_missing_active_policy == {"SharePoint"}
	contains(result.message, "no active protection policy")
}

test_needs_review_missing_recent_restore_point if {
	points := [{"id": "rp1", "protectionUnitType": "mailboxProtectionUnit"}, {"id": "rp3", "protectionUnitType": "driveProtectionUnit"}]
	result := control.result with input as with_fields({"recent_restore_points": points})
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.services_missing_recent_restore_point == {"SharePoint"}
}

test_needs_review_no_restore_session if {
	result := control.result with input as with_fields({"restore_sessions": []})
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.has_recent_restore_session == false
}

test_needs_review_stale_restore_session if {
	sessions := [{"id": "s1", "status": "completed", "createdDateTime": days_ago(500)}]
	result := control.result with input as with_fields({"restore_sessions": sessions})
	result.status == "indeterminate"
	result.reason == "needs_review"
}

test_needs_review_recent_but_failed_restore_session if {
	sessions := [{"id": "s1", "status": "failed", "createdDateTime": days_ago(30)}]
	result := control.result with input as with_fields({"restore_sessions": sessions})
	result.status == "indeterminate"
	result.reason == "needs_review"
}

test_needs_review_excessive_backup_admin_access if {
	roles := [role("Microsoft 365 Backup Administrator", users(4)), role("SharePoint Backup Administrator", users(2)), role("Exchange Backup Administrator", [])]
	result := control.result with input as with_fields({"backup_admin_roles": roles})
	result.status == "indeterminate"
	result.reason == "needs_review"
	result.details.total_backup_admin_members == 6
	result.details.backup_admin_access_excessive == true
}

test_needs_review_nothing_configured_lists_every_reason if {
	result := control.result with input as {
		"protection_policies": [],
		"recent_restore_points": [],
		"restore_sessions": [],
		"backup_admin_roles": good_roles,
		"roles_not_found": [],
	}
	result.status == "indeterminate"
	result.reason == "needs_review"
	contains(result.message, "no active protection policy")
	contains(result.message, "no restore point")
	contains(result.message, "no completed restore session")
}

test_never_failed_even_when_everything_is_missing if {
	result := control.result with input as {
		"protection_policies": [],
		"recent_restore_points": [],
		"restore_sessions": [],
		"backup_admin_roles": [],
		"roles_not_found": [],
	}
	result.status != "failed"
	result.reason == "needs_review"
}

test_result_details_structure if {
	result := control.result with input as base_input
	result.details.backup_admin_threshold == 5
	result.details.restore_session_count == 1
	result.details.backup_admin_roles_not_found == []
}

# --- evidence_unavailable ---

test_evidence_unavailable_protection_policies_not_a_list if {
	result := control.result with input as with_fields({"protection_policies": null})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_recent_restore_points_missing if {
	result := control.result with input as object.remove(base_input, ["recent_restore_points"])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_restore_sessions_not_a_list if {
	result := control.result with input as with_fields({"restore_sessions": "none"})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_backup_admin_roles_missing if {
	result := control.result with input as object.remove(base_input, ["backup_admin_roles"])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_roles_not_found_missing if {
	result := control.result with input as object.remove(base_input, ["roles_not_found"])
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_role_without_members_list if {
	roles := [{"role_name": "Microsoft 365 Backup Administrator", "member_count": 2}]
	result := control.result with input as with_fields({"backup_admin_roles": roles})
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_evidence_unavailable_input_empty if {
	result := control.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
