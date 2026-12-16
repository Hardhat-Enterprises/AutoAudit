# METADATA
# title: Ensure that DKIM is enabled for all Exchange Online Domains
# description: |
#     DKIM is one of the trio of authentication methods (SPF, DKIM, and DMARC) that help
#     prevent attackers from sending messages that look like they come from your domain.
#     Every DKIM config must be enabled with Status "Valid". Enabled false or
#     any other known Status fails whatever the other field says, even on a
#     config with no Domain.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.9
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_9

import rego.v1

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

# Read the raw per-domain configs. The collector's domains_with_dkim_disabled
# list counts a config with no Enabled value as disabled, hiding missing data.
dkim_configs := object.get(input, "dkim_configs", []) if is_object(input) else := []

# A config fails when Enabled is false, or when it reports any Status other
# than "Valid" (DKIM only signs when the selector CNAMEs are in place),
# whatever the other field says, even when its domain can't be named. It
# passes only when it names its domain, Enabled is true and Status is "Valid".
config_named(c) if {
    is_object(c)
    is_string(c.Domain)
    trim_space(c.Domain) != ""
}

config_name(c) := c.Domain if config_named(c) else := "(unnamed config)"

config_disabled(c) if {
    is_object(c)
    c.Enabled == false
}

# A known Status that isn't "Valid" (e.g. "CnameMissing").
config_not_valid(c) if {
    is_object(c)
    is_string(c.Status)
    trim_space(c.Status) != ""
    c.Status != "Valid"
}

config_signing(c) if {
    config_named(c)
    c.Enabled == true
    c.Status == "Valid"
}

config_known(c) if config_disabled(c)

config_known(c) if config_not_valid(c)

config_known(c) if config_signing(c)

domains_with_dkim_enabled := [c.Domain | some c in dkim_configs; config_signing(c)]

domains_with_dkim_disabled := [config_name(c) | some c in dkim_configs; config_disabled(c)]

# Not disabled, but not signing either.
domains_with_dkim_not_valid := [config_name(c) | some c in dkim_configs; config_not_valid(c); not config_disabled(c)]

failing_domains := array.concat(domains_with_dkim_disabled, domains_with_dkim_not_valid)

# Every domain is known.
evidence_complete if {
    is_array(dkim_configs)
    count(dkim_configs) > 0
    every c in dkim_configs {
        config_known(c)
    }
}

# Or one domain in the list already fails.
evidence_complete if {
    is_array(dkim_configs)
    count(failing_domains) > 0
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine DKIM signing status because DKIM configuration data was missing",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

result := output if {
    evidence_complete
    dkim_enabled := count(failing_domains) == 0

    output := {
        "status": status_for(dkim_enabled),
        "reason": null,
        "message": generate_message(dkim_enabled),
        "affected_resources": generate_affected_resources(dkim_enabled),
        "details": {
            "dkim_signing_enabled": dkim_enabled,
            "domains_with_dkim_enabled": domains_with_dkim_enabled,
            "domains_with_dkim_disabled": domains_with_dkim_disabled,
            "domains_with_dkim_not_valid": domains_with_dkim_not_valid
        }
    }
}

generate_message(dkim_enabled) := msg if {
    dkim_enabled == true
    msg := "DKIM signing is enabled for Exchange Online domains"
}

generate_message(dkim_enabled) := msg if {
    dkim_enabled == false
    msg := "DKIM signing is disabled, or enabled without a Valid status, for one or more Exchange Online domains"
}

generate_affected_resources(true) := []
generate_affected_resources(false) := failing_domains
