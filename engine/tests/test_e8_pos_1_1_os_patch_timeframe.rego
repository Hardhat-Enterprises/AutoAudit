package essential_eight.asd_essential_eight.v2025.test_e8_pos_1_1

import rego.v1

ring(name, deferral, deadline, grace, paused) := {
	"profile_type": "#microsoft.graph.windowsUpdateForBusinessConfiguration",
	"profile_name": name,
	"quality_updates_deferral_days": deferral,
	"quality_updates_deadline_days": deadline,
	"deadline_grace_period_days": grace,
	"quality_updates_paused": paused,
}

evaluate(rings) := result if {
	result := data.essential_eight.asd_essential_eight.v2025.control_e8_pos_1_1.result with input as {
		"profiles_found": count(rings),
		"rings": rings,
	}
}

test_compliant_slowest_ring_at_threshold if {
	result := evaluate([
		ring("Ring 1 - Pilot", 0, 2, 2, false),
		ring("Ring 3 - Critical Devices", 10, 2, 2, false),
	])
	result.status == "passed"
	result.details.rings[1].days_to_active == 14
}

test_non_compliant_timeframe_exceeded if {
	result := evaluate([ring("Ring 3 - Critical Devices", 11, 2, 2, false)])
	result.status == "failed"
	result.details.rings[0].days_to_active == 15
}

test_evidence_unavailable_no_profile_found if {
	result := data.essential_eight.asd_essential_eight.v2025.control_e8_pos_1_1.result with input as {"profiles_found": 0, "rings": []}
	result.status == "indeterminate"
	result.reason == "evidence_unavailable"

	# The Autopatch case must remain distinguishable from an ordinary failure:
	# absence of a profile is "verify manually", not "the tenant is non-compliant".
	result.message == "No Windows Update for Business profile detected - tenant may be managed by Windows Autopatch, manual verification required"
}

test_non_compliant_updates_paused if {
	result := evaluate([ring("Ring 1 - Pilot", 0, 2, 2, true)])
	result.status == "failed"
	contains(result.message, "paused")
}

# Nothing enforces installation without a deadline, however short the
# deferral.
test_non_compliant_without_deadline if {
	result := evaluate([ring("Ring 1 - Pilot", 0, null, null, false)])
	result.status == "failed"
	contains(result.message, "sets no quality-update deadline")
	result.details.rings[0].days_to_active == null
}

# A 0-day deadline means install immediately, which forces the restart.
test_compliant_zero_day_deadline if {
	result := evaluate([ring("Ring 2 - Standard", 7, 0, 0, false)])
	result.status == "passed"
	result.details.rings[0].days_to_active == 7
}

# A failing ring decides the result even when another ring can't be verified.
test_failing_ring_wins_over_unverified_ring if {
	result := evaluate([
		ring("Slow ring", 18, 2, 0, false),
		ring("No pause flag", 3, 2, 2, null),
	])
	result.status == "failed"
	result.details.rings[1].status == "unverified"
}
