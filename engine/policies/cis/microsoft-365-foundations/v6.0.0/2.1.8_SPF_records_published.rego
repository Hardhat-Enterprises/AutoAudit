# METADATA
# title: Ensure that SPF records are published for all Exchange Domains
# description: |
#   A corresponding Sender Policy Framework (SPF) record
#   should be created for each domain that will be configured in Exchange.
#  
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.8
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_8

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

input_domains := object.get(input, "domains", []) if is_object(input) else := []

# DNS answers that mean the domain has no valid SPF record, rather than a
# failed lookup. More than one SPF record is a permerror (RFC 7208 4.5).
no_spf_errors :={"Domain not found", "No TXT records", "Multiple SPF records"}

# The collector always sends spf_record and spf_error, each a string or null.
string_or_null(value) if value == null

string_or_null(value) if is_string(value)

well_formed(domain) if {
    is_object(domain)
    is_string(domain.domain)
    trim_space(domain.domain) != ""
    "spf_record" in object.keys(domain)
    "spf_error" in object.keys(domain)
    string_or_null(domain.spf_record)
    string_or_null(domain.spf_error)
}

# We know the domain's SPF state: a record came back, the lookup found no
# record, or neither a record nor an error was set (fails as no record).
spf_known(domain) if {
    well_formed(domain)
    is_string(domain.spf_record)
}

spf_known(domain) if {
    well_formed(domain)
    domain.spf_record == null
    domain.spf_error == null
}

spf_known(domain) if {
    well_formed(domain)
    domain.spf_error in no_spf_errors
}

# Every domain's SPF state is known.
evidence_complete if {
    is_array(input.domains)
    count(input.domains) > 0
    every d in input.domains {
        spf_known(d)
    }
}

# Or one domain in the list already fails.
evidence_complete if {
    is_array(input.domains)
    some d in input.domains
    spf_known(d)
    not spf_record_published(d)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to check SPF records because domain or DNS lookup data was missing",
    "details": {
        "evidence_available": false,
        "unverified_domains": [d.domain | some d in input_domains; not spf_known(d)],
    },
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

result := output if {
    evidence_complete
    domains := input.domains

    # Collect domains known to have a missing or invalid SPF record
    spf_issues := [d | d := domains[_]; spf_known(d); not spf_record_published(d)]

    compliant := count(spf_issues) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(compliant, spf_issues),
        "affected_resources": generate_affected_resources(compliant, spf_issues),
        "details": {
            "total_domains": count(domains),
            "non_compliant_domains_count": count(spf_issues),
            "non_compliant_domains": spf_issues
        }
    }
}

# RFC 7208 4.5: the record starts with v=spf1 (any ASCII case) followed by an
# ASCII space or the end, so v=spf10, v=ſpf1 or a tab after the tag doesn't
# count. Case is spelled out because (?i) would also match non-ASCII letters.
# The collector selects records with the same rule.
spf_record_published(domain) if {
    is_string(domain.spf_record)
    regex.match(`^[vV]=[sS][pP][fF]1( |$)`, domain.spf_record)
}

generate_message(true, _) := "All Exchange domains have SPF records published."

generate_message(false, spf_issues) := sprintf(
    "%d domain(s) do not have a valid SPF record (v=spf1...) published",
    [count(spf_issues)]
)

generate_affected_resources(true, _) := []
generate_affected_resources(false, spf_issues) := [d.domain | d := spf_issues[_]]