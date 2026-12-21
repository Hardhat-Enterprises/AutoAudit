package cis.microsoft_365_foundations.v6_0_0.test_control_1_3_5

import rego.v1

test_passed_enabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_5.result with input as {"internal_phishing_protection_enabled": true}
    result.status == "passed"
    result.reason == null
    result.message == "Microsoft Forms internal phishing protection is enabled"
}

test_failed_disabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_5.result with input as {"internal_phishing_protection_enabled": false}
    result.status == "failed"
    result.reason == null
    result.message == "Microsoft Forms internal phishing protection is not enabled"
}

test_indeterminate_null if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_5.result with input as {"internal_phishing_protection_enabled": null}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.message == "Unable to determine Microsoft Forms internal phishing protection setting"
}

test_indeterminate_missing_key if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_5.result with input as {}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
}
