# METADATA
# title: Ensure 'AuditDisabled' organizationally is set to 'False'
# description: |
#   Mailbox auditing is enabled by default for all organizations. Ensure that
#   organization-wide auditing has not been explicitly disabled, as this would
#   prevent the capture of critical mailbox activities for security investigations.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.1.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_1_1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

status_for(true) := "passed"
status_for(false) := "failed"

evidence_complete if {
    is_boolean(input.audit_disabled)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine AuditDisabled status",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

result := output if {
    evidence_complete
    audit_disabled := input.audit_disabled

    # Compliant when AuditDisabled is False (auditing is enabled)
    compliant := audit_disabled == false

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(audit_disabled),
        "affected_resources": generate_affected_resources(compliant),
        "details": {"audit_disabled": audit_disabled},
    }
}

generate_message(audit_disabled) := msg if {
    audit_disabled == false
    msg := "Organization-wide mailbox auditing is enabled (AuditDisabled = False)"
}

generate_message(audit_disabled) := msg if {
    audit_disabled == true
    msg := "Organization-wide mailbox auditing is disabled (AuditDisabled = True)"
}

generate_affected_resources(true) := []
generate_affected_resources(false) := ["Organization mailbox auditing is disabled"]
