# METADATA
# title: Ensure reauthentication with verification code is restricted
# description: Ensure verification-code users are required to reauthenticate within 15 days.
# custom:
#   control_id: CIS-7.2.10
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: SharePoint
#   requires_permissions:
#     - SharePoint.Admin

package cis.microsoft_365_foundations.v6_0_0.control_7_2_10

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

evidence := input if is_object(input) else := {}

attestation_required := object.get(evidence, "email_attestation_required", null)

reauth_days := object.get(evidence, "email_attestation_reauth_days", null)

# SharePoint accepts 1 to 365 days, so a value outside that range can't be
# the real setting.
evidence_complete if {
    attestation_required == true
    is_number(reauth_days)
    reauth_days >= 1
    reauth_days <= 365
}

# Reauthentication being off already fails, whatever the day count says.
evidence_complete if attestation_required == false

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine verification code reauthentication configuration",
    "details": {
        "evidence_available": false,
        "email_attestation_required": attestation_required,
        "email_attestation_reauth_days": reauth_days,
    },
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

default compliant := false

compliant if {
    attestation_required == true
    is_number(reauth_days)
    reauth_days <= 15
}

result := output if {
    evidence_complete

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(compliant),
        "details": {
            "email_attestation_required": attestation_required,
            "email_attestation_reauth_days": reauth_days,
        },
    }
}

generate_message(true) := "Verification code reauthentication is restricted to 15 days or less"

generate_message(false) := "Verification code reauthentication is not restricted to 15 days or less"
