# METADATA
# title: Ensure multifactor authentication is enabled for all users
# description: |
#   Requires that at least one enabled Conditional Access policy enforces MFA
#   for all users across all cloud applications.
#
#   Excluding Microsoft Rights Management Services is allowed, because CIS
#   recommends it. A policy that excludes any other cloud app, by list or by
#   filter, does not count, because CIS doesn't allow it.
#
#   User, group, role and guest exclusions (e.g. break-glass accounts) can be
#   legitimate if they're documented. When every policy that would pass has
#   one, the result needs a person to review it.
# related_resources:
# - ref: https://www.cisecurity.org/benchmark/microsoft_365
#   description: CIS Microsoft 365 Foundations Benchmark
# - ref: https://learn.microsoft.com/en-us/graph/api/resources/conditionalaccesspolicy
#   description: Conditional Access policies - Microsoft Graph API
# custom:
#   control_id: CIS-5.2.2.2
#   framework: cis
#   benchmark: microsoft-365-foundations
#   version: v6.0.0
#   severity: critical
#   service: EntraID
#   requires_permissions:
#   - Policy.Read.All

package cis.microsoft_365_foundations.v6_0_0.control_5_2_2_2

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

# Graph returns the targeting and exclusion lists as arrays. A wrong type
# would make an exclusion check silently find nothing, so the policy can't
# be judged.
well_formed(p) if {
    is_object(p)
    is_string(p.state)
    users := p.conditions.users
    apps := p.conditions.applications
    is_object(users)
    is_object(apps)
    string_list(users.includeUsers)
    string_list(apps.includeApplications)
    string_list(users.excludeUsers)
    string_list(users.excludeGroups)
    string_list(users.excludeRoles)
    string_list(apps.excludeApplications)
    valid_guest_exclusion(object.get(users, "excludeGuestsOrExternalUsers", null))
    valid_application_filter(object.get(apps, "applicationFilter", null))
    valid_locations(object.get(p.conditions, "locations", null))
    valid_scope_conditions(p.conditions)
    is_object(p.grantControls)
    p.grantControls.operator in {"AND", "OR"}
    string_list(p.grantControls.builtInControls)
    string_list_or_null(object.get(p.grantControls, "customAuthenticationFactors", null))
    string_list_or_null(object.get(p.grantControls, "termsOfUse", null))
    valid_strength(object.get(p.grantControls, "authenticationStrength", null))
}

# A well-formed policy whose MFA requirement can be judged.
judged(p) if {
    well_formed(p)
    mfa_status(p) != "unknown"
}

# --- MFA grant ---

grant_list(p, key) := controls if {
    controls := p.grantControls[key]
    is_array(controls)
} else := []

strength(p) := object.get(p.grantControls, "authenticationStrength", null)

# The grant controls and whether each one is MFA: "mfa", "not_mfa", or
# "unknown" when it can't be told. Custom controls and terms of use are
# never MFA on their own.
grant_statuses(p) := array.concat(
    array.concat(
        [s | some c in grant_list(p, "builtInControls"); s := control_status(c)],
        [strength_status(strength(p)) | strength(p) != null],
    ),
    ["not_mfa" |
        some key in ["customAuthenticationFactors", "termsOfUse"]
        some _ in grant_list(p, key)
    ],
)

# Grant controls Graph documents that are not MFA (kept in step with the
# collector's NON_MFA_GRANT_CONTROLS). Any other name (e.g.
# unknownFutureValue) can't be judged.
non_mfa_controls := {
    "block",
    "compliantDevice",
    "domainJoinedDevice",
    "approvedApplication",
    "compliantApplication",
    "passwordChange",
}

control_status(c) := "mfa" if {
    c == "mfa"
} else := "not_mfa" if {
    c in non_mfa_controls
} else := "unknown"

# With AND, any MFA control makes the policy require MFA.
mfa_status(p) := "mfa" if {
    p.grantControls.operator == "AND"
    "mfa" in grant_statuses(p)
} else := "unknown" if {
    p.grantControls.operator == "AND"
    "unknown" in grant_statuses(p)
} else := "not_mfa" if {
    p.grantControls.operator == "AND"
}

