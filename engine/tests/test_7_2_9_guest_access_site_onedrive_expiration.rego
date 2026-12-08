package cis.microsoft_365_foundations.v6_0_0.test_control_7_2_9

import rego.v1

# --- Compliant ---

test_compliant_expiration_required_at_30_days if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": true,
		"external_user_expire_in_days": 30,
	}
	result.status == "passed"
	contains(result.message, "expire automatically within 30 days")
}

# --- Unavailable: SharePoint's minimum is 30 days, so 14 can't be the real setting ---

test_day_count_below_sharepoint_minimum_is_unavailable if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": true,
		"external_user_expire_in_days": 14,
	}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
}

# --- Non-compliant: expiration not required at all (tenant default) ---

test_non_compliant_expiration_not_required if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": false,
		"external_user_expire_in_days": 60,
	}
	result.status == "failed"
	contains(result.message, "not set to expire")
	result.details.external_user_expire_in_days == 60
}

# --- Non-compliant: expiration required, but set to more than 30 days ---

test_non_compliant_over_30_days if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": true,
		"external_user_expire_in_days": 60,
	}
	result.status == "failed"
}

test_non_compliant_31_days_just_over_limit if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": true,
		"external_user_expire_in_days": 31,
	}
	result.status == "failed"
}

# --- Non-compliant: expiration required but day count missing ---

test_unable_to_determine_when_days_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": true,
	}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.details.external_user_expire_in_days == null
}

# --- Evidence unavailable: no evidence at all ---

test_unable_to_determine_when_missing if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine guest access expiration configuration"
}

test_unable_to_determine_when_flag_null if {
	result := data.cis.microsoft_365_foundations.v6_0_0.control_7_2_9.result with input as {
		"external_user_expiration_required": null,
		"external_user_expire_in_days": 30,
	}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"
	result.message == "Unable to determine guest access expiration configuration"
}