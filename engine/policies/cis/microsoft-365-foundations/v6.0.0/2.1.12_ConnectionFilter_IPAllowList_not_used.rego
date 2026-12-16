# METADATA
# title: Ensure the connection filter IP allow list is not used
# description: |
#   In Microsoft 365 organizations with Exchange Online mailboxes or standalone
#   Exchange Online Protection organizations without Exchange Online mailboxes
#   connection filtering and the default connection filter policy identify good or
#   bad source email servers by IP addresses. The key components of the default connection
#   filter policy are IP Allow List, IP Block List and Safe list.
#   The recommended state is IP Allow List empty or undefined.
#  
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.12
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_12

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

# Required IPAllowList setting
required_fields := {
    "IPAllowList": []
}

# Read the default policy directly. The collector's ip_allow_list falls back
# to [] when there's no default policy, which would hide missing data.
default_policy := object.get(input, "default_policy", null) if is_object(input) else := null

# null or [] is empty, and a list with a non-blank string has entries. The
# collector returns ConvertTo-Json output, which writes an empty collection
# as [] (the "{}" in the CIS audit text is how Format-List displays it), so
# {} or any other value can't be judged.
list_empty(value) if value == null

list_empty(value) if value == []

# One non-blank string is a known entry, which fails the control whatever
# the other members are.
list_has_entries(value) if {
    is_array(value)
    some item in value
    is_string(item)
    trim_space(item) != ""
}

evidence_complete if {
    is_object(default_policy)
    "IPAllowList" in object.keys(default_policy)
    list_empty(default_policy.IPAllowList)
}

evidence_complete if {
    is_object(default_policy)
    list_has_entries(default_policy.IPAllowList)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine the IPAllowList status because the default connection filter policy was missing",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

ip_allow_list := default_policy.IPAllowList

ip_allow_list_is_empty := true if list_empty(ip_allow_list) else := false

result := output if {
    evidence_complete
    compliant := ip_allow_list_is_empty == true

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(ip_allow_list_is_empty),
        "affected_resources": generate_affected_resources(ip_allow_list_is_empty),
        "details": {
            "IPAllowList": ip_allow_list
        }
    }
}

generate_message(true) := "IPAllowList is empty or {} in Exchange Online Hosted Connection Filter"
generate_message(false) := "IPAllowList is not empty or is not {} in Exchange Online Hosted Connection Filter"

generate_affected_resources(true) := []
generate_affected_resources(false) := ["HostedConnectionFilterPolicy"]
