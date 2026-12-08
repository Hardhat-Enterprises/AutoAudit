# METADATA
# title: Essential Eight - Operating system patches applied within required timeframe
# description: |
#   Checks whether Intune Windows Update for Business configuration profiles
#   enforce installation of quality updates within the Essential Eight ML1
#   timeframe of two weeks.
#   Every update ring is checked. One ring that fails is enough to fail; a
#   ring with missing or malformed settings that doesn't already fail makes
#   the result evidence unavailable.
#   Every ring must set a quality-update deadline (0 or more days; 0 installs
#   immediately), which forces installation and the restart whatever the
#   automatic update mode. Deferral, deadline and grace period are summed to
#   give the maximum days before an update is active. A ring with no deadline
#   fails, since nothing enforces installation.
#   Research reference: 26T2-SEC-KS-001
# related_resources:
# - ref: https://www.cyber.gov.au/resources-business-and-government/essential-cyber-security/essential-eight
#   description: ASD Essential Eight Maturity Model
# custom:
#   control_id: E8-POS-1.1
#   framework: essential-eight
#   benchmark: asd-essential-eight
#   version: v2025
#   severity: high
#   service: Intune
#   maturity_level: ML1
#   requires_permissions:
#   - DeviceManagementConfiguration.Read.All

package essential_eight.asd_essential_eight.v2025.control_e8_pos_1_1

import rego.v1

MAX_DAYS_TO_ACTIVE := 14

default result := {
	"status": null,
	"reason": null,
	"message": "Unable to evaluate this control",
	"details": {},
}

rings := input.rings if {
	is_object(input)
	is_array(input.rings)
}

profiles_found := object.get(input, "profiles_found", null) if is_object(input) else := null

# Descriptive only, so it's optional.
ring_name(r) := r.profile_name if {
	is_string(r.profile_name)
	trim_space(r.profile_name) != ""
} else := "unnamed profile"

# A day setting is known only when it's a non-negative whole number. A wrong
# type or a fraction is treated as missing, never compared.
day_value(r, field) := value if {
	is_object(r)
	value := object.get(r, field, null)
	is_number(value)
	value >= 0
	floor(value) == value
}

# A configured deadline (0 installs immediately) forces installation and the
# restart whatever the update mode.
deadline_set(r) if day_value(r, "quality_updates_deadline_days")

# Graph returns null when no deadline is configured. A deadline of the wrong
# type is neither set nor absent, so it can't be judged.
deadline_absent(r) if {
	is_object(r)
	object.get(r, "quality_updates_deadline_days", null) == null
}

# With a deadline, an update is active after deferral + deadline + grace days.
days_to_active(r) := (deferral + deadline) + grace if {
	deadline_set(r)
	deferral := day_value(r, "quality_updates_deferral_days")
	deadline := day_value(r, "quality_updates_deadline_days")
	grace := day_value(r, "deadline_grace_period_days")
}

# The known settings already add up to at least this many days.
known_days(r, field) := value if {
	value := day_value(r, field)
} else := 0

days_floor(r) := (known_days(r, "quality_updates_deferral_days") + known_days(r, "quality_updates_deadline_days")) + known_days(r, "deadline_grace_period_days")

# Why a ring fails, from what is known about it, whatever its other settings
# turn out to be. Undefined if nothing known makes it fail.
failure_reason(r) := "quality updates are paused" if {
	r.quality_updates_paused == true
} else := "sets no quality-update deadline, so installation isn't enforced" if {
	deadline_absent(r)
} else := sprintf("allows at least %d days before updates are active, exceeding the Essential Eight maximum of %d", [days_floor(r), MAX_DAYS_TO_ACTIVE]) if {
	days_floor(r) > MAX_DAYS_TO_ACTIVE
}

# The collector keeps rows whose @odata.type is empty or not a string. Such a
# row might be an update ring, so it can neither pass nor fail on its own.
classified(r) if {
	is_object(r)
	is_string(r.profile_type)
	lower(r.profile_type) == "#microsoft.graph.windowsupdateforbusinessconfiguration"
}

ring_failed(r) if {
	classified(r)
	failure_reason(r)
}

ring_passed(r) if {
	classified(r)
	r.quality_updates_paused == false
	days_to_active(r) <= MAX_DAYS_TO_ACTIVE
}

failed_rings := [r | some r in rings; ring_failed(r)]

unverified_rings := [r | some r in rings; not ring_failed(r); not ring_passed(r)]

no_profiles if count(rings) == 0

# One ring that fails is enough to decide.
evidence_complete if {
	count(rings) > 0
	count(failed_rings) > 0
}

# Otherwise every ring has to be verified.
evidence_complete if {
	count(rings) > 0
	count(unverified_rings) == 0
}

unavailable_message := "No Windows Update for Business profile detected - tenant may be managed by Windows Autopatch, manual verification required" if {
	no_profiles
} else := sprintf(
	"Unable to verify update ring(s) because settings were missing or malformed: %s",
	[concat(", ", [ring_name(r) | some r in unverified_rings])],
) if {
	count(unverified_rings) > 0
} else := "Unable to evaluate operating system patching: no update configuration data available"

result := {
	"status": "indeterminate",
	"reason": "evidence_unavailable",
	"message": unavailable_message,
	"details": {
		"evidence_available": false,
		"profiles_found": profiles_found,
		"unverified_rings": [ring_name(r) | some r in unverified_rings],
	},
} if {
	not evidence_complete
}

ring_status(r) := "failed" if ring_failed(r) else := "passed" if ring_passed(r) else := "unverified"

ring_days(r) := days if {
	days := days_to_active(r)
} else := null

ring_failure(r) := reason if {
	reason := failure_reason(r)
} else := null

ring_summaries := [{
	"profile_name": ring_name(r),
	"status": ring_status(r),
	"days_to_active": ring_days(r),
	"failure_reason": ring_failure(r),
} |
	some r in rings
]

result := {
	"status": "failed",
	"reason": null,
	"message": sprintf(
		"%d of %d update ring(s) do not apply operating system patches within the required timeframe: %s",
		[count(failed_rings), count(rings), concat("; ", [sprintf("'%s' %s", [ring_name(r), failure_reason(r)]) | some r in failed_rings])],
	),
	"details": {
		"profiles_found": profiles_found,
		"threshold": MAX_DAYS_TO_ACTIVE,
		"rings": ring_summaries,
	},
} if {
	evidence_complete
	count(failed_rings) > 0
}

result := {
	"status": "passed",
	"reason": null,
	"message": sprintf(
		"Operating system updates are enforced within %d days on all %d update ring(s)",
		[max([days_to_active(r) | some r in rings]), count(rings)],
	),
	"details": {
		"profiles_found": profiles_found,
		"threshold": MAX_DAYS_TO_ACTIVE,
		"rings": ring_summaries,
	},
} if {
	evidence_complete
	count(failed_rings) == 0
}
