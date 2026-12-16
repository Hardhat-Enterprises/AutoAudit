# METADATA
# title: Ensure Safe Links for Office Applications is Enabled
# description: |
#   Enabling Safe Links policy for Office applications allows URL's that exist 
#   inside of Office documents and email applications opened by Office, Office Online
#   and Office mobile to be processed against Defender.
#  
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-2.1.1
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: high
#   service: Defender
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_2_1_1

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

safe_links_policies := object.get(input, "safe_links_policies", []) if is_object(input) else := []

# Every policy reports the setting.
evidence_complete if {
    is_array(safe_links_policies)
    count(safe_links_policies) > 0
    every p in safe_links_policies {
        is_boolean(p.EnableSafeLinksForOffice)
    }
}

# Or one policy in the list already has it on, which is enough to pass.
evidence_complete if {
    is_array(safe_links_policies)
    some p in safe_links_policies
    p.EnableSafeLinksForOffice == true
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to determine whether Safe Links for Office applications is enabled because Safe Links policy data was missing",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

office_enabled_policies := [p |
    p := safe_links_policies[_]
    p.EnableSafeLinksForOffice == true
]

non_compliant_policies := [p |
    p := safe_links_policies[_]
    p.EnableSafeLinksForOffice != true
]

policy_name(p) := name if {
    name := p.Name
    name != null
} else := identity if {
    identity := p.Identity
    identity != null
} else := "Unknown policy"

generate_message(true) := "Safe Links for Office applications is enabled in at least one policy."
generate_message(false) := "Safe Links for Office applications is not enabled in any policy."

generate_affected_resources(true, _) := []
generate_affected_resources(false, non_compliant) := [policy_name(p) | p := non_compliant[_]]

result := output if {
    evidence_complete
    compliant := count(office_enabled_policies) > 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(compliant),
        "affected_resources": generate_affected_resources(compliant, non_compliant_policies),
        "details": {
            "total_policies": count(safe_links_policies),
            "office_enabled_count": count(office_enabled_policies),
            "office_enabled_policies": [policy_name(p) | p := office_enabled_policies[_]]
        }
    }
}
