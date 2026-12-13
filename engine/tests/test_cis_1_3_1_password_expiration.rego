package cis.microsoft_365_foundations.v6_0_0.test_control_1_3_1

import rego.v1

test_passed_never_expires if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_1.result with input as {"domains": [{"domain_name": "a.com", "is_managed": true, "password_validity_days": 2147483647}]}
    result.status == "passed"
    result.reason == null
    result.message == "All 1 managed domain(s) have password expiration disabled"
}

test_failed_expires_after_60_days if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_1.result with input as {"domains": [{"domain_name": "a.com", "is_managed": true, "password_validity_days": 60}]}
    result.status == "failed"
    result.reason == null
    result.message == "1 of 1 managed domain(s) have password expiration enabled"
}

test_failed_beats_unknown_domain if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_1.result with input as {"domains": [{"domain_name": "a.com", "is_managed": true, "password_validity_days": 60}, {"domain_name": "b.com", "is_managed": true, "password_validity_days": null}]}
    result.status == "failed"
    result.reason == null
    result.message == "1 of 2 managed domain(s) have password expiration enabled"
}

test_indeterminate_unknown_validity if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_1.result with input as {"domains": [{"domain_name": "a.com", "is_managed": true, "password_validity_days": null}]}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.message == "Unable to check password expiration for 1 managed domain(s)"
}

test_indeterminate_no_managed_domains if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_1.result with input as {"domains": [{"domain_name": "a.com", "is_managed": false, "password_validity_days": 90}]}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
}

test_indeterminate_missing_key if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_1_3_1.result with input as {}
    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
}
