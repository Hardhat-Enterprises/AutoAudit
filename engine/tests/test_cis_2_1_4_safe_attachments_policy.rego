package cis.microsoft_365_foundations.v6_0_0.test_control_2_1_4

import rego.v1

test_compliant_built_in_policy if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Identity": "Built-In Protection Policy", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == true
    result.message == "Safe Attachments is enabled, set to Block and uses AdminOnlyAccessPolicy on every policy."
    result.details.evaluation_status == "passed"
    count(result.affected_resources) == 0
}

test_compliant_with_custom_and_preset_policies if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
            {"Name": "Strict Preset Security Policy1700000000000", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
            {"Name": "Finance attachments", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == true
    count(result.details.weaker_policies) == 0
}

test_non_compliant_built_in_policy_disabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Identity": "Built-In Protection Policy", "Enable": false, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == false
    result.message == "Safe Attachments Built-In Protection Policy has the wrong value for: Enable."
    result.details.wrong_settings == {"Enable"}
    result.details.evaluation_status == "failed"
    result.affected_resources == ["Non-compliant Safe Attachments policy: Built-In Protection Policy"]
}

test_non_compliant_wrong_action_and_quarantine_tag if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": true, "Action": "Allow", "QuarantineTag": "DefaultFullAccessPolicy"},
        ],
    }

    result.compliant == false
    result.message == "Safe Attachments Built-In Protection Policy has the wrong value for: Action, QuarantineTag."
    result.details.wrong_settings == {"Action", "QuarantineTag"}
}

# a wrong setting should still fail when another setting is missing
test_non_compliant_wrong_setting_with_missing_setting if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": false, "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == false
    result.message == "Safe Attachments Built-In Protection Policy has the wrong value for: Enable."
    result.details.missing_settings == {"Action"}
    result.details.evaluation_status == "failed"
}

test_weaker_custom_policy_needs_review if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
            {"Name": "Finance attachments", "Enable": true, "Action": "Allow", "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == false
    result.message == "Built-In Protection Policy is correct, but these policies are weaker and need review: Finance attachments."
    result.details.evaluation_status == "indeterminate"
    result.details.reason == "needs_review"
    result.affected_resources == ["Finance attachments"]
}

test_built_in_policy_not_found if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Finance attachments", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == false
    result.message == "Unable to determine Safe Attachments configuration: Built-In Protection Policy was not found."
    result.details.evaluation_status == "indeterminate"
    result.details.reason == "evidence_unavailable"
}

test_built_in_policy_missing_setting if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": true, "Action": "Block"},
        ],
    }

    result.compliant == false
    result.message == "Unable to determine Safe Attachments configuration: Built-In Protection Policy is missing QuarantineTag."
    result.details.reason == "evidence_unavailable"
}

# if the enum comes through as a number we can't read it, so it can't pass
test_action_as_number_is_not_a_pass if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": true, "Action": 1, "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == false
    result.details.missing_settings == {"Action"}
    result.details.reason == "evidence_unavailable"
}

test_custom_policy_missing_setting if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {
        "safe_attachment_policies": [
            {"Name": "Built-In Protection Policy", "Enable": true, "Action": "Block", "QuarantineTag": "AdminOnlyAccessPolicy"},
            {"Name": "Finance attachments", "Enable": true, "QuarantineTag": "AdminOnlyAccessPolicy"},
        ],
    }

    result.compliant == false
    result.message == "Unable to determine Safe Attachments configuration: missing settings on Finance attachments."
    result.details.reason == "evidence_unavailable"
}

test_missing_evidence if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {}

    result.compliant == false
    result.message == "Unable to determine Safe Attachments configuration: Safe Attachments policy data is missing or invalid."
    result.details.reason == "evidence_unavailable"
}

test_null_evidence if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {"safe_attachment_policies": null}

    result.compliant == false
    result.details.reason == "evidence_unavailable"
}

test_empty_policy_list if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_4.result with input as {"safe_attachment_policies": []}

    result.compliant == false
    result.details.reason == "evidence_unavailable"
}
