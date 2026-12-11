# METADATA
# title: Essential Eight - Application Control deployed and enforced on workstations
# description: |
#   Checks whether an Intune application control policy is deployed to workstations
#   and configured to enforce rather than audit, as required by the Essential Eight
#   Application Control mitigation strategy at ML1.
#   Reads either the legacy Application control profile (appLockerApplicationControl)
#   or a modern App Control for Business policy. Evaluates the weakest policy: a
#   narrowly scoped, audit-only or reputation-only policy undermines the control
#   even where stronger policies exist.
#   An assignment record alone is not treated as deployment. Only a tenant-wide
#   assignment without exclusions establishes coverage; a group-scoped or excluded
#   assignment returns indeterminate (needs_review), since confirming which
#   workstations are reached requires device inventory rather than policy
#   configuration. No policy found, or an enforcement state or assignment scope
#   that cannot be interpreted, returns indeterminate (evidence_unavailable).
#   Coverage of the seven ML1 executable categories and of user profile and
#   temporary folder paths is likewise not derivable from Graph configuration and
#   is tracked separately as E8-AC-1.2 and E8-AC-1.3.
#   Research reference: 26T2-SEC-KHS-001, 26T2-SEC-TD-001
# related_resources:
# - ref: https://www.cyber.gov.au/resources-business-and-government/essential-cyber-security/essential-eight
#   description: ASD Essential Eight Maturity Model
# - ref: https://learn.microsoft.com/en-us/intune/device-configuration/endpoint-security/manage-app-control
#   description: Manage approved apps with App Control for Business in Microsoft Intune
# custom:
#   control_id: E8-AC-1.1
#   framework: essential-eight
#   benchmark: asd-essential-eight
#   version: v2025
#   severity: high
#   service: Intune
#   maturity_level: ML1
#   requires_permissions:
#   - DeviceManagementConfiguration.Read.All

package essential_eight.asd_essential_eight.v2025.control_e8_ac_1_1

import rego.v1

ENFORCING_STATES := {"enforced"}

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

policy_name := object.get(input, "weakest_policy_name", "unknown")

# Undefined unless these are real values the collector could interpret
enforcement_state := input.configured_enforcement_state if is_string(input.configured_enforcement_state)

assignment_scope := input.assignment_scope if is_string(input.assignment_scope)

default enforced := false

enforced if ENFORCING_STATES[enforcement_state]

# The policy count must be above 0, and the enforcement state and assignment scope must be known
evidence_complete if {
	is_number(input.policies_found)
	input.policies_found > 0
	enforcement_state != "unknown"
	assignment_scope != "unknown"
	is_boolean(input.has_exclusions)
}

# The Essential Eight requires execution to be limited to an organisation
# approved set. Trusting applications on reputation alone, via the Microsoft
# Intelligent Security Graph, is not an organisation approved set.
default reputation_only_trust := false

reputation_only_trust if {
	input.trust_reputation == true
	input.trust_managed_installer == false
}

# Reasons the control can definitely fail
failure_reasons := array.concat(
	array.concat(
		[sprintf("Policy '%s' exists but is not assigned to any group or device, so it is not deployed", [policy_name]) |
			input.policies_found > 0
			assignment_scope == "none"
		],
		[sprintf("Policy '%s' is not enforced (state: %s) - applications are permitted to run", [policy_name, enforcement_state]) |
			input.policies_found > 0
			not enforced
		],
	),
	[sprintf("Policy '%s' trusts applications on reputation alone, which is not an organisation approved set", [policy_name]) |
		input.policies_found > 0
		enforced
		reputation_only_trust
	],
)

# Only a tenant-wide assignment demonstrates that the workstations in scope
# receive the policy. Group targeting and exclusions both reduce coverage to a
# subset that cannot be measured from configuration alone.
default deployment_confirmed := false

deployment_confirmed if {
	input.assignment_scope == "all_devices"
	input.has_exclusions == false
}

details := {
	"policies_found": object.get(input, "policies_found", null),
	"weakest_policy_name": object.get(input, "weakest_policy_name", null),
	"graph_source_type": object.get(input, "graph_source_type", null),
	"graph_policy_id": object.get(input, "graph_policy_id", null),
	"configured_enforcement_state": object.get(input, "configured_enforcement_state", null),
	"trust_reputation": object.get(input, "trust_reputation", null),
	"trust_managed_installer": object.get(input, "trust_managed_installer", null),
	"assignment_scope": object.get(input, "assignment_scope", null),
	"has_exclusions": object.get(input, "has_exclusions", null),
	"deployment_confirmed": deployment_confirmed,
	"effective_device_state_verified": object.get(input, "effective_device_state_verified", null),
	"reputation_only_trust": reputation_only_trust,
}

# 1. evidence_unavailable - no policy found, or the enforcement state or assignment scope can't be interpreted
result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine application control status (no Intune application control policy found, or the enforcement state or assignment scope is unknown); application control may be enforced by another mechanism, manual verification required",
	"details": details,
} if {
	not evidence_complete
}

# 2. pass - enforced, assigned tenant-wide with no exclusions, and not reputation-only
result := {
	"status": "passed",
	"reason": null,
	"message": sprintf("Application control is enforced by policy '%s', assigned tenant-wide", [policy_name]),
	"details": details,
} if {
	evidence_complete
	input.policies_found > 0
	count(failure_reasons) == 0
	enforced
	deployment_confirmed
}

# 3. fail - not deployed, not enforced, or trusts on reputation alone
result := {
	"status": "failed",
	"reason": null,
	"message": concat("; ", failure_reasons),
	"details": details,
} if {
	evidence_complete
	input.policies_found > 0
	count(failure_reasons) > 0
}

# 4. needs_review - enforced, but only group-scoped or with exclusions, so which workstations are covered can't be established automatically
result := {
	"status": "indeterminate",
	"reason": "needs_review",
	"message": sprintf("Policy '%s' is enforced but assigned with scope '%s' (exclusions: %v), so coverage of the required workstations cannot be established from configuration - manual verification required", [policy_name, assignment_scope, input.has_exclusions]),
	"details": details,
} if {
	evidence_complete
	input.policies_found > 0
	count(failure_reasons) == 0
	enforced
	not deployment_confirmed
}
