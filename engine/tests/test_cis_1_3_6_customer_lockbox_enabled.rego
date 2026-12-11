package cis.microsoft_365_foundations.v6_0_0.test_control_1_3_6

import rego.v1

test_passed_customer_lockbox_enabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_6.result with input as {"customer_lockbox_enabled": true}
    result.status == "passed"
    result.reason == null
    result.message == "Customer Lockbox is enabled"
}

test_failed_customer_lockbox_disabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_6.result with input as {"customer_lockbox_enabled": false}
    result.status == "failed"
    result.reason == null
    result.message == "Customer Lockbox is not enabled"
}

test_indeterminate_null if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_6.result with input as {"customer_lockbox_enabled": null}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.message == "Unable to verify Customer Lockbox status"
}

test_indeterminate_missing_key if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_6.result with input as {}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.message == "Unable to verify Customer Lockbox status"
}
