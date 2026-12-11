package cis.microsoft_365_foundations.v6_0_0.test_control_1_1_1

import rego.v1

test_passed_all_cloud_only if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_1_1.result with input as {"admin_accounts": [{"userPrincipalName": "admin@test.com", "displayName": "Admin", "on_premises_sync_enabled": false, "admin_roles": ["Global Administrator"]}]}
    result.status == "passed"
    result.reason == null
    result.message == "All 1 administrative account(s) are cloud-only"
}

test_failed_synced_admin if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_1_1.result with input as {"admin_accounts": [{"userPrincipalName": "admin@test.com", "displayName": "Admin", "on_premises_sync_enabled": true, "admin_roles": ["Global Administrator"]}]}
    result.status == "failed"
    result.reason == null
    result.message == "1 of 1 administrative account(s) are synced from on-premises AD"
}

test_indeterminate_missing_key if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_1_1.result with input as {}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.message == "Unable to check administrative accounts because no admin account data was returned"
}

test_indeterminate_null if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_1_1.result with input as {"admin_accounts": null}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
}

test_indeterminate_empty_list if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_1_1.result with input as {"admin_accounts": []}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
}
