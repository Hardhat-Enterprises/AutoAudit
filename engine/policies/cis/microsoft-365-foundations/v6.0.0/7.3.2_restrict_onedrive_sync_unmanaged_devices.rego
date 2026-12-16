# METADATA
# title: Ensure OneDrive sync is restricted for unmanaged devices
# description: |
#   Restricts OneDrive synchronization from unmanaged devices.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# custom:
#   control_id: CIS-7.3.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: medium
#   service: SharePoint
#   requires_permissions:
#   - SharePoint.Admin

package cis.microsoft_365_foundations.v6_0_0.control_7_3_2

import rego.v1

#returns a default evaluation error when none of the
#results are satisfied
default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {}
}

#checks whether the OneDrive sync restriction setting
#contains a valid Boolean value
evidence_complete if {
    is_boolean(input.is_unmanaged_sync_client_for_tenant_restricted)
}

#validates domain list and checks that each domain
#follows the correct GUID format
domain_list_valid if {
    domains := object.get(input, "allowed_domain_list", null)
    is_array(domains)
    every domain in domains {
        is_string(domain)
        regex.match("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", domain)
    }
}  

#requires manual review when OneDrive sync restrictions are enabled
#the domain list contains correctly formatted GUID
#and at least one domain is configured
needs_review if {
    input.is_unmanaged_sync_client_for_tenant_restricted == true
    domain_list_valid
    count(input.allowed_domain_list) > 0
}

# Determines non-compliance when OneDrive sync restrictions are
# disabled, or when restrictions are enabled but no allowed
# domain GUIDs have been configured.
failed if {
    input.is_unmanaged_sync_client_for_tenant_restricted == false
}

#determines non-compliance when OneDrive sync restrictions are
#enabled but no allowed domain GUIDs are configured
failed if {
    input.is_unmanaged_sync_client_for_tenant_restricted == true
    domain_list_valid
    count(input.allowed_domain_list) == 0
}

#returns an indeterminate outcome when the OneDrive sync
#restriction setting is missing or invalid
result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "OneDrive sync restriction setting is missing or invalid",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}    

#returns an indeterminate outcome when OneDrive sync
#restrictions are enabled but the domain list is missing
#or contains invalid evidence
result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Domain list is missing or invalid.",
    "details": {"evidence_available": false},
} if {
    input.is_unmanaged_sync_client_for_tenant_restricted == true
    not domain_list_valid
}

# Returns an indeterminate outcome requiring manual review when
# OneDrive sync restrictions are enabled and valid domain GUIDs
# are configured, but cannot be verified against approved Active
# Directory domains. The domain list and count are included to
# assist with manual verification.
result := {
    "status": "indeterminate",
    "reason": "needs_review",
    "message": "Domain GUIDs cannot be verified against approved domains.",
    "details": {
        "evidence_available": true, 
        "allowed_domain_list": input.allowed_domain_list, #retrieve the domain list
        "allowed_domain_count": count(input.allowed_domain_list) #count the domains
    },
} if {
    needs_review
}    

#returns a failed outcome when sufficient evidence confirms
#that the organisation doesn't meet CIS 7.3.2 requirements.
#the restriction setting is included to support the findings. 
result := {
    "status": "failed",
    "reason": null,
    "message": "OneDrive sync restrictions are disabled or no allowed domain GUIDs are configured.",
    "details": {
        "evidence_available": true,
        "is_unmanaged_sync_client_for_tenant_restricted": input.is_unmanaged_sync_client_for_tenant_restricted 
    },
} if {
    failed
}
