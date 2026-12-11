package cis.microsoft_365_foundations.v6_0_0.test_control_2_1_5

import rego.v1

# A policy with all three settings the way CIS 2.1.5 requires.
good_policy := {
	"Name": "Default",
	"EnableATPForSPOTeamsODB": true,
	"EnableSafeDocs": true,
	"AllowSafeDocsOpen": false,
}

unable_prefix := "Unable to determine Safe Attachments configuration for SharePoint, OneDrive, and Teams"

failed_prefix := "Safe Attachments for SharePoint, OneDrive, or Teams is not configured securely: "

test_compliant_all_three_settings_correct if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": good_policy}
	result.status == "passed"
	result.reason == null
	result.message == "Safe Attachments for SharePoint, OneDrive, and Teams is configured securely"
	result.affected_resources == []
	result.details.non_compliant_settings == []
	result.details.missing_settings == []
}

test_noncompliant_all_three_settings_wrong if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": {
		"Name": "Default",
		"EnableATPForSPOTeamsODB": false,
		"EnableSafeDocs": false,
		"AllowSafeDocsOpen": true,
	}}
	result.status == "failed"
	result.reason == null
	result.message == concat("", [failed_prefix, "AllowSafeDocsOpen, EnableATPForSPOTeamsODB, EnableSafeDocs"])
	result.affected_resources == ["Default"]
	result.details.non_compliant_settings == ["AllowSafeDocsOpen", "EnableATPForSPOTeamsODB", "EnableSafeDocs"]
}

# Any ONE wrong setting must fail, and the message must name it.
test_noncompliant_only_atp_for_spo_teams_odb_disabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": object.union(good_policy, {"EnableATPForSPOTeamsODB": false})}
	result.status == "failed"
	result.reason == null
	result.message == concat("", [failed_prefix, "EnableATPForSPOTeamsODB"])
	result.details.non_compliant_settings == ["EnableATPForSPOTeamsODB"]
}

test_noncompliant_only_safe_docs_disabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": object.union(good_policy, {"EnableSafeDocs": false})}
	result.status == "failed"
	result.reason == null
	result.message == concat("", [failed_prefix, "EnableSafeDocs"])
	result.details.non_compliant_settings == ["EnableSafeDocs"]
}

test_noncompliant_only_allow_safe_docs_open_enabled if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": object.union(good_policy, {"AllowSafeDocsOpen": true})}
	result.status == "failed"
	result.reason == null
	result.message == concat("", [failed_prefix, "AllowSafeDocsOpen"])
	result.details.non_compliant_settings == ["AllowSafeDocsOpen"]
}

# A known failure takes priority over a missing setting: ATP is off and
# EnableSafeDocs is missing, so fail and name EnableATPForSPOTeamsODB.
test_noncompliant_wrong_setting_beats_missing_setting if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": {
		"Name": "Default",
		"EnableATPForSPOTeamsODB": false,
		"AllowSafeDocsOpen": false,
	}}
	result.status == "failed"
	result.reason == null
	result.message == concat("", [failed_prefix, "EnableATPForSPOTeamsODB"])
	result.affected_resources == ["Default"]
	result.details.non_compliant_settings == ["EnableATPForSPOTeamsODB"]
	result.details.missing_settings == ["EnableSafeDocs"]
}

# Settings correct so far, but one is missing: unable to determine, not pass.
test_unable_to_determine_one_setting_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": object.remove(good_policy, ["EnableSafeDocs"])}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == concat("", [unable_prefix, ": missing EnableSafeDocs"])
	result.details.non_compliant_settings == []
	result.details.missing_settings == ["EnableSafeDocs"]
}

# A setting that is not a real true/false value cannot be checked.
test_unable_to_determine_setting_not_boolean if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": object.union(good_policy, {"EnableSafeDocs": "True"})}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.details.missing_settings == ["EnableSafeDocs"]
}

# Missing evidence must never pass.
test_unable_to_determine_empty_cmdlet_output if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": {}}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == concat("", [unable_prefix, ": missing AllowSafeDocsOpen, EnableATPForSPOTeamsODB, EnableSafeDocs"])
	result.details.missing_settings == ["AllowSafeDocsOpen", "EnableATPForSPOTeamsODB", "EnableSafeDocs"]
}

test_unable_to_determine_missing_atp_policy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == unable_prefix
	result.details == {"policies_evaluated": []}
}

test_unable_to_determine_null_atp_policy if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_5.result with input as {"atp_policy": null}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == unable_prefix
	result.details == {"policies_evaluated": []}
}
