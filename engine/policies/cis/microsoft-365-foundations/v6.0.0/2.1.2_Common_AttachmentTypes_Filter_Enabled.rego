# METADATA
# title: Ensure the Common Attachment Types Filter is enabled
# description: |
#   Common Attachment Types Filter lets a user block known and
#   custom malicious file types from being attached to emails
#
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_2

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

enable_file_filter := object.get(
	input,
	"enable_file_filter",
	object.get(default_policy, "EnableFileFilter", null),
)

# Runs first. The setting must come back as a real true/false value, with no collector error.
evidence_complete if {
	is_object(input)
	not evidence_error
	is_boolean(enable_file_filter)
}

# A nested collector error invalidates a partial response as well as a top-level error.
evidence_error if {
	some path, value
	walk(input, [path, value])
	count(path) > 0
	path[count(path) - 1] in {"collector_error", "error"}
	value != null
}

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": "Unable to determine the 'Enable the common attachments filter' status.",
	"affected_resources": [],
	"details": {"enable_file_filter": enable_file_filter},
} if {
	not evidence_complete
}

result := {
	"status": "passed",
	"reason": null,
	"message": "The 'Enable the common attachments filter' is On.",
	"affected_resources": [],
	"details": {"enable_file_filter": true},
} if {
	evidence_complete
	enable_file_filter == true
}

result := {
	"status": "failed",
	"reason": null,
	"message": "The 'Enable the common attachments filter' is Off.",
	"affected_resources": ["Common attachments filter is disabled"],
	"details": {"enable_file_filter": false},
} if {
	evidence_complete
	enable_file_filter == false
}
