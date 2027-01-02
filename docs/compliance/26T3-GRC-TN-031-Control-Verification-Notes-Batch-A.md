# Control verification notes: CIS M365 v6.0.0, Batch A (authorization policy)

**Team:** GRC
**Controls:** 5.1.2.2, 5.1.2.3, 5.1.3.2, 5.1.4.6, 5.1.5.1, 5.1.6.2, 5.1.6.3
**Reviewer:** Thanh Tai Nguyen
**Reviewed commit:** c5c837150ced7847eb4f6904cda9382c43054b8f
**Method:** Source inspection and comparison with the CIS v6.0.0 audit steps, following the VH-003 evidence chain and checklist.
**Also done:** review of the OPA test files and a local `opa test` run (section 3).
**Not yet done:** live-tenant run.

Labels used (from VH-003): **Verified repository behaviour** (read in the code), **Source-level inference** (a consequence of the code, not reproduced on a tenant), **To confirm** (needs a check before the control can be called verified).

## 1. Shared collector

`engine/collectors/entra/policies/authorization_policy.py`
Source operation: Microsoft Graph `GET /policies/authorizationPolicy`. Scope: `Policy.Read.All`. This matches the scope in the CIS PowerShell audit steps.

**Verified repository behaviour**
- The collector makes one call and returns the whole policy plus extracted fields (`allowed_to_create_apps`, `allowed_to_create_tenants`, `allowed_to_create_security_groups`, `allowed_to_read_bitlocker_keys_for_owned_device`, `guest_user_role_id`, `allow_invites_from`, and others).
- Values are passed through unchanged. There are no counts, percentages or other calculations.
- A field that is missing from the response comes back as `None`.
- The Rego policies keep only the checked field in `details`. The full response is not stored as scan evidence.

**Completeness (VH-003 section 6)**
- Pagination: not relevant. The collector makes a single call.
- Population: not relevant. These are tenant-wide settings.
- Empty and null values: handled. Each policy returns `indeterminate` with `evidence_unavailable` when its value is missing or the wrong type, so missing evidence is not treated as a pass.
- Exclusions and filters: none apply to these settings.

**To confirm on a tenant**
- The collector reads fields straight off the response, so it assumes Graph returns one policy object, not a list. Confirm the response shape with a real run.

## 2. Per-control notes

| Control | CIS audit step | Setting checked | Result logic | Notes | Result |
|---|---|---|---|---|---|
| 5.1.2.2 Third-party integrated apps not allowed | `AllowedToCreateApps` is False | `allowedToCreateApps` | false = passed, true = failed, not true/false = indeterminate | Matches the CIS audit step. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.2.3 Restrict non-admin tenant creation | `AllowedToCreateTenants` is False | `allowedToCreateTenants` | false = passed, true = failed, not true/false = indeterminate | Matches the CIS audit step. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.3.2 Users cannot create security groups | `AllowedToCreateSecurityGroups` is False | `allowedToCreateSecurityGroups` | false = passed, true = failed, not true/false = indeterminate | Matches the CIS audit step. CIS limits the setting to creation in the Azure portal, API or PowerShell. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.4.6 Restrict BitLocker key recovery | `AllowedToReadBitlockerKeysForOwnedDevice` is False | `allowedToReadBitlockerKeysForOwnedDevice` | false = passed, true = failed, not true/false = indeterminate | Matches the CIS audit step. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.5.1 User consent to apps not allowed | `PermissionGrantPoliciesAssigned` must not contain `ManagePermissionGrantsForSelf.microsoft-user-default-low` or `...-user-default-legacy` | `defaultUserRolePermissions.permissionGrantPoliciesAssigned` | Fails only if one of those two policies is assigned. Not a list = indeterminate. An empty list passes. | Matches the CIS audit step exactly. Source-level inference: the CIS check names only those two built-in policies, so a custom consent policy would not be caught by this or any check that follows the CIS audit step. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.6.2 Guest user access restricted | `GuestUserRoleId` is `10dae51f-b6af-4016-8d66-8c2a99b929b3` or `2af84b1e-32c8-42b7-82bc-daa82404023b` | `guestUserRoleId` | The "limited access" and "most restrictive" role IDs pass. The "same as members" ID and any other ID fail. Missing or empty = indeterminate. | Matches the CIS audit step, which accepts both IDs. Both GUIDs in the Rego were checked against the CIS text. An unknown ID fails (documented in the Rego). | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.6.3 Guest invitations limited | `AllowInvitesFrom` is `adminsAndGuestInviters` or more restrictive | `allowInvitesFrom` | `adminsAndGuestInviters` and `none` pass. Any other value fails. Missing or empty = indeterminate. | Matches the CIS audit step. | Source-verified, not tenant-verified. Confidence: Medium. |

**Observed false vs unable to determine (VH-003 6.2):** all seven policies keep these separate. A real value that does not meet the requirement returns `failed`. A missing or invalid value returns `indeterminate`.

## 3. Test evidence

**Test files reviewed:** `engine/tests/test_cis_5_1_*.rego` for all seven controls. Each test checks the status, the reason and, for most, the exact message.

**Local run (2026-12-29, `opa test engine/policies engine/tests --ignore "*.json"`):** 372 of 372 tests passed. All 40 Batch A tests passed.

| Control | Tests | Cases covered |
|---|---|---|
| 5.1.2.2, 5.1.2.3, 5.1.3.2, 5.1.4.6 | 5 each | passed, failed, null, missing, wrong type |
| 5.1.5.1 | 8 | empty list, owned-resource only, low, legacy, legacy with owned-resource, list missing, null, missing |
| 5.1.6.2 | 6 | limited, most restrictive, same as members, unknown role, null, missing |
| 5.1.6.3 | 6 | `adminsAndGuestInviters`, `none`, `everyone`, null, missing, empty |

**Small coverage gaps (not defects):**
- 5.1.5.1: no test with a non-list value for `permissionGrantPoliciesAssigned`.
- 5.1.6.2: no test with an empty string or a wrong type.
- 5.1.6.3: no test for `adminsGuestInvitersAndAllMembers` (the failing value between the two) and none for a wrong type.

**Not claimed:** the OPA tests were not seen in CI. Engine CI/CD run #460 on `main` (the same commit as this review, `c5c8371`) passed 643 structural checks and 125 compliance engine verification checks, but its "Run Engine Tests" job has no OPA step. These tests use hand-written inputs, so they show the policies behave as written. They do not show what a real tenant returns.

## 4. What is needed before these controls count as verified

1. ~~Compare each rule with the CIS v6.0.0 audit steps.~~ Done for all seven, including both GUIDs for 5.1.6.2.
2. ~~Review the OPA tests and fixtures for each control.~~ Done (section 3). Optionally add the three small gaps as tests.
3. Run the collector on a real tenant, check the response shape, and check each value against the admin centre.

A control is recorded as **verified** only when it has High confidence: it passes with the correct evidence on a real tenant.

## 5. Escalation to the Compliance Engine team

- None for this batch. The 5.1.5.1 note describes a limit of the CIS audit step, not a fault in the policy.