# With OR, any one control is enough to sign in, so a single non-MFA
# control (e.g. compliantDevice) lets users skip MFA.
mfa_status(p) := "not_mfa" if {
    p.grantControls.operator == "OR"
    some status in grant_statuses(p)
    status == "not_mfa"
} else := "not_mfa" if {
    p.grantControls.operator == "OR"
    count(grant_statuses(p)) == 0
} else := "unknown" if {
    p.grantControls.operator == "OR"
    "unknown" in grant_statuses(p)
} else := "mfa" if {
    p.grantControls.operator == "OR"
}

# Built-in authentication strengths that require MFA: Multifactor
# authentication, Passwordless MFA and Phishing-resistant MFA.
builtin_mfa_strengths := {
    "00000000-0000-0000-0000-000000000002",
    "00000000-0000-0000-0000-000000000003",
    "00000000-0000-0000-0000-000000000004",
}

valid_strength(value) if value == null

valid_strength(value) if is_object(value)

strength_status(s) := "mfa" if {
    s.id in builtin_mfa_strengths
} else := "mfa" if {
    custom_combinations(s)
    every c in s.allowedCombinations {
        combination_status(c) == "mfa"
    }
} else := "not_mfa" if {
    custom_combinations(s)
    every c in s.allowedCombinations {
        combination_status(c) in {"mfa", "not_mfa"}
    }
} else := "unknown"

custom_combinations(s) if {
    s.policyType == "custom"
    is_array(s.allowedCombinations)
    count(s.allowedCombinations) > 0
}

# Each allowedCombinations entry is matched whole, as a set of methods,
# against the combinations Microsoft documents for authenticationMethodModes
# (stored here in Graph's order). These are the ones that satisfy MFA (the
# combinations in the built-in Multifactor authentication strength).
multifactor_combinations := {
    "windowsHelloForBusiness",
    "fido2",
    "x509CertificateMultiFactor",
    "deviceBasedPush",
    "temporaryAccessPassOneTime",
    "temporaryAccessPassMultiUse",
    "federatedMultiFactor",
    "password,microsoftAuthenticatorPush",
    "password,softwareOath",
    "password,hardwareOath",
    "password,sms",
    "password,voice",
    "microsoftAuthenticatorPush,federatedSingleFactor",
    "softwareOath,federatedSingleFactor",
    "hardwareOath,federatedSingleFactor",
    "sms,federatedSingleFactor",
    "voice,federatedSingleFactor",
}

# Combinations that are a single factor, so a strength allowing one doesn't
# require MFA.
single_factor_combinations := {
    "password",
    "sms",
    "voice",
    "email",
    "x509CertificateSingleFactor",
    "federatedSingleFactor",
}

# The methods in a combination, trimmed and sorted, so the order they're
# listed in doesn't matter. A repeated method stays repeated.
combination_key(c) := concat(",", sort([trim_space(m) | some m in split(c, ",")]))

multifactor_keys := {combination_key(c) | some c in multifactor_combinations}

single_factor_keys := {combination_key(c) | some c in single_factor_combinations}

# Anything else, such as "password,password" or "sms,voice", can't be judged.
combination_status(c) := "mfa" if {
    is_string(c)
    combination_key(c) in multifactor_keys
} else := "not_mfa" if {
    is_string(c)
    combination_key(c) in single_factor_keys
} else := "unknown"

# Every member is a non-blank string (an id, or a value like "All").
string_list(value) if {
    is_array(value)
    every item in value {
        is_string(item)
        trim_space(item) != ""
    }
}

# Graph returns null when no guests or external users are excluded, and a
# populated object when they are.
valid_guest_exclusion(value) if value == null

valid_guest_exclusion(value) if {
    is_object(value)
    is_string(value.guestOrExternalUserTypes)
    value.guestOrExternalUserTypes != ""
}

string_list_or_null(value) if value == null

