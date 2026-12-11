package cis.microsoft_365_foundations.v6_0_0.test_control_1_3_4

import rego.v1

test_passed_both_disabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {"is_office_store_enabled": false, "is_app_and_services_trial_enabled": false}
    result.status == "passed"
    result.reason == null
    result.message == "User owned apps and services are restricted (disabled)"
}

test_failed_office_store_enabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {"is_office_store_enabled": true, "is_app_and_services_trial_enabled": false}
    result.status == "failed"
    result.reason == null
    result.message == "User owned apps and services are not restricted (enabled)"
}

test_failed_beats_missing_setting if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {"is_office_store_enabled": null, "is_app_and_services_trial_enabled": true}
    result.status == "failed"
    result.reason == null
}

test_passed_legacy_setting_only if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {"is_office_store_enabled": null, "is_app_and_services_trial_enabled": null, "user_owned_apps_enabled": false}
    result.status == "passed"
    result.reason == null
}

test_failed_legacy_setting_only if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {"is_office_store_enabled": null, "is_app_and_services_trial_enabled": null, "user_owned_apps_enabled": true}
    result.status == "failed"
    result.reason == null
}

test_indeterminate_one_modern_setting_missing if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {"is_office_store_enabled": false, "is_app_and_services_trial_enabled": null}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.message == "Unable to determine whether user owned apps and services are restricted"
}

test_indeterminate_missing_key if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_4.result with input as {}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
}
