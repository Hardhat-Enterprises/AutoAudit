# METADATA
# title: Ensure 'External sharing' of calendars is not available
# description: |
#   External calendar sharing policies should not be enabled. Enabled policies
#   that define external domains allow free/busy details to be shared outside
#   the organization. The Default Sharing Policy must also be disabled.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-1.3.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_1_3_3

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

# Runs first. The list of sharing policies must be present to assess anything.
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine external calendar sharing configuration: sharing policy evidence is missing",
	"affected_resources": [],
	"details": {},
} if {
	not policies_present
}

# The list of policies that define external sharing domains must be present.
policies_present if is_array(input.policies_allowing_external)

policies_allowing_external := input.policies_allowing_external if policies_present

enabled_external_policies := [p |
	some p in policies_allowing_external
	p.enabled == true
]

# CIS 1.3.3 audits the Default Sharing Policy's Enabled flag directly and
# requires it to be false. The collector only adds a policy to
# policies_allowing_external when it defines domains, so an enabled Default
# Sharing Policy with no domains must still be caught here.
default_policy_known if {
	is_object(input.default_policy)
	is_boolean(object.get(input.default_policy, "Enabled", null))
}

default_policy_enabled if {
	default_policy_known
	input.default_policy.Enabled == true
}

default_policy_status := "enabled" if default_policy_enabled

default_policy_status := "disabled" if {
	default_policy_known
	not default_policy_enabled
}

default_policy_status := "unknown" if not default_policy_known

default_policy_names := [input.default_policy.Name | default_policy_enabled]

violations := array.concat(
	[p.name | some p in enabled_external_policies],
	default_policy_names,
)

details := {
	"policies_allowing_external": policies_allowing_external,
	"enabled_external_policies": enabled_external_policies,
	"default_policy_enabled": default_policy_enabled_flag,
	"default_policy_status": default_policy_status,
} if policies_present

default default_policy_enabled_flag := false

default_policy_enabled_flag if default_policy_enabled

# A known failure takes priority over missing evidence: an enabled external
# sharing policy fails the control even if the Default Sharing Policy could
# not be read.
result := {
	"status": "failed",
	"reason": null,
	"message": sprintf("%d sharing policy(ies) allow external calendar sharing", [count(enabled_external_policies)]),
	"affected_resources": violations,
	"details": details,
} if {
	policies_present
	count(enabled_external_policies) > 0
}

result := {
	"status": "failed",
	"reason": null,
	"message": "The Default Sharing Policy is enabled; the CIS benchmark requires it to be disabled",
	"affected_resources": violations,
	"details": details,
} if {
	policies_present
	count(enabled_external_policies) == 0
	default_policy_enabled
}

# No known failure, but the Default Sharing Policy could not be checked.
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine the Default Sharing Policy configuration",
	"affected_resources": [],
	"details": details,
} if {
	policies_present
	count(enabled_external_policies) == 0
	not default_policy_known
}

result := {
	"status": "passed",
	"reason": null,
	"message": "No sharing policies allow external calendar sharing and the Default Sharing Policy is disabled",
	"affected_resources": [],
	"details": details,
} if {
	policies_present
	count(enabled_external_policies) == 0
	default_policy_status == "disabled"
}
