# METADATA
# title: Ensure DMARC Records for all Exchange Online domains are published
# description: |
#   DMARC, or Domain-based Message Authentication, Reporting, and Conformance, 
#   assists recipient mail systems in determining the appropriate action to take when 
#   messages from a domain fail to meet SPF or DKIM authentication criteria.
#   Every domain needs a DMARC record (first tag v=DMARC1, only once) with
#   p=quarantine or p=reject, pct absent or exactly 100, and non-empty rua=
#   and ruf= report addresses. A record that misses any of these fails.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.10
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_10

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

input_domains := object.get(input, "domains", []) if is_object(input) else := []

# DNS answers that mean the domain has no DMARC record that applies, rather
# than a failed lookup. More than one record means none applies (RFC 7489
# 6.6.3).
no_dmarc_errors := {"DMARC record not found", "No DMARC TXT record", "Multiple DMARC records"}

# The collector always sends dmarc_record and dmarc_error, each a string or null.
string_or_null(value) if value == null

string_or_null(value) if is_string(value)

domain_named(domain) if {
    is_object(domain)
    is_string(domain.domain)
    trim_space(domain.domain) != ""
}

well_formed(domain) if {
    domain_named(domain)
    "dmarc_record" in object.keys(domain)
    "dmarc_error" in object.keys(domain)
    string_or_null(domain.dmarc_record)
    string_or_null(domain.dmarc_error)
}

# We know the domain's DMARC state: a record came back, the lookup found no
# record, or neither a record nor an error was set (fails as no record).
dmarc_known(domain) if {
    well_formed(domain)
    is_string(domain.dmarc_record)
}

# A record that came back and is invalid fails whatever dmarc_error says.
dmarc_known(domain) if {
    domain_named(domain)
    is_string(domain.dmarc_record)
    not dmarc_record_published(domain)
}

dmarc_known(domain) if {
    well_formed(domain)
    domain.dmarc_record == null
    domain.dmarc_error == null
}

dmarc_known(domain) if {
    well_formed(domain)
    domain.dmarc_error in no_dmarc_errors
}

# Every domain's DMARC state is known.
evidence_complete if {
    is_array(input.domains)
    count(input.domains) > 0
    every d in input.domains {
        dmarc_known(d)
    }
}

# Or one domain in the list already fails.
evidence_complete if {
    is_array(input.domains)
    some d in input.domains
    dmarc_known(d)
    not dmarc_record_published(d)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to check DMARC records because domain or DNS lookup data was missing",
    "details": {
        "evidence_available": false,
        "unverified_domains": [d.domain | some d in input_domains; not dmarc_known(d)],
    },
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

result := output if {
    evidence_complete
    domains := input.domains

    # Collect domains known to have a missing or non-enforcing DMARC record
    dmarc_issues := [d | d := domains[_]; dmarc_known(d); not dmarc_record_published(d)]

    compliant := count(dmarc_issues) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(compliant, dmarc_issues),
        "affected_resources": generate_affected_resources(compliant, dmarc_issues),
        "details": {
            "total_domains": count(domains),
            "non_compliant_domains_count": count(dmarc_issues),
            "non_compliant_domains": dmarc_issues
        }
    }
}

# Tags are split on ";" and then on the first "=", with spaces and tabs
# trimmed from the name and value, so "p = reject" is the p tag. Only ASCII
# space and tab are trimmed (RFC 7489 WSP), as the collector does, so
# Unicode spaces such as U+00A0 stay part of the tag. Names are matched in
# any case; values keep their case.
trim_wsp(s) := trim(s, " \t")

dmarc_tags(record) := [{"name": lower(trim_wsp(parts[0])), "value": trim_wsp(parts[1])} |
    some tag in split(record, ";")
    contains(tag, "=")
    parts := split_first(tag, "=")
]

split_first(s, sep) := [substring(s, 0, i), substring(s, i + count(sep), -1)] if {
    i := indexof(s, sep)
}

tag_values(tags, name) := [tag.value | some tag in tags; tag.name == name]

# The tag appears exactly once, with a non-empty value. A repeated tag makes
# the record ambiguous, so it doesn't count.
single_value(tags, name) := values[0] if {
    values := tag_values(tags, name)
    count(values) == 1
    values[0] != ""
}

# pct defaults to 100 when absent.
full_percentage(tags) if count(tag_values(tags, "pct")) == 0

full_percentage(tags) if single_value(tags, "pct") == "100"

dmarc_record_published(domain) if {
    is_string(domain.dmarc_record)
    tags := dmarc_tags(domain.dmarc_record)

    # RFC 7489 6.4: the record's first segment is the version tag, with the
    # value exactly "DMARC1", and no other version tag follows.
    version := split_first(split(domain.dmarc_record, ";")[0], "=")
    lower(trim_wsp(version[0])) == "v"
    trim_wsp(version[1]) == "DMARC1"
    count(tag_values(tags, "v")) == 1
    lower(single_value(tags, "p")) in {"quarantine", "reject"}
    full_percentage(tags)
    single_value(tags, "rua")
    single_value(tags, "ruf")
}

generate_message(true, _) := "All Exchange domains have DMARC records published."
generate_message(false, dmarc_issues) := sprintf(
    "%d domain(s) do not meet DMARC requirements (missing record, p not quarantine or reject, pct below 100, or no rua or ruf address)",
    [count(dmarc_issues)]
)

generate_affected_resources(true, _) := []
generate_affected_resources(false, dmarc_issues) := [d.domain | d := dmarc_issues[_]]
