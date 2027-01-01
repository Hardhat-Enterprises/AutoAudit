# Control verification notes: CIS M365 v6.0.0, Batch C (authentication methods and password protection)

**Team:** GRC
**Controls reviewed in this file:** 5.2.3.2, 5.2.3.3, 5.2.3.5, 5.2.3.7
**Waiting for PR #481:** 5.2.3.1, 5.2.3.4, 5.2.3.6 (see section 5)
**Reviewer:** Thanh Tai Nguyen
**Reviewed commit:** c5c837150ced7847eb4f6904cda9382c43054b8f
**Method:** Source inspection and comparison with the CIS v6.0.0 audit steps, following the VH-003 evidence chain and checklist. Test evidence is described in section 3.
**Not yet done:** live-tenant run.

Labels used (from VH-003): **Verified repository behaviour** (read in the code), **Source-level inference** (a consequence of the code, not reproduced on a tenant), **To confirm** (needs a check before the control can be called verified).

## 1. Shared collectors

### 1.1 Password protection (5.2.3.2, 5.2.3.3)

`engine/collectors/entra/authentication/password_protection.py`
Source operation: Microsoft Graph `GET /settings` (beta). Scope: `Directory.Read.All`, as in the CIS audit steps.

**Verified repository behaviour**
- The collector finds the "Password Rule Settings" object by template ID `5cf42378-d67d-4f36-ba46-e8b86229381d`, the same ID the CIS PowerShell steps use, and turns its values into a name-to-value map (`settings_values`).
- It also returns convenience flags (`banned_password_list_enabled`, `on_prem_protection_enabled`). The policies do not use them. They read the raw `settings_values`, because the flags are false both when a setting is off and when it is missing.
- If the tenant has no Password Rule Settings object, the collector returns `password_protection_settings: null`. Both policies treat that as "never configured" and return `failed`. This matches the CIS default values (5.2.3.2: None; 5.2.3.3: Audit mode), neither of which meets the requirement.

**Completeness (VH-003 section 6)**
- Pagination: the collector makes a single call and does not follow `@odata.nextLink`. A tenant has only a few directory settings objects, so this is unlikely to matter.
- Empty and null values: a response without a `value` list would be read as "no settings object" and reported as `failed`, not `indeterminate` (source-level inference, not reproduced).

**To confirm on a tenant**
- The CIS PowerShell step uses `Get-MgGroupSetting`, which calls `/groupSettings`. The collector calls `/settings` (beta). Confirm both return the same Password Rule Settings values.
- When "Enforce custom list" is on but the list is empty, check whether Graph returns an empty string or leaves `BannedPasswordList` out. If it is left out, the policy returns `indeterminate` (not `failed`).

### 1.2 Authentication methods (5.2.3.5, 5.2.3.7; also used by 5.2.3.1 and 5.2.3.6)

`engine/collectors/entra/authentication/authentication_methods.py`
Source operation: Microsoft Graph `GET /policies/authenticationMethodsPolicy` (beta). Scopes: `Policy.Read.All`, `Policy.Read.AuthenticationMethod`.

**Verified repository behaviour**
- The collector builds a lookup of the method configurations by `id` and reports each method as `true` (state is `enabled`), `false` (any other state), or `None` (the method is not in the response).
- The IDs it uses (`Sms`, `Voice`, `Email`) match the method IDs named in the CIS audit steps.
- Methods are reported as enabled whatever their targeting, so a method enabled for one group only still counts as enabled. This matches CIS, which asks for "Enabled" to be No.

**To confirm on a tenant**
- The collector uses the beta endpoint. The CIS PowerShell step uses the v1.0 cmdlet (`Get-MgPolicyAuthenticationMethodPolicy`). Confirm both give the same states.
- Confirm Graph lists a configuration for Sms, Voice and Email even when they are disabled, because a missing method becomes `None` (and then `indeterminate`).

## 2. Per-control notes

| Control | CIS audit step | Setting checked | Result logic | Notes | Result |
|---|---|---|---|---|---|
| 5.2.3.2 Custom banned passwords | `EnableBannedPasswordCheck` is True and `BannedPasswordList` is populated | `settings_values.EnableBannedPasswordCheck` and `BannedPasswordList` | No settings object, or check off = failed. Check on and list populated = passed. Check on and list blank or whitespace = failed. Check on and list missing or not a string = indeterminate. | Matches the PowerShell audit step. The CIS UI step also asks whether the entries are specific to the organisation. The policy only checks that the list is not empty, so that judgement is left to a person (VH-003 section 2, point 4). | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.2.3.3 On-prem password protection | `EnableBannedPasswordCheckOnPremises` is True and `BannedPasswordCheckOnPremisesMode` is Enforce | `settings_values.EnableBannedPasswordCheckOnPremises` and `BannedPasswordCheckOnPremisesMode` | No settings object, check off, or Audit mode = failed. Check on and Enforce = passed. Check on with an unrecognised or missing mode, or the check setting missing with Enforce mode = indeterminate. | Matches the PowerShell audit step. Audit mode fails whatever the check setting says. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.2.3.5 Weak methods disabled | SMS and Voice are disabled | `sms_enabled` and `voice_enabled` | Both false = passed. Either true = failed, even if the other is missing. Otherwise missing or not a boolean = indeterminate. | Matches the CIS audit step. A confirmed failure is kept even when the other method's data is missing, as VH-003 recommends. | Source-verified, not tenant-verified. Confidence: Medium. |
| 5.2.3.7 Email OTP disabled | The method with id `Email` is disabled | `email_otp_enabled` | false = passed, true = failed, missing or not a boolean = indeterminate | Matches the CIS audit step. | Source-verified, not tenant-verified. Confidence: Medium. |

