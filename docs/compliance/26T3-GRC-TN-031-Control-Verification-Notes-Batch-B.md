# Control verification notes: CIS M365 v6.0.0, Batch B (device registration policy)

**Team:** GRC
**Controls:** 5.1.4.1, 5.1.4.2, 5.1.4.3, 5.1.4.4, 5.1.4.5
**Reviewer:** Thanh Tai Nguyen
**Reviewed commit:** c5c837150ced7847eb4f6904cda9382c43054b8f
**Method:** Source inspection, comparison with the CIS v6.0.0 audit steps, review of the OPA tests and a local `opa test` run, following the VH-003 evidence chain and checklist.
**Not yet done:** live-tenant run.

Labels used (from VH-003): **Verified repository behaviour** (read in the code), **Source-level inference** (a consequence of the code, not reproduced on a tenant), **To confirm** (needs a check before the control can be called verified).

## 1. Shared collector

`engine/collectors/entra/devices/device_registration_policy.py`
Source operation: Microsoft Graph `GET /policies/deviceRegistrationPolicy` (beta). Scope: `Policy.Read.DeviceConfiguration`. Both match the CIS PowerShell audit steps, which also use the beta endpoint.

**Verified repository behaviour**
- The collector makes one call and extracts the fields the policies read: `azure_ad_join_allowed_to_join_type`, `user_device_quota`, `global_admins_as_local_admin`, `local_admin_registering_users_type` and `laps_enabled`.
- Values are passed through unchanged. There are no counts or other calculations.
- The metadata lists this collector for all five controls (the earlier mismatch for 5.1.4.2 to 5.1.4.4 was corrected in the controls.md reconciliation, PR #446).
- The Rego policies keep only the checked fields in `details`. The full response is not stored as scan evidence.

**Completeness (VH-003 section 6)**
- Pagination: not relevant. The collector makes a single call.
- Population: not relevant. These are tenant-wide settings.
- Empty and null values: handled. Every policy returns `indeterminate` with `evidence_unavailable` when its value is missing, null, the wrong type or (for the membership types) not a recognised value.
- Exclusions and filters: none apply to these settings.

**Source-level inference**
- The collector reads nested values with `.get("key", {})`. If Graph returned a key with a `null` value (for example `azureADJoin: null` or `localAdmins: null`), the next `.get` would fail. The collector's unit tests cover a missing `azureADJoin` and a null `allowedToJoin`, but not these cases. Not reproduced on a tenant.

**To confirm on a tenant**
- The beta endpoint is outside Microsoft's stable API guarantees. Confirm the response shape with a real run, and recheck after Microsoft changes it.
- The collector's own unit tests cover only the join fields (5.1.4.1). Extraction of the quota, local admin and LAPS fields is not covered by a collector test.

## 2. Per-control notes

| Control | CIS audit step | Setting checked | Result logic | Notes | Result |
|---|---|---|---|---|---|
| 5.1.4.1 Device join restricted | `azureADJoin.allowedToJoin` `@odata.type` is `enumeratedDeviceRegistrationMembership` (Selected) or `noDeviceRegistrationMembership` (None) | `azure_ad_join_allowed_to_join_type` | All users = failed. Selected or None = passed. Any other value, null or missing = indeterminate. | Matches the CIS audit step. A "Selected" setting with an empty user and group list still passes, as in the CIS text. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.4.2 Max devices per user | `userDeviceQuota` is 20 or less | `user_device_quota` | 20 or less = passed, above 20 = failed. Null, missing or a non-number = indeterminate. | Matches the CIS audit step. The boundary (20) is tested. To confirm on a tenant: how Graph represents an "unlimited" quota, if the portal offers one. A value of 0 would pass `<= 20`, and there is no test for 0 or negative numbers. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.4.3 GA role not a local admin | `localAdmins.enableGlobalAdmins` is False | `global_admins_as_local_admin` | false = passed, true = failed, not true/false = indeterminate | Matches the CIS audit step. The CIS UI label is marked "(Preview)", so the setting may change. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.4.4 Local admin assignment limited | `localAdmins.registeringUsers` `@odata.type` is `enumeratedDeviceRegistrationMembership` (Selected) or `noDeviceRegistrationMembership` (None) | `local_admin_registering_users_type` | All users = failed. Selected or None = passed. Any other value, null or missing = indeterminate. | Matches the CIS audit step. `enable_global_admins` appears in `details` only and does not affect the result, which a test confirms. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.1.4.5 LAPS enabled | `localAdminPassword.isEnabled` is True | `laps_enabled` | true = passed, false = failed, not true/false = indeterminate | Matches the CIS audit step. Its Rego header lists `control_id`, `severity` and the rest directly, without the `# custom:` block the other policies use. To confirm: whether anything that reads policy metadata needs the `custom:` block. | Source-verified, not tenant-verified. Confidence: Medium. |

**Observed false vs unable to determine (VH-003 6.2):** all five policies keep these separate. A real value that does not meet the requirement returns `failed`. A missing, null or unrecognised value returns `indeterminate`.

## 3. Test evidence

**Test files reviewed:** `engine/tests/test_cis_5_1_4_{1,2,3,4,5}_*.rego` and `engine/tests/test_device_registration_policy_collector.py`.

**Local run (2026-12-31, `opa test engine/policies engine/tests --ignore "*.json"`):** all 28 Batch B tests passed.

| Control | Tests | Cases covered |
|---|---|---|
| 5.1.4.1 | 6 | selected users, no one, all users, null, missing, unrecognised type |
| 5.1.4.2 | 6 | at the maximum (20), below, above (21), null, missing, invalid type |
| 5.1.4.3 | 5 | passed, failed, null, missing, wrong type |
| 5.1.4.4 | 6 | enumerated, no membership, all users, null, missing, unrecognised type |
| 5.1.4.5 | 5 | passed, failed, null, missing, wrong type |

**Small coverage gaps (not defects):**
- 5.1.4.2: no test for 0 or a negative quota.
- 5.1.4.4: no test showing that `enable_global_admins` alone cannot change the result when the type is "all users".
- Collector: no unit test for the quota, local admin or LAPS fields, or for a null `azureADJoin` or `localAdmins`.

**Not claimed:** the OPA tests were not seen in CI (see the Batch A notes). These tests use hand-written inputs, so they show the policies behave as written. They do not show what a real tenant returns. The Python collector test was not run as part of this review.

## 4. What is needed before these controls count as verified

1. ~~Compare each rule with the CIS v6.0.0 audit steps.~~ Done for all five.
2. ~~Review the OPA tests for each control.~~ Done (section 3).
3. Run the collector on a real tenant, check the beta response shape, and check each value against the admin centre.

A control is recorded as **verified** only when it has High confidence: it passes with the correct evidence on a real tenant.

## 5. Escalation to the Compliance Engine team

- None required. Optional, for the team's information: the collector would fail on a null `azureADJoin` or `localAdmins`, and 5.1.4.5's Rego header format differs from the other policies.
