# METADATA
# title: Ensure the 'Password expiration policy' is set to 'Set passwords to never expire (recommended)'
# description: |
#   Configure password policies to never expire. NIST and Microsoft recommend
#   this approach when MFA is enabled, as forced password rotation leads to
#   weaker passwords without providing security benefits.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.3.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: EntraID
#   requires_permissions:
#   - Domain.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_1_3_1

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

never_expires := 2147483647

# Runs first. At least one managed domain must come back, because this control
# only applies to domains whose passwords are managed in Microsoft 365.
evidence_complete if {
  is_array(input.domains)
  some d in input.domains
  d.is_managed == true
}

managed_domains := [d | some d in input.domains; d.is_managed == true] if evidence_complete

# Managed domains with a real validity value that isn't "never expires".
non_compliant := [d | some d in managed_domains; is_number(d.password_validity_days); d.password_validity_days != never_expires]

# Managed domains whose validity value didn't come back.
unknown_domains := [d | some d in managed_domains; not is_number(object.get(d, "password_validity_days", null))]

domain_details := {
  "total_managed_domains": count(managed_domains),
  "compliant_domains": count(managed_domains) - count(non_compliant) - count(unknown_domains),
  "non_compliant_domains": count(non_compliant),
  "unknown_domains": count(unknown_domains),
  "domains": [{"name": d.domain_name, "password_validity_days": object.get(d, "password_validity_days", null)} | some d in managed_domains],
} if evidence_complete

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to check password expiration because no managed domain data was returned",
  "affected_resources": [],
  "details": {"evidence_available": false},
} if {
  not evidence_complete
}

# A known failure wins, even if another domain's value is missing.
result := {
  "status": "failed",
  "reason": null,
  "message": sprintf("%d of %d managed domain(s) have password expiration enabled", [count(non_compliant), count(managed_domains)]),
  "affected_resources": [d.domain_name | some d in non_compliant],
  "details": domain_details,
} if {
  evidence_complete
  count(non_compliant) > 0
}

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": sprintf("Unable to check password expiration for %d managed domain(s)", [count(unknown_domains)]),
  "affected_resources": [d.domain_name | some d in unknown_domains],
  "details": domain_details,
} if {
  evidence_complete
  count(non_compliant) == 0
  count(unknown_domains) > 0
}

result := {
  "status": "passed",
  "reason": null,
  "message": sprintf("All %d managed domain(s) have password expiration disabled", [count(managed_domains)]),
  "affected_resources": [],
  "details": domain_details,
} if {
  evidence_complete
  count(non_compliant) == 0
  count(unknown_domains) == 0
}
