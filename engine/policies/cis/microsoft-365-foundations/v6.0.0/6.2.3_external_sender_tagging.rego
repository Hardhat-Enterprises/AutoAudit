# METADATA
# title: Ensure email from external senders is identified
# description: |
#   External sender identification helps users identify potentially malicious
#   emails from outside the organization. This setting adds visual indicators
#   to emails received from external sources.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.2.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_2_3

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

enabled := input.enabled if is_boolean(input.enabled)

allow_list := input.external_in_outlook_settings.AllowList if is_array(input.external_in_outlook_settings.AllowList)

default allow_list_count := 0
allow_list_count := count(allow_list)

evidence_complete if enabled == false

evidence_complete if {
    enabled == true
    is_array(allow_list)
}

details := {
            "external_tagging_enabled": enabled,
            "allow_list_count": allow_list_count,
            "allow_list": object.get(object.get(input, "external_in_outlook_settings", {}), "AllowList", null),
}

# 1. evidence_unavailable - not enough evidence to decide
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine external tagging configuration (enabled is not a Boolean, or is true and AllowList is not a list)",
	"details": {},
} if {
	not evidence_complete
}

# 2. Pass - enabled with no exceptions
result := {
	"status": "passed",
	"reason": null,
	"message": "External sender tagging is enabled with no exceptions",
	"details": details,
} if {
	evidence_complete
	enabled
	allow_list_count == 0
}

# 3. Fail - explicitly disabled
result := {
	"status": "failed",
	"reason": null,
	"message": "External sender tagging is disabled",
	"details": details,
} if {
	evidence_complete
	enabled == false
}

# 4. needs_review - enabled, but with exceptions. CIS accepts exclusions only if documented, which the engine can't verify.
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf("External sender tagging is enabled with %d exception(s)", [allow_list_count]),
	"details": details,
} if {
	evidence_complete
	enabled
	allow_list_count > 0
}
