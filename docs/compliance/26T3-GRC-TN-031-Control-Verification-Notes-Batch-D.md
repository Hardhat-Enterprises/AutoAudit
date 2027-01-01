# Control verification notes: CIS M365 v6.0.0, Batch D (groups, consent, B2B and Conditional Access)

**Team:** GRC
**Controls reviewed in this file:** 5.1.3.1, 5.1.5.2, 5.1.6.1, 5.2.2.2, 5.2.2.3
**Reviewer:** Thanh Tai Nguyen
**Reviewed commit:** c5c837150ced7847eb4f6904cda9382c43054b8f (main)
**Method:** Source inspection and comparison with the CIS v6.0.0 audit steps, following the VH-003 evidence chain and checklist.
**Tests run locally (2027-01-01):** OPA tests (372 of 372 passed) and the fixture validator (404 of 404 passed).
**Not yet done:** live-tenant run.

Labels used (from VH-003): **Verified repository behaviour** (read in the code), **Source-level inference** (a consequence of the code, not reproduced on a tenant), **To confirm** (needs a check before the control can be called verified).

## 1. Summary

| Control | Matches CIS audit step? | Tests | Confidence | Result |
|---|---|---|---|---|
| 5.1.3.1 Dynamic guest group | Yes | 5 fixtures, no OPA test file | Medium | Source-verified, not tenant-verified |
| 5.1.5.2 Admin consent workflow | Yes | 6 OPA tests and 6 fixtures | Medium | Source-verified, not tenant-verified |
| 5.1.6.1 Invitations to allowed domains | **No** (different data source) | None | **Low** | **Needs Engine team attention** |
| 5.2.2.2 MFA for all users | Yes (more thorough than the audit text) | 9 fixtures, no OPA test file | Medium | Source-verified, not tenant-verified |
| 5.2.2.3 Block legacy authentication | Partly (exclusions and extra conditions not checked) | 4 fixtures, no OPA test file | Medium | Source-verified, not tenant-verified; known gap |

## 2. 5.1.3.1 Ensure a dynamic group for guest users is created

**CIS audit step:** list dynamic groups (`GroupTypes` contains `DynamicMembership`) and look for a rule containing `(user.userType -eq "Guest")`.

**Evidence chain**
- Collector `engine/collectors/entra/groups/groups.py`: Graph `GET /groups` (selecting `id, displayName, groupTypes, membershipRule, ...`), all pages, then keeps the groups whose `groupTypes` contains `DynamicMembership`. Scope `Group.Read.All`. This is the same filter as the CIS PowerShell step. **(Verified repository behaviour)**
- Policy `5.1.3.1_dynamic_guest_group_exists.rego` reads `dynamic_groups` and passes when at least one rule is a guest rule. **(Verified repository behaviour)**

**What counts as a guest rule.** The rule must contain `user.userType -eq "Guest"` (any letter case, single or double quotes). Quoted values are blanked first, so a value such as "NOT" is not read as an operator. A rule with any `-not`, any `-or`, or a negated operator on `userType` does not count. This is stricter than the CIS text, on purpose, because a regex cannot tell what a negation or `-or` applies to.

**Completeness (VH-003 section 6)**
- A missing or non-array `dynamic_groups`, or a dynamic group without a string rule, gives `indeterminate` (`evidence_unavailable`), unless a matching group already exists. An empty list is treated as known evidence and fails. This is correct.
- Pagination: `get_all_pages` stops after 100 pages and gives no sign that it stopped. In a very large tenant the group list could be cut off without warning. **(Source-level inference, not reproduced)**

**Observations**
- The `metadata.json` note says the policy passes when any rule "contains 'guest' (case-insensitive)". The Rego is stricter than that (it rejects `-or` and `-not`), and fixtures test both. The note looks out of date. Engine team to check (section 7).
- A rule that joins the guest clause with `-and` to something else (for example a department) passes. That is consistent with CIS, because the group still contains guest users only.
- Rules written in other forms (for example `-contains` or `-match`) are not recognised and fail. This is a safe failure.

**Tests:** 5 fixtures, all passed: compliant, non-compliant, data missing, guest `-or` member (failed), `-not` guest (failed). No OPA test file. Gaps: no fixture for letter case, single quotes, `-and`, a group with no rule, or an empty list.

**Confidence: Medium.** Source-verified, not tenant-verified.

## 3. 5.1.5.2 Ensure the admin consent workflow is enabled

**CIS audit step:** `Get-MgPolicyAdminConsentRequestPolicy` and check `IsEnabled` is True.

**Evidence chain**
- Collector `engine/collectors/entra/policies/admin_consent_request_policy.py`: Graph `GET /policies/adminConsentRequestPolicy` (beta). It returns `is_enabled` from `isEnabled`, plus reviewers and notification fields. **(Verified repository behaviour)**
- Policy `5.1.5.2_admin_consent_workflow_enabled.rego`: `is_enabled` true gives `passed`, false gives `failed`, anything that is not a real boolean (missing, null, a string) gives `indeterminate`. This matches the CIS step exactly, and the policy keeps "not set" apart from "set to false". **(Verified repository behaviour)**