**Observed false vs unable to determine (VH-003 6.2):** the four policies keep these separate. A real value that does not meet the requirement returns `failed`. Missing, null or wrong-type evidence returns `indeterminate`. The one deliberate exception is a tenant with no Password Rule Settings object (5.2.3.2, 5.2.3.3), which returns `failed` because the defaults do not meet the requirement.

## 3. Test evidence

**There are no OPA test files for the 5.2.3.x controls** (`engine/tests/test_cis_5_2_3_*.rego` does not exist). Their tests are JSON fixtures in `engine/tests/fixtures/compliance/cis_5_2_3_<n>/`, each giving an input and the expected status. They are run by `engine/scripts/validate_engine.py`, which needs the `opa` executable on the PATH.

| Control | Fixtures | Cases covered |
|---|---|---|
| 5.2.3.2 | 5 | compliant, noncompliant (check off), blank list (whitespace), settings object missing, no data at all |
| 5.2.3.3 | 6 | compliant (Enforce), noncompliant (check off), Audit mode, Audit mode with check missing, settings object missing, no data at all |
| 5.2.3.5 | 5 | passed, failed (SMS), failure with missing data (Voice enabled), missing data, wrong type |
| 5.2.3.7 | 4 | passed, failed, missing data, wrong type |

**Fixture validator run (2027-01-01, local, `cd engine && python -m scripts.validate_engine` with OPA on the PATH):** 404 fixtures executed, 404 passed, 0 failed. All fixtures for the four controls in this file passed (5.2.3.2: 5, 5.2.3.3: 6, 5.2.3.5: 5, 5.2.3.7: 4). The two 5.2.3.1 fixtures also passed. The run reported 104 ready automated controls and 76 with behaviour tests (73.1% coverage).

(An earlier run the same day showed 404 failures because OPA was not on the PATH. That was a local setup issue, not a test result.)

**Small coverage gaps (not defects):**
- 5.2.3.2: no fixture for the check on with the list missing (expected `indeterminate`), or for a check value written in different letter case.
- 5.2.3.3: no fixture for the check on with the mode missing or unrecognised, or for the check missing with Enforce mode (both expected `indeterminate`).
- 5.2.3.5: no fixture for Voice failing alone, or for SMS failing with Voice of the wrong type.

**Not claimed:** the fixtures use hand-written inputs, so they show the policies behave as written. They do not show what a real tenant returns.

## 4. What is needed before these controls count as verified

1. ~~Compare each rule with the CIS v6.0.0 audit steps.~~ Done for the four controls.
2. ~~Run the fixture validator and record the result.~~ Done: 404 of 404 fixtures passed.
3. Run the collectors on a real tenant, check the response shapes, and check each value against the admin centre.

A control is recorded as **verified** only when it has High confidence: it passes with the correct evidence on a real tenant.

## 5. Waiting for PR #481: 5.2.3.1, 5.2.3.4, 5.2.3.6

PR #481 (26T3-ENG-SM-017) changes these three policies and was not merged at the reviewed commit. They will be reviewed after it merges. Observations from the current code, which may change with the PR:

- **5.2.3.1:** the policy checks only that number matching is enabled. The CIS audit also asks for the Authenticator method to be enabled for all users, for app name and location to be shown, and for exclusions to be groups only. Its two fixtures (number matching enabled and disabled) pass, but there is no fixture for a missing or unreadable setting.
- **5.2.3.4:** the collector counts every user in the registration report, with no filter on user type. The CIS audit looks at member users only and allows exceptions. The collector stops after 100 pages, which VH-003 describes as a possible silent limit.
- **5.2.3.6:** the policy checks that the state is `enabled`. The CIS audit also requires the targets to be all users. A state of `default` (Microsoft managed) would be read as not enabled.
- 5.2.3.4 and 5.2.3.6 have no fixtures at the reviewed commit.

## 6. Escalation to the Compliance Engine team

- None for the four controls in this file.
- After the review of 5.2.3.1, 5.2.3.4 and 5.2.3.6, anything still open will be listed here.
