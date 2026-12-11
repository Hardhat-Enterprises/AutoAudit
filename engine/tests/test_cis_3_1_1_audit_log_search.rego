package cis.microsoft_365_foundations.v6_0_0.test_control_3_1_1

import rego.v1

test_passed_enabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_3_1_1.result with input as {"unified_audit_log_ingestion_enabled": true}
	result.status == "passed"
	result.reason == null
	result.message == "Microsoft 365 audit log search is enabled (UnifiedAuditLogIngestionEnabled is True)"
}

test_failed_disabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_3_1_1.result with input as {"unified_audit_log_ingestion_enabled": false}
	result.status == "failed"
	result.reason == null
	result.message == "Microsoft 365 audit log search is disabled (UnifiedAuditLogIngestionEnabled is False)"
}

test_indeterminate_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_3_1_1.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine Microsoft 365 audit log search status"
}

test_indeterminate_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_3_1_1.result with input as {"unified_audit_log_ingestion_enabled": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}