**Observations**
- The policy passes when the workflow is on, even with no reviewers. CIS only asks for `IsEnabled`. The reviewer count is shown in the details but not checked. With no reviewers, requests would have nobody to review them. That is a possible improvement, not a mismatch.
- The collector reads `reviewers` with `policy.get("reviewers", [])` and then `len(...)`. If Graph returned `reviewers: null`, this would raise an error instead of returning data. Graph normally returns an array. **(Source-level inference, not reproduced)**
- The collector uses the beta endpoint. The CIS PowerShell cmdlet is v1.0. **To confirm** both give the same `isEnabled` on a tenant.

**Tests:** 6 OPA tests passed (passed, failed, null, missing, wrong type, passed with reviewers). The same 6 cases exist as fixtures and passed. This is the best-tested control in this batch.

**Confidence: Medium.** Source-verified, not tenant-verified.

## 4. 5.1.6.1 Ensure that collaboration invitations are sent to allowed domains only

**CIS audit step:** read the `B2BManagementPolicy` from Graph beta `/legacy/policies`, then its `InvitationsAllowedAndBlockedDomainsPolicy`. Compliant means an `AllowedDomains` list that is empty or holds only approved domains, and no `BlockedDomains`. In the UI this is External collaboration settings, "Allow invitations only to the specified domains".

**What the repository does**
- Collector `engine/collectors/entra/policies/b2b_policy.py` reads `/policies/crossTenantAccessPolicy/default` and `/policies/crossTenantAccessPolicy/partners` (beta). It does not read `/legacy/policies`. **(Verified repository behaviour)**
- The policy passes when `partners_count > 0` and the default inbound B2B collaboration `usersAndGroups.accessType` is `blocked`. The policy's own comment calls this a "heuristic". **(Verified repository behaviour)**

**Finding: the evidence does not match the CIS audit step.** Cross-tenant access settings control what users from other organisations can do in this tenant. The CIS step checks the domain allow and block list that limits which domains can receive invitations. These are separate settings, so the policy can give the wrong answer either way. **(Source-level inference, not reproduced on a tenant)**
- A tenant with invitations open to any domain, but inbound access blocked by default and one partner configured, would pass.
- A tenant that limits invitations to an approved domain list, but leaves default inbound access open, would fail.

**Other gaps**
- The policy still returns the old `compliant` result, not the `status` and `reason` result used by the other controls. Missing data returns `compliant: false`, not `indeterminate`, so "not restricted" and "could not read it" look the same.
- There are no fixtures and no OPA tests for this control.
- `metadata.json` lists this control as `ready` with no note.

**Confidence: Low.** Not verified. This control should be looked at by the Engine team before it is relied on (section 7).

## 5. 5.2.2.2 Ensure multifactor authentication is enabled for all users

**CIS audit step:** a Conditional Access policy that is On, includes all users (with only documented exclusions, reviewed annually), targets all resources with no exclusions, and grants access with MFA or an authentication strength.

**Evidence chain**
- Collector `engine/collectors/entra/conditional_access/conditional_access_policies.py`: all Conditional Access policies from Graph, then `policies_requiring_mfa`, which holds enabled policies whose grant is not clearly non-MFA (for example, it leaves out policies that only block or only require a compliant device). Policies whose grant cannot be read as expected are passed on unchanged so the policy can report them as malformed. **(Verified repository behaviour)**
- Policy `5.2.2.2_mfa_all_users.rego` (the most detailed in this batch) checks the following. **(Verified repository behaviour)**
  - The policy is enabled, includes all users, and targets all apps.
  - The MFA grant is real. With `OR`, one non-MFA control (for example `compliantDevice`) makes the policy fail. With `AND`, any MFA control is enough. Built-in MFA authentication strengths count, and custom strengths are checked combination by combination.
  - No excluded apps except Microsoft Rights Management Services, no app filter exclusion, and no excluded locations.
  - No narrowing conditions (included locations, risk levels, client app types, platforms, devices, insider risk, authentication flows).
  - User, group, role or guest exclusions do not fail the control. If every qualifying policy has one, the result is `indeterminate` with reason `needs_review`, which matches the CIS wording about documented exclusions.
  - A policy that cannot be read as expected gives `indeterminate` (`evidence_unavailable`), unless another clean policy already passes.

