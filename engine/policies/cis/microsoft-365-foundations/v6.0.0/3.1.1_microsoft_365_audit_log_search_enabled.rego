# METADATA
# title: Ensure Microsoft 365 audit log search is Enabled
# description: |
#   Microsoft 365 audit log search should be enabled to record user and
#   administrator activities across the organization. This supports
#   security monitoring, investigations, and compliance auditing.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-3.1.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Compliance
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_3_1_1

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

enabled := object.get(input, "unified_audit_log_ingestion_enabled", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(enabled)

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine Microsoft 365 audit log search status",
    "affected_resources": [],
    "details": {"unified_audit_log_ingestion_enabled": enabled},
} if {
    not evidence_complete
}

result := {
    "status": "passed",
    "reason": null,
    "message": "Microsoft 365 audit log search is enabled (UnifiedAuditLogIngestionEnabled is True)",
    "affected_resources": [],
    "details": {"unified_audit_log_ingestion_enabled": true},
} if {
    enabled == true
}

result := {
    "status": "failed",
    "reason": null,
    "message": "Microsoft 365 audit log search is disabled (UnifiedAuditLogIngestionEnabled is False)",
    "affected_resources": ["Microsoft 365 unified audit log ingestion is disabled"],
    "details": {"unified_audit_log_ingestion_enabled": false},
} if {
    enabled == false
}