string_list_or_null(value) if string_list(value)

# Graph returns null when the policy has no location condition.
valid_locations(value) if value == null

valid_locations(value) if {
    is_object(value)
    string_list_or_null(object.get(value, "includeLocations", null))
    string_list_or_null(object.get(value, "excludeLocations", null))
}

# Graph returns these conditions as lists (risk levels, client app types) or
# null/objects (platforms, devices) when unused.
list_conditions := ["userRiskLevels", "signInRiskLevels", "servicePrincipalRiskLevels", "clientAppTypes"]

valid_scope_conditions(c) if {
    every key in list_conditions {
        string_list_or_null(object.get(c, key, null))
    }
    valid_platforms(object.get(c, "platforms", null))
    valid_devices(object.get(c, "devices", null))
    valid_insider_risk(object.get(c, "insiderRiskLevels", null))
    valid_authentication_flows(object.get(c, "authenticationFlows", null))
}

# Graph returns insiderRiskLevels as a flags string ("minor,moderate") or null.
valid_insider_risk(value) if value == null

valid_insider_risk(value) if is_string(value)

# authenticationFlows is null or an object whose transferMethods is a flags
# string ("deviceCodeFlow,authenticationTransfer") or null.
valid_authentication_flows(value) if value == null

valid_authentication_flows(value) if {
    is_object(value)
    methods := object.get(value, "transferMethods", null)
    valid_transfer_methods(methods)
}

valid_transfer_methods(value) if value == null

valid_transfer_methods(value) if is_string(value)

valid_platforms(value) if value == null

valid_platforms(value) if {
    is_object(value)
    string_list_or_null(object.get(value, "includePlatforms", null))
    string_list_or_null(object.get(value, "excludePlatforms", null))
}

valid_devices(value) if value == null

valid_devices(value) if {
    is_object(value)
    string_list_or_null(object.get(value, "includeDevices", null))
    string_list_or_null(object.get(value, "excludeDevices", null))
    valid_application_filter(object.get(value, "deviceFilter", null))
}

valid_application_filter(value) if value == null

valid_application_filter(value) if {
    is_object(value)
    value.mode in {"include", "exclude"}
    is_string(value.rule)
    trim_space(value.rule) != ""
}

# Every policy can be judged, so a fail or needs_review can be trusted.
evidence_complete if {
    is_array(input.policies_requiring_mfa)
    every p in input.policies_requiring_mfa {
        judged(p)
    }
}

# Or a well-formed policy already passes on its own, which a malformed
# policy elsewhere in the list can't undo.
evidence_complete if {
    is_array(input.policies_requiring_mfa)
    some p in qualifying_policies
    not has_exclusions(p)
}

result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to retrieve Conditional Access policy data",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

targets_all_users(p) if {
    "All" in p.conditions.users.includeUsers
}

targets_all_apps(p) if {
    "All" in p.conditions.applications.includeApplications
}

# CIS recommends excluding Microsoft Rights Management Services so external
# users can still open documents protected with sensitivity labels.
allowed_excluded_apps := {"00000012-0000-0000-c000-000000000000"}

excluded_apps(p) := {app | some app in object.get(p.conditions.applications, "excludeApplications", [])}

# Apps can also be excluded by a filter (e.g. on custom security attributes).
excludes_apps_by_filter(p) if {
    p.conditions.applications.applicationFilter.mode == "exclude"
}

excludes_any_app(p) if count(excluded_apps(p)) > 0

excludes_any_app(p) if excludes_apps_by_filter(p)

exclude_filter_rule(p) := p.conditions.applications.applicationFilter.rule if {
    excludes_apps_by_filter(p)
} else := null

# CIS doesn't allow excluding any other app, by list or by filter.
excludes_disallowed_app(p) if {
    count(excluded_apps(p) - allowed_excluded_apps) > 0
}

excludes_disallowed_app(p) if {
    excludes_apps_by_filter(p)
}

