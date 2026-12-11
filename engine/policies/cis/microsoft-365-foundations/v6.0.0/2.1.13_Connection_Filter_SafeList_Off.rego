# METADATA
# title: Ensure the connection filter safe list is off
# description: |
#   In Microsoft 365 organizations with Exchange Online mailboxes or standalone
#   Exchange Online Protection organizations without Exchange Online mailboxes
#   connection filtering and the default connection filter policy identify good or bad
#   source email servers by IP addresses. The key components of the default connection
#   filter policy are IP Allow List, IP Block List and Safe list.
#   The safe list is a pre-configured allow list that is dynamically updated by Microsoft.
#   The recommended safe list state is: Off or False
#  
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.13
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_13

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

# The collector sends "default_policy": null when the cmdlet returns nothing.
# object.get() errors on null, so only read it when it's an object.
default_policy := p if {
    p := object.get(input, "default_policy", null)
    is_object(p)
} else := {}

enable_safe_list := object.get(
    input,
    "enable_safe_list",
    object.get(default_policy, "EnableSafeList", null),
)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(enable_safe_list)

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine the EnableSafeList status in Exchange Online Hosted Connection Filter",
    "affected_resources": [],
    "details": {"EnableSafeList": enable_safe_list},
} if {
    not evidence_complete
}

result := {
    "status": "passed",
    "reason": null,
    "message": "EnableSafeList is False for Exchange Online Hosted Connection Filter",
    "affected_resources": [],
    "details": {"EnableSafeList": false},
} if {
    enable_safe_list == false
}

result := {
    "status": "failed",
    "reason": null,
    "message": "EnableSafeList is not False for Exchange Online Hosted Connection Filter",
    "affected_resources": ["HostedConnectionFilterPolicy"],
    "details": {"EnableSafeList": true},
} if {
    enable_safe_list == true
}
