# METADATA
# title: Ensure internal phishing protection for Forms is enabled
# description: |
#   Internal phishing protection helps prevent misuse of Microsoft Forms for
#   phishing within the organization. Enable internal phishing protection to
#   reduce the risk of credential harvesting and social engineering attacks.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.3.5
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Forms
#   requires_permissions:
#   - OrgSettings-Forms.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_1_3_5

import rego.v1

default result := {
  "status": null,
  "reason": null,
  "message": "Unable to evaluate this control",
  "details": {},
}

enabled := object.get(input, "internal_phishing_protection_enabled", null)

forms_details := {
  "internal_phishing_protection_enabled": enabled,
  "external_sharing_enabled": object.get(input, "external_sharing_enabled", null),
  "external_send_form_enabled": object.get(input, "external_send_form_enabled", null),
  "external_share_collaborating_enabled": object.get(input, "external_share_collaborating_enabled", null),
  "external_share_template_enabled": object.get(input, "external_share_template_enabled", null),
  "external_share_result_enabled": object.get(input, "external_share_result_enabled", null),
  "bing_search_enabled": object.get(input, "bing_search_enabled", null),
  "record_identity_by_default_enabled": object.get(input, "record_identity_by_default_enabled", null),
  "collector_error": object.get(input, "collector_error", null),
}

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(enabled)

result := {
  "status": "indeterminate",
  "reason": "evidence_unavailable",
  "message": "Unable to determine Microsoft Forms internal phishing protection setting",
  "affected_resources": [],
  "details": forms_details,
} if {
  not evidence_complete
}

result := {
  "status": "passed",
  "reason": null,
  "message": "Microsoft Forms internal phishing protection is enabled",
  "affected_resources": [],
  "details": forms_details,
} if {
  enabled == true
}

result := {
  "status": "failed",
  "reason": null,
  "message": "Microsoft Forms internal phishing protection is not enabled",
  "affected_resources": ["Microsoft Forms internal phishing protection is disabled"],
  "details": forms_details,
} if {
  enabled == false
}
