# METADATA
# title: Ensure additional storage providers are restricted in Outlook on the web
# description: |
#   Additional storage providers (Dropbox, Google Drive, Box, etc.) in Outlook
#   on the web can lead to data leakage if not properly controlled. Restrict
#   third-party storage providers to maintain data within corporate boundaries.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-6.5.3
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: Exchange
#   requires_permissions:
#   - Exchange.Manage

package cis.microsoft_365_foundations.v6_0_0.control_6_5_3

default result := {"status": null, "reason": null, "message": "Unable to evaluate this control", "details": {}}

# Read the raw policies. The collector's policies_with_external_storage
# leaves out a policy with no AdditionalStorageProvidersAvailable value,
# which would hide missing data.
owa_policies := object.get(input, "owa_policies", []) if is_object(input) else := []

# Every policy reports the setting.
evidence_complete if {
    is_array(owa_policies)
    count(owa_policies) > 0
    every p in owa_policies {
        is_boolean(p.AdditionalStorageProvidersAvailable)
    }
}

# Or one policy in the list already allows additional storage providers.
evidence_complete if {
    is_array(owa_policies)
    some p in owa_policies
    p.AdditionalStorageProvidersAvailable == true
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to check additional storage providers because OWA mailbox policy data was missing",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

status_for(true) := "passed"

status_for(false) := "failed"

result := output if {
    evidence_complete
    policies_with_external_storage := [object.get(p, "Name", "Unknown policy") |
        some p in owa_policies
        p.AdditionalStorageProvidersAvailable == true
    ]
    total_policies := count(owa_policies)

    # Compliant when no policies allow external storage providers
    compliant := count(policies_with_external_storage) == 0

    output := {
        "status": status_for(compliant),
        "reason": null,
        "message": generate_message(policies_with_external_storage, total_policies),
        "affected_resources": policies_with_external_storage,
        "details": {
            "total_owa_policies": total_policies,
            "policies_with_external_storage": count(policies_with_external_storage),
            "policy_names": policies_with_external_storage
        }
    }
}

generate_message(policies_with_storage, total) := msg if {
    count(policies_with_storage) == 0
    msg := sprintf("All %d OWA mailbox policy(ies) restrict additional storage providers", [total])
}

generate_message(policies_with_storage, total) := msg if {
    count(policies_with_storage) > 0
    msg := sprintf("%d of %d OWA mailbox policy(ies) allow additional storage providers", [count(policies_with_storage), total])
}
