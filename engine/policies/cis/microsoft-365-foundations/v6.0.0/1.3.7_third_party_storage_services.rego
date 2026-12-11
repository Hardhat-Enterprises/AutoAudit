# METADATA
# title: Ensure 'third-party storage services' are restricted in 'Microsoft 365 on the web'
# description: |
#   Third-party storage services (Dropbox, Google Drive, Box, etc.) can be
#   enabled for users in Microsoft 365 on the web, allowing them to store and
#   share documents outside organizational control alongside OneDrive and
#   team sites. This increases the risk of data breaches and makes it
#   difficult to maintain data privacy and security. Restrict the "Third
#   Party Storage Services" service principal in Entra ID to prevent this.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.3.7
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Application.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_1_3_7

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

evidence := input if is_object(input) else := {}

# A missing service principal is a known state (fail), but an existing one
# needs its accountEnabled value before we can decide.
evidence_complete if evidence.service_principal_exists == false

evidence_complete if {
    evidence.service_principal_exists == true
    is_boolean(evidence.account_enabled)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine whether the 'Third Party Storage Services' service principal exists or is enabled",
    "details": {
        "evidence_available": false,
        "service_principal_exists": object.get(evidence, "service_principal_exists", null),
        "account_enabled": object.get(evidence, "account_enabled", null),
    },
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

result := output if {
    evidence_complete
    exists := evidence.service_principal_exists
    enabled := object.get(evidence, "account_enabled", null)
    is_compliant := is_restricted(exists, enabled)

    output := {
        "status": status_for(is_compliant),
        "reason": null,
        "message": generate_message(exists, enabled),
        "affected_resources": affected_resources(exists, enabled),
        "details": {
            "service_principal_exists": exists,
            "account_enabled": enabled,
            "app_id": "c1f33bc0-bdb4-4248-ba9b-096807ddb43e"
        }
    }
}

# Compliant only when the service principal has been created AND disabled
is_restricted(exists, enabled) := true if {
    exists == true
    enabled == false
} else := false

generate_message(exists, enabled) := msg if {
    exists == true
    enabled == false
    msg := "The 'Third Party Storage Services' service principal is disabled; third-party storage is restricted."
}

generate_message(exists, _) := msg if {
    exists == false
    msg := "The 'Third Party Storage Services' service principal has not been created; third-party storage remains available by default."
}

generate_message(exists, enabled) := msg if {
    exists == true
    enabled == true
    msg := "The 'Third Party Storage Services' service principal exists but is still enabled (accountEnabled: true)."
}

affected_resources(exists, enabled) := [] if {
    exists == true
    enabled == false
} else := ["Third Party Storage Services (appId: c1f33bc0-bdb4-4248-ba9b-096807ddb43e)"]