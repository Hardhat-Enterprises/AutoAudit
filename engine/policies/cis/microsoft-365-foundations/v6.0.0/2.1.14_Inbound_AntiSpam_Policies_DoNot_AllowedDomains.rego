# METADATA
# title: Ensure inbound anti-spam policies do not contain allowed domains
# description: |
#   Anti-spam protection is a feature of Exchange Online that utilizes policies
#   to help to reduce the amount of junk email bulk and phishing emails a mailbox receives.
#   These policies contain lists to allow or block specific senders or domains.
#    • The allowed senders list
#    • The allowed domains list
#    • The blocked senders list
#    • The blocked domains list
#   The recommended state is: Do not define any Allowed domains
#   Every inbound anti-spam policy is checked, not only the default: each must
#   pass. Any policy with an allowed domain fails the control; it passes only
#   when every policy's AllowedSenderDomains is known to be empty or null.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.14
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_14

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

# Every inbound anti-spam policy, as Get-HostedContentFilterPolicy returns
# them. The collector's default_policy and allowed_sender_domains only cover
# the default policy.
policies := object.get(input, "content_filter_policies", null) if is_object(input) else := null

# null or [] is empty, and a list with a non-blank string has entries. The
# collector returns ConvertTo-Json output, which writes an empty collection
# as [], so {} or any other value can't be judged.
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

policy_clean(p) if {
    is_object(p)
    "AllowedSenderDomains" in object.keys(p)
    list_empty(p.AllowedSenderDomains)
}

policy_allows_domains(p) if {
    is_object(p)
    list_has_entries(p.AllowedSenderDomains)
}

failing_policies := [p |
    is_array(policies)
    some p in policies
    policy_allows_domains(p)
]

# Every policy is known to be clean.
evidence_complete if {
    is_array(policies)
    count(policies) > 0
    every p in policies {
        policy_clean(p)
    }
}

# Or one policy already allows a domain.
evidence_complete if count(failing_policies) > 0

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine the AllowedSenderDomains status because inbound anti-spam policy data was missing",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

policy_name(p) := p.Name if {
    is_string(p.Name)
    trim_space(p.Name) != ""
} else := p.Identity if {
    is_string(p.Identity)
    trim_space(p.Identity) != ""
} else := "unnamed policy"

failing_names := [policy_name(p) | some p in failing_policies]

result := output if {
    evidence_complete
    compliant := count(failing_policies) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(compliant),
        "affected_resources": failing_names,
        "details": {
            "total_policies": count(policies),
            "policies_with_allowed_domains": [{"name": policy_name(p), "AllowedSenderDomains": p.AllowedSenderDomains} | some p in failing_policies],
        },
    }
}

generate_message(true) := "No inbound anti-spam policy defines allowed sender domains"

generate_message(false) := sprintf("%d inbound anti-spam policy(ies) define allowed sender domains: %s", [count(failing_policies), concat(", ", failing_names)])
