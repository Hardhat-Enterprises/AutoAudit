package cis.microsoft_365_foundations.v6_0_0.test_control_2_1_15

import rego.v1

test_compliant_cis_values if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == true
    result.message == "Outbound spam filter policy meets the required limits and notifies 1 recipient(s)."
    result.details.evaluation_status == "passed"
    count(result.affected_resources) == 0
}

# stricter values than CIS should pass too
test_compliant_strict_values if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 400,
            "RecipientLimitInternalPerHour": 800,
            "RecipientLimitPerDay": 800,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["", "secops@contoso.com"],
        },
    }

    result.compliant == true
    result.message == "Outbound spam filter policy meets the required limits and notifies 1 recipient(s)."
}

test_non_compliant_microsoft_defaults if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 0,
            "RecipientLimitInternalPerHour": 0,
            "RecipientLimitPerDay": 0,
            "ActionWhenThresholdReached": "BlockUserForToday",
            "NotifyOutboundSpamRecipients": [],
        },
    }

    result.compliant == false
    result.message == "Outbound spam filter policy is misconfigured: ActionWhenThresholdReached is BlockUserForToday (should be BlockUser), NotifyOutboundSpamRecipients has no recipients (should have a monitored mailbox), RecipientLimitExternalPerHour is 0 (should be 1 to 500), RecipientLimitInternalPerHour is 0 (should be 1 to 1000), RecipientLimitPerDay is 0 (should be 1 to 1000)."
    count(result.details.bad_settings) == 5
    result.details.evaluation_status == "failed"
    result.affected_resources == ["Outbound Spam Filter Policy"]
}

test_non_compliant_external_limit_too_high if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 501,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.message == "Outbound spam filter policy is misconfigured: RecipientLimitExternalPerHour is 501 (should be 1 to 500)."
    result.details.bad_settings == {"RecipientLimitExternalPerHour"}
}

test_non_compliant_daily_limit_zero if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 0,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.details.bad_settings == {"RecipientLimitPerDay"}
}

test_non_compliant_block_user_for_today if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "BlockUserForToday",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.message == "Outbound spam filter policy is misconfigured: ActionWhenThresholdReached is BlockUserForToday (should be BlockUser)."
}

test_non_compliant_alert_only if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "Alert",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.details.bad_settings == {"ActionWhenThresholdReached"}
}

test_non_compliant_no_recipients if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": [],
        },
    }

    result.compliant == false
    result.message == "Outbound spam filter policy is misconfigured: NotifyOutboundSpamRecipients has no recipients (should have a monitored mailbox)."
}

test_non_compliant_blank_recipient_only if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["  "],
        },
    }

    result.compliant == false
    result.details.bad_settings == {"NotifyOutboundSpamRecipients"}
}

# a bad setting should still fail when another value is missing
test_non_compliant_bad_setting_with_missing_value if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 0,
            "RecipientLimitInternalPerHour": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.message == "Outbound spam filter policy is misconfigured: RecipientLimitExternalPerHour is 0 (should be 1 to 500)."
    result.details.missing_settings == {"RecipientLimitPerDay"}
    result.details.evaluation_status == "failed"
}

test_missing_daily_limit if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.message == "Unable to determine outbound spam filter policy configuration: missing or invalid RecipientLimitPerDay."
    result.details.evaluation_status == "indeterminate"
    result.details.reason == "evidence_unavailable"
}

test_limit_as_text if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": "500",
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": "BlockUser",
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.details.missing_settings == {"RecipientLimitExternalPerHour"}
}

# if the enum comes through as a number we can't read it, so it can't pass
test_action_as_number if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {
        "default_policy": {
            "Identity": "Default",
            "RecipientLimitExternalPerHour": 500,
            "RecipientLimitInternalPerHour": 1000,
            "RecipientLimitPerDay": 1000,
            "ActionWhenThresholdReached": 2,
            "NotifyOutboundSpamRecipients": ["secops@contoso.com"],
        },
    }

    result.compliant == false
    result.details.missing_settings == {"ActionWhenThresholdReached"}
    result.details.reason == "evidence_unavailable"
}

test_missing_default_policy if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {}

    result.compliant == false
    result.message == "Unable to determine outbound spam filter policy configuration: default policy was not returned."
    result.details.reason == "evidence_unavailable"
}

test_null_default_policy if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_2_1_15.result with input as {"default_policy": null}

    result.compliant == false
    result.message == "Unable to determine outbound spam filter policy configuration: default policy was not returned."
}