policy_label(p) := p.displayName if {
    is_string(p.displayName)
    trim_space(p.displayName) != ""
} else := p.id if {
    is_string(p.id)
    trim_space(p.id) != ""
} else := "unnamed policy"

all_users_all_apps_policies := [p |
    some p in input.policies_requiring_mfa
    well_formed(p)
    mfa_status(p) == "mfa"
    p.state == "enabled"
    targets_all_users(p)
    targets_all_apps(p)
]

# Any excluded network location (including "AllTrusted") lets sign-ins from
# there skip MFA, so CIS doesn't count the policy.
excluded_locations(p) := locations if {
    locations := p.conditions.locations.excludeLocations
    is_array(locations)
} else := []

excludes_locations(p) if count(excluded_locations(p)) > 0

# A qualifying policy has to apply to every sign-in. Each of these
# conditions, when set, limits the policy to some sign-ins.
scope_condition_names := [
    "includeLocations",
    "userRiskLevels",
    "signInRiskLevels",
    "servicePrincipalRiskLevels",
    "clientAppTypes",
    "platforms",
    "devices",
    "insiderRiskLevels",
    "authenticationFlows",
]

narrows(p, "insiderRiskLevels") if {
    levels := p.conditions.insiderRiskLevels
    is_string(levels)
    trim_space(levels) != ""
}

# Any transfer method set ("none" means none) limits the policy to those
# flows.
narrows(p, "authenticationFlows") if {
    methods := p.conditions.authenticationFlows.transferMethods
    is_string(methods)
    not lower(trim_space(methods)) in {"", "none"}
}

narrows(p, "includeLocations") if {
    locations := p.conditions.locations.includeLocations
    is_array(locations)
    count(locations) > 0
    locations != ["All"]
}

narrows(p, key) if {
    key in ["userRiskLevels", "signInRiskLevels", "servicePrincipalRiskLevels"]
    levels := p.conditions[key]
    is_array(levels)
    count(levels) > 0
}

narrows(p, "clientAppTypes") if {
    types := p.conditions.clientAppTypes
    is_array(types)
    count(types) > 0
    types != ["all"]
}

# includePlatforms ["all"] with nothing excluded covers every platform.
narrows(p, "platforms") if {
    platforms := p.conditions.platforms
    is_object(platforms)
    not all_platforms(platforms)
}

all_platforms(platforms) if {
    object.get(platforms, "includePlatforms", null) == ["all"]
    object.get(platforms, "excludePlatforms", null) in {null, []}
}

narrows(p, "devices") if {
    devices := p.conditions.devices
    is_object(devices)
    is_object(object.get(devices, "deviceFilter", null))
}

narrows(p, "devices") if {
    devices := p.conditions.devices
    is_object(devices)
    some key in ["includeDevices", "excludeDevices"]
    is_array(devices[key])
    count(devices[key]) > 0
}

scope_conditions(p) := [name | some name in scope_condition_names; narrows(p, name)]

limits_scope(p) if count(scope_conditions(p)) > 0

# A policy that excludes a disallowed app or any location, or only applies to
# some sign-ins, doesn't count toward a pass.
qualifying_policies := [p |
    some p in all_users_all_apps_policies
    not excludes_disallowed_app(p)
    not excludes_locations(p)
    not limits_scope(p)
]

scope_limits := [{
    "policy_id": object.get(p, "id", null),
    "policy_name": policy_label(p),
    "conditions": scope_conditions(p),
} |
    some p in all_users_all_apps_policies
    limits_scope(p)
]

policies_not_counted := [p |
    some p in all_users_all_apps_policies
    not p in qualifying_policies
]

location_exclusions := [{
    "policy_id": object.get(p, "id", null),
    "policy_name": policy_label(p),
    "excluded_locations": excluded_locations(p),
} |
    some p in all_users_all_apps_policies
    excludes_locations(p)
]

app_exclusions := [{
    "policy_id": object.get(p, "id", null),
    "policy_name": policy_label(p),
    "excluded_apps": sort(excluded_apps(p)),
    "exclude_filter_rule": exclude_filter_rule(p),
    "counts_toward_pass": p in qualifying_policies,
} |
    some p in all_users_all_apps_policies
    excludes_any_app(p)
]

