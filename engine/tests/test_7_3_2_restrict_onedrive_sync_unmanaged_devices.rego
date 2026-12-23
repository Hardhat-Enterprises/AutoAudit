package cis.microsoft_365_foundations.v6_0_0.test_7_3_2

import rego.v1

# Test: restrictions enabled with valid domain GUIDs
test_needs_review_with_valid_domains if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
        "allowed_domain_list": [
            "786548dd-877b-4760-a749-6b1efbc1190a",
            "877564ff-877b-4760-a749-6b1efbc1190a",
        ],
    }

    result.status == "indeterminate"
    result.reason == "needs_review"
    result.details.evidence_available == true
    result.details.allowed_domain_count == 2
}

# Test: restrictions disabled
test_failed_restriction_disabled if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": false,
        "allowed_domain_list": [],
    }

    result.status == "failed"
    result.reason == null
    result.details.evidence_available == true
    result.details.is_unmanaged_sync_client_for_tenant_restricted == false
}

# Test: restrictions enabled but no domains configured
test_failed_no_domains_configured if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
        "allowed_domain_list": [],
    }

    result.status == "failed"
    result.reason == null
    result.details.evidence_available == true
}

# Test: missing restriction setting
test_evidence_unavailable_missing_restriction if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "allowed_domain_list": [
            "786548dd-877b-4760-a749-6b1efbc1190a",
        ],
    }

    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.evidence_available == false
}

# Test: invalid restriction setting
test_evidence_unavailable_invalid_restriction if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": "true",
        "allowed_domain_list": [],
    }

    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.evidence_available == false
}

# Test: missing domain list
test_evidence_unavailable_missing_domain_list if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
    }

    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.evidence_available == false
}

# Test: null domain list
test_evidence_unavailable_null_domain_list if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
        "allowed_domain_list": null,
    }

    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.evidence_available == false
}

# Test: invalid GUID
test_evidence_unavailable_invalid_guid if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
        "allowed_domain_list": ["invalid-guid"],
    }

    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.evidence_available == false
}

# Test: domain list has incorrect data type
test_evidence_unavailable_invalid_domain_list_type if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
        "allowed_domain_list": "invalid-list",
    }

    result.status == "indeterminate"
    result.reason == "evidence_unavailable"
    result.details.evidence_available == false
}

# Test: disabled restrictions with missing domain list
test_failed_disabled_restriction_missing_domain_list if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": false,
    }

    result.status == "failed"
    result.reason == null
    result.details.evidence_available == true
}

# Test: result contains expected evidence structure
test_result_details_structure if {
    result := data.cis.microsoft_365_foundations.v6_0_0.control_7_3_2.result with input as {
        "is_unmanaged_sync_client_for_tenant_restricted": true,
        "allowed_domain_list": [
            "786548dd-877b-4760-a749-6b1efbc1190a",
        ],
    }

    result.status == "indeterminate"
    result.reason == "needs_review"
    is_string(result.message)
    result.details.evidence_available == true
    result.details.allowed_domain_list == [
        "786548dd-877b-4760-a749-6b1efbc1190a",
    ]
    result.details.allowed_domain_count == 1
}