**Observations**
- The audit text I reviewed says "no exclusions" for target resources. The policy allows the Rights Management Services exclusion, and its header says CIS recommends it. **To confirm** this against the remediation section of the benchmark.
- `metadata.json` and the Engine team's ENG-TEAM-031 ticket describe gaps in authentication strength, narrowing conditions and the `OR` operator for this control. The Rego at this commit appears to handle all three. The note and ticket may be out of date (section 7).
- The list of non-MFA grant controls is written twice, in the collector and in the Rego, with a comment asking them to be kept in step. A future mismatch would be silent. **(Source-level inference)**
- **To confirm:** that `get_conditional_access_policies()` in the Graph client follows pagination. I did not review that function.
- The docstring at the top of the collector still lists 5.2.2.2 as "not yet automatable". Comment only.

**Tests:** 9 fixtures, all passed (all-apps pass, RMS-only exclusion pass, other app excluded fails, app filter fails, `OR` with compliant device fails, break-glass user excluded gives `needs_review`, one bad policy plus one good policy passes, missing data). No OPA test file. **The policy has many more branches than fixtures.** No fixture covers authentication strength (built-in or custom), the `AND` operator, disabled or report-only state, excluded locations, narrowing conditions, group, role or guest exclusions, or a malformed policy next to no good one. Those branches are read-verified only.

**Confidence: Medium.** The rules match CIS and are thorough, but many branches have no test.

## 6. 5.2.2.3 Enable Conditional Access policies to block legacy authentication

**CIS audit step:** a policy that is On, includes all users (only documented exclusions), targets all resources (only documented exclusions), has client apps set to Exchange ActiveSync clients and Other clients, and grants Block access.

**Evidence chain**
- Collector `engine/collectors/entra/conditional_access/legacy_auth_block.py` reads all Conditional Access policies and derives, for each one: `targets_all_users` (includeUsers has "All"), `targets_all_apps` (includeApplications has "All"), `blocks_legacy_auth` (both `exchangeActiveSync` and `other` are in `clientAppTypes`), and `grant_control` (`block` when builtInControls has "block"). **(Verified repository behaviour)**
- Policy `5.2.2.3_block_legacy_auth.rego` passes when any policy is `enabled`, targets all users and all apps, blocks both legacy client types, and has the block grant. An empty list fails. A non-array gives `indeterminate` (`evidence_unavailable`). **(Verified repository behaviour)**

**Finding: exclusions and other conditions are not checked.** CIS asks for only documented exclusions, and 5.2.2.2 treats exclusions as `needs_review`. Here, a block policy that excludes users, groups, roles or apps, or only applies to some locations, platforms or devices, still passes. A policy can look compliant and still leave some users or sign-ins able to use legacy authentication. The same kind of gap was logged earlier for 5.2.2.9 and 5.2.2.12. **(Source-level inference, not reproduced)**

**Other observations**
- The collector reads `conditions`, `users` and `builtInControls` without guarding against null. Graph normally returns them, so this is low risk.
- Two policies that each block one of the two legacy client types (one for Exchange ActiveSync, one for Other) do not pass, because the check needs both in one policy. This matches the CIS wording.
- The `conditional_access_policies.py` collector also builds a `policies_blocking_legacy_auth` list. The control does not use it.

**Tests:** 4 fixtures, all passed (empty list fails, missing data, one full block policy passes, wrong type). No OPA test file. Each single condition in `is_legacy_auth_block_policy` (state, all users, all apps, both client types, block grant) is untested, because the only failing case is an empty list.

**Confidence: Medium for the pass rule as written. Known risk of a false pass.** Source-verified, not tenant-verified.

## 7. Items for the Compliance Engine team

These are for the Engine team to decide. `metadata.json` and the policies were not changed.

1. **5.1.6.1 (highest priority):** the collector reads cross-tenant access settings, but the CIS audit reads the B2B domain allow and block list (`/beta/legacy/policies`, `B2BManagementPolicy`). The policy is also still on the old `compliant` result, and has no fixtures or tests. Suggest either collecting the right data and rewriting the policy, or marking the control as needs review until then.
2. **5.2.2.3:** exclusions and narrowing conditions are not checked, so a weak policy can pass. Suggest the same approach as 5.2.2.2 (exclusions give `needs_review`).
3. **5.1.3.1 and 5.2.2.2:** the `metadata.json` notes and ENG-TEAM-031 appear out of date compared with the Rego.
4. **Small (5.1.5.2):** guard the `reviewers` read against null, and consider whether an enabled workflow with no reviewers should pass.
5. **Small (5.2.2.2, 5.2.2.3):** more fixtures for the untested branches listed above.

## 8. What is needed before these controls count as verified

1. ~~Compare each rule with the CIS v6.0.0 audit steps.~~ Done for all five. 5.1.6.1 does not match. 5.2.2.3 matches in part.
2. ~~Run the tests.~~ Done: OPA tests 372 of 372, fixtures 404 of 404.
3. Run the collectors on a real tenant, check the response shapes, and check each value against the admin centre.
4. Engine team to resolve items 1 to 3 in section 7.

A control is recorded as **verified** only when it has High confidence: it passes with the correct evidence on a real tenant.
