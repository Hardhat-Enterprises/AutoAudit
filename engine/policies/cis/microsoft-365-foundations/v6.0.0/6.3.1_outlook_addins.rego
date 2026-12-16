# METADATA
# title: Ensure users installing Outlook add-ins is not allowed
# description: |
#   User installation of Outlook add-ins should be restricted to prevent
#   potentially malicious add-ins from accessing mailbox data. Add-in
#   installation should be centrally managed by administrators.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.3.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_3_1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

status_for(true) := "passed"
status_for(false) := "failed"

evidence_complete if {
    is_array(input.role_assignment_policies)
    count(input.role_assignment_policies) > 0
    every policy in input.role_assignment_policies {
        is_array(policy.AssignedRoles)
    }
}

evidence_complete if {
    is_array(input.role_assignment_policies)
    count(policies_allowing_addins) > 0
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Role assignment policies or assigned roles are missing or invalid",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

result := output if {
    evidence_complete

    # Compliant when no policies allow add-in installation
    compliant := count(policies_allowing_addins) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(policies_allowing_addins),
        "affected_resources": [p.name | some p in policies_allowing_addins],
        "details": {
            "total_policies": count(input.role_assignment_policies),
            "policies_allowing_addins": count(policies_allowing_addins),
            "policy_details": policies_allowing_addins,
        },
    }
}

generate_message(policies_allowing_addins) := msg if {
    count(policies_allowing_addins) == 0
    msg := "No role assignment policies allow user add-in installation"
}

generate_message(policies_allowing_addins) := msg if {
    count(policies_allowing_addins) > 0
    msg := sprintf("%d role assignment policy(ies) allow user add-in installation", [count(policies_allowing_addins)])
}

# Use the same role-name check as the collector and require the evidence list.
policies_allowing_addins := [entry |
    some policy in input.role_assignment_policies
    is_array(policy.AssignedRoles)
    roles := [role |
        some role in policy.AssignedRoles
        addin_role(role)
    ]
    count(roles) > 0
    entry := {
        "name": object.get(policy, "Name", null),
        "is_default": object.get(policy, "IsDefault", null),
        "addin_roles": roles,
    }
]

addin_role(role) if contains(role, "Apps")
addin_role(role) if contains(role, "Add-In")