# Only called on well-formed policies, so the lists are arrays and a guest
# exclusion is either null or a populated object.
has_exclusions(p) if count(p.conditions.users.excludeUsers) > 0

has_exclusions(p) if count(p.conditions.users.excludeGroups) > 0

has_exclusions(p) if count(p.conditions.users.excludeRoles) > 0

has_exclusions(p) if is_object(object.get(p.conditions.users, "excludeGuestsOrExternalUsers", null))

policies_with_exclusions := [policy_label(p) |
    some p in qualifying_policies
    has_exclusions(p)
]

# Every policy that would pass excludes someone, so whether the control is
# met depends on those exclusions being documented.
needs_review if {
    count(qualifying_policies) > 0
    every p in qualifying_policies {
        has_exclusions(p)
    }
}

qualifying_details := {
    "qualifying_policy_names": [policy_label(p) | some p in qualifying_policies],
    "policies_with_exclusions": policies_with_exclusions,
    "exclusions_detected": count(policies_with_exclusions) > 0,
    "app_exclusions": app_exclusions,
    "location_exclusions": location_exclusions,
    "scope_limits": scope_limits,
    "total_policies_requiring_mfa": count(input.policies_requiring_mfa),
}

result := output if {
    evidence_complete
    needs_review

    output := {
        "status": "indeterminate",
        "reason": "needs_review",
        "message": sprintf(
            "MFA is required for all users via %d Conditional Access policy(ies), but each one excludes users, groups, roles or guests; review whether those exclusions are documented: %s",
            [count(qualifying_policies), concat(", ", [policy_label(p) | some p in qualifying_policies])],
        ),
        "details": qualifying_details,
    }
}

result := output if {
    evidence_complete
    not needs_review
    count(qualifying_policies) > 0

    output := {
        "status": "passed",
        "reason": null,
        "message": sprintf(
            "MFA is required for all users via %d Conditional Access policy(ies)",
            [count(qualifying_policies)],
        ),
        "details": qualifying_details,
    }
}

# User, group, role and guest exclusions on the policies that didn't count.
excluded_policies_not_counted := [policy_label(p) |
    some p in all_users_all_apps_policies
    has_exclusions(p)
]

# Policies for all users and apps whose grant lets users sign in without MFA.
policies_mfa_bypassable := [policy_label(p) |
    some p in input.policies_requiring_mfa
    well_formed(p)
    p.state == "enabled"
    targets_all_users(p)
    targets_all_apps(p)
    mfa_status(p) == "not_mfa"
]

fail_details := {
    "qualifying_policy_names": [],
    "policies_with_exclusions": excluded_policies_not_counted,
    "exclusions_detected": count(excluded_policies_not_counted) > 0,
    "app_exclusions": app_exclusions,
    "location_exclusions": location_exclusions,
    "scope_limits": scope_limits,
    "policies_mfa_bypassable": policies_mfa_bypassable,
    "total_policies_requiring_mfa": count(input.policies_requiring_mfa),
}

# No policy qualifies, but some would if not for their exclusions or scope conditions.
result := output if {
    evidence_complete
    count(qualifying_policies) == 0
    count(policies_not_counted) > 0

    output := {
        "status": "failed",
        "reason": null,
        "message": sprintf(
            "MFA policies for all users were not counted because they exclude cloud apps other than Microsoft Rights Management Services, exclude network locations, or only apply to some sign-ins (by location, risk level, platform, device, client app or authentication flow), which CIS doesn't allow: %s",
            [concat(", ", [policy_label(p) | some p in policies_not_counted])],
        ),
        "details": fail_details,
    }
}

result := output if {
    evidence_complete
    count(qualifying_policies) == 0
    count(policies_not_counted) == 0

    output := {
        "status": "failed",
        "reason": null,
        "message": "No enabled Conditional Access policy requires MFA for all users across all cloud apps",
        "details": fail_details,
    }
}
