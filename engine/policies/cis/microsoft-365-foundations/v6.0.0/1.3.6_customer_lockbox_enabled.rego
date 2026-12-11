package cis.microsoft_365_foundations.v6_0_0.control_1_3_6

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

lockbox := object.get(input, "customer_lockbox_enabled", null)

# Runs first. The setting must come back as a real true/false value.
evidence_complete if is_boolean(lockbox)

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to verify Customer Lockbox status",
    "details": {"customer_lockbox_enabled": lockbox},
} if {
    not evidence_complete
}

result := {
    "status": "passed",
    "reason": null,
    "message": "Customer Lockbox is enabled",
    "details": {"customer_lockbox_enabled": true},
} if {
    lockbox == true
}

result := {
    "status": "failed",
    "reason": null,
    "message": "Customer Lockbox is not enabled",
    "details": {"customer_lockbox_enabled": false},
} if {
    lockbox == false
}
