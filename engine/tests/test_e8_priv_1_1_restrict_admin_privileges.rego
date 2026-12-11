package essential_eight.asd_essential_eight.v2025.test_e8_priv_1_1

import rego.v1

admin(i, synced) := {
	"id": sprintf("u%d", [i]),
	"userPrincipalName": sprintf("a%d@contoso.com", [i]),
	"displayName": sprintf("Admin %d", [i]),
	"on_premises_sync_enabled": synced,
	"admin_roles": ["Global Administrator"],
}

cloud_admins(n) := [admin(i, false) | some i in numbers.range(1, n)]

res(input_data) := r if {
	r := data.essential_eight.asd_essential_eight.v2025.control_e8_priv_1_1.result with input as input_data
}

test_passed_cloud_only_within_threshold if {
	r := res({"admin_accounts": cloud_admins(2)})
	r.status == "passed"
	r.reason == null
	r.details.synced_admin_count == 0
	r.details.threshold_exceeded == false
}

test_passed_at_threshold if {
	r := res({"admin_accounts": cloud_admins(5)})
	r.status == "passed"
	r.details.threshold_exceeded == false
}

test_passed_without_collector_summary_counts if {
	# Result must not depend on total_admin_accounts and the other summary keys.
	r := res({"admin_accounts": cloud_admins(2)})
	r.status == "passed"
	r.details.total_admin_accounts == 2
}

test_failed_synced_account if {
	r := res({"admin_accounts": [admin(1, false), admin(2, true)]})
	r.status == "failed"
	r.details.synced_admin_count == 1
	"a2@contoso.com" in r.details.synced_accounts
	r.details.threshold_exceeded == false
}

test_failed_threshold_exceeded if {
	r := res({"admin_accounts": cloud_admins(6)})
	r.status == "failed"
	r.details.threshold_exceeded == true
	r.details.synced_admin_count == 0
}

test_failed_synced_and_threshold_exceeded if {
	r := res({"admin_accounts": array.concat([admin(1, true)], [admin(i, false) | some i in numbers.range(2, 6)])})
	r.status == "failed"
	r.details.synced_admin_count == 1
	r.details.threshold_exceeded == true
	contains(r.message, "synced from on-premises")
	contains(r.message, "exceeding the threshold")
}

test_indeterminate_zero_admins if {
	r := res({"admin_accounts": []})
	r.status == "indeterminate"
	r.reason == "evidence_unavailable"
}

test_indeterminate_missing_admin_accounts if {
	r := res({})
	r.status == "indeterminate"
	r.reason == "evidence_unavailable"
}

test_indeterminate_admin_accounts_not_a_list if {
	r := res({"admin_accounts": "not-a-list"})
	r.status == "indeterminate"
	r.reason == "evidence_unavailable"
}

test_indeterminate_flag_null if {
	r := res({"admin_accounts": [object.union(admin(1, false), {"on_premises_sync_enabled": null})]})
	r.status == "indeterminate"
	r.reason == "evidence_unavailable"
}

test_indeterminate_flag_missing if {
	r := res({"admin_accounts": [{"id": "u1", "userPrincipalName": "a1@contoso.com"}]})
	r.status == "indeterminate"
	r.reason == "evidence_unavailable"
}

test_indeterminate_flag_not_boolean if {
	r := res({"admin_accounts": [object.union(admin(1, false), {"on_premises_sync_enabled": "true"})]})
	r.status == "indeterminate"
	r.reason == "evidence_unavailable"
}
