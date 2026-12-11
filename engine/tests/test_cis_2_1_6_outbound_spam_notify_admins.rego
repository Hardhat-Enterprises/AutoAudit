package cis.microsoft_365_foundations.v6_0_0.test_control_2_1_6

import rego.v1

test_passed_configured if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"bcc_suspicious_outbound_mail": true, "notify_outbound_spam": true, "default_policy": {"BccSuspiciousOutboundAdditionalRecipients": ["sec@contoso.com"], "NotifyOutboundSpamRecipients": ["sec@contoso.com"]}}
	result.status == "passed"
	result.reason == null
	result.message == "Outbound spam Bcc and notification settings are enabled and recipients are configured"
}

test_failed_bcc_off if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"bcc_suspicious_outbound_mail": false, "notify_outbound_spam": true, "default_policy": {"BccSuspiciousOutboundAdditionalRecipients": [], "NotifyOutboundSpamRecipients": ["sec@contoso.com"]}}
	result.status == "failed"
	result.reason == null
	result.message == "Outbound spam Bcc or notification settings are disabled or missing recipients"
}

test_failed_no_recipients if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"bcc_suspicious_outbound_mail": true, "notify_outbound_spam": true, "default_policy": {"BccSuspiciousOutboundAdditionalRecipients": ["sec@contoso.com"], "NotifyOutboundSpamRecipients": []}}
	result.status == "failed"
	result.reason == null
}

test_failed_wins_over_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"bcc_suspicious_outbound_mail": false, "notify_outbound_spam": null, "default_policy": {}}
	result.status == "failed"
	result.reason == null
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine outbound spam Bcc or notification configuration"
}

test_indeterminate_missing_recipients if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"bcc_suspicious_outbound_mail": true, "notify_outbound_spam": true, "default_policy": {}}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_collector_error if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"bcc_suspicious_outbound_mail": false, "notify_outbound_spam": false, "collector_error": "Access denied", "default_policy": {"BccSuspiciousOutboundAdditionalRecipients": [], "NotifyOutboundSpamRecipients": []}}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_indeterminate_default_policy_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"default_policy": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

test_failed_default_policy_null_bcc_off if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_6.result with input as {"default_policy": null, "bcc_suspicious_outbound_mail": false}
	result.status == "failed"
	result.reason == null
}
