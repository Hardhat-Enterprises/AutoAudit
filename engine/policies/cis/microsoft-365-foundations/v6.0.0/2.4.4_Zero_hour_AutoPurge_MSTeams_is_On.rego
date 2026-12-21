# METADATA
# title: Ensure Zero-hour auto purge for Microsoft Teams is on
# description: |
#  Zero-hour auto purge is a protection feature that retroactively detects
#  and neutralizes malware and high-confidence phishing. When ZAP for Teams protection
#  blocks a message, the message is blocked for everyone in the chat.
#  The initial block happens right after delivery, but ZAP occurs up to 48 hours after delivery.
#  
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.4.4
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_4_4

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

required_fields := {
    "ZeroHourAutoPurgeEnabled": true
}

# The collector's top-level zap_enabled is the evidence this policy reads.
zap_enabled := object.get(input, "zap_enabled", null) if is_object(input) else := null

evidence_complete if is_boolean(zap_enabled)

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine if Zero-hour auto purge is enabled for Microsoft Teams because the Teams protection policy was missing",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

zero_hour_auto_purge_enabled := true if {
    zap_enabled == true
}

zero_hour_auto_purge_enabled := false if {
    zap_enabled == false
}

result := output if {
    evidence_complete
    compliant := zero_hour_auto_purge_enabled == true

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(zero_hour_auto_purge_enabled),
        "affected_resources": generate_affected_resources(zero_hour_auto_purge_enabled),
        "details": {
            "ZeroHourAutoPurgeEnabled": zap_enabled
        }
    }
}

generate_message(true) := "Zero-hour auto purge is enabled for Microsoft Teams"
generate_message(false) := "Zero-hour auto purge is not enabled for Microsoft Teams"

generate_affected_resources(true) := []
generate_affected_resources(false) := ["TeamsProtectionPolicy"]
