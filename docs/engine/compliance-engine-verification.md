# Compliance Engine Verification Framework

## Overview

The Compliance Engine Verification Framework provides reusable behavioural
testing for AutoAudit's active compliance policies.

AutoAudit already includes structural validation that checks whether policy
metadata, collectors, Rego files, package declarations, and control IDs are
wired together correctly. Structural correctness, however, does not guarantee
that a policy will make the correct compliance decision when given known input
data.

This framework complements the existing structural tests by executing real Rego
policies through Open Policy Agent (OPA) against predefined compliant and
non-compliant fixtures. It then validates the returned result structure,
compares the actual compliance decision with the expected outcome, and reports
behavioural coverage across ready automated controls.

The core purpose of the framework is:

> Verify that AutoAudit compliance policies do not only exist and connect
> correctly, but also behave correctly.

---

## Why This Exists

A policy may pass structural validation while still containing incorrect logic.

For example, a policy could:

- exist at the correct path;
- be referenced correctly in `metadata.json`;
- use the expected Rego package;
- reference a registered collector;
- still return `compliant: true` for a configuration that should fail.

The verification framework addresses this gap by testing policy behaviour
against known scenarios.

A fixture defines:

1. the control being tested;
2. a known input configuration;
3. the expected compliance decision.

The framework then executes the real AutoAudit policy and compares the returned
result against the expected outcome.

---

## Architecture

The framework is implemented primarily under:

```text
engine/
├── validation/
│   ├── __init__.py
│   ├── coverage.py
│   ├── discovery.py
│   ├── fixtures.py
│   ├── opa_runner.py
│   └── validator.py
├── scripts/
│   └── validate_engine.py
└── tests/
    ├── fixtures/
    │   └── compliance/
    ├── test_compliance_coverage.py
    ├── test_compliance_validator.py
    └── test_validate_engine.py
```

The verification flow is:

```text
Fixture discovery
      ↓
Fixture validation
      ↓
Fully-qualified control identity
      ↓
Metadata discovery
      ↓
Policy file discovery
      ↓
Rego package discovery
      ↓
OPA query construction
      ↓
OPA policy execution
      ↓
Result contract validation
      ↓
Expected vs actual comparison
      ↓
PASS / FAIL
      ↓
Behavioural coverage reporting
```

---

## Control Discovery

Controls are discovered automatically from policy `metadata.json` files under:

```text
engine/policies/
```

The framework searches metadata entries containing both:

```json
{
  "control_id": "...",
  "policy_file": "..."
}
```

The associated Rego file is then located relative to the metadata file.

The framework also reads the Rego package declaration directly from the policy
file and constructs the OPA result query automatically.

For example:

```rego
package essential_eight.asd_essential_eight.v2025.control_e8_mfa_2_1
```

becomes:

```text
data.essential_eight.asd_essential_eight.v2025.control_e8_mfa_2_1.result
```

This means contributors do not need to manually define policy paths or OPA
queries in the verification runner.

### Fully-qualified control identity

Control IDs are not globally unique across AutoAudit.

For example, the control ID `1.1.1` exists in multiple CIS Microsoft 365
benchmark versions. Because of this, controls are identified using the following
fully-qualified key:

```text
framework + benchmark + version + control_id
```

For example:

```text
cis / microsoft-365-foundations / v6.0.0 / 1.1.1
```

is treated as a different control from:

```text
cis / microsoft-365-foundations / v3.1.0 / 1.1.1
```

This prevents fixtures from being matched to a policy from the wrong framework
or benchmark version.

---

## Fixture Format

Behavioural fixtures are stored under:

```text
engine/tests/fixtures/compliance/
```

The framework discovers fixture files recursively, so new controls can be added
without modifying the runner.

A fixture uses the following structure:

```json
{
  "framework": "cis",
  "benchmark": "microsoft-365-foundations",
  "version": "v6.0.0",
  "control_id": "5.2.3.1",
  "scenario": "MFA number matching enabled",
  "input": {
    "number_matching_enabled": true
  },
  "expected": {
    "compliant": true
  }
}
```

### Required fixture fields

Each fixture must contain:

```text
framework
benchmark
version
control_id
scenario
input
expected
```

The `expected` object holds either a `status` or `compliant`, not both.

Policies that return `status` (see the
[policy result contract](policy-result-contract.md)) use `status`, plus
`reason` when the status is indeterminate:

```json
{
  "status": "indeterminate",
  "reason": "evidence_unavailable"
}
```

`status` is `passed`, `failed` or `indeterminate`. `reason` is
`evidence_unavailable` or `needs_review`, and is only set when the status is
indeterminate.

Policies that haven't been migrated yet still return `compliant`, so their
fixtures expect `true` or `false`:

```json
{
  "compliant": false
}
```

The `input` object should represent the data structure expected by the real Rego
policy.

---

## Adding Behavioural Verification for a New Control

In most cases, contributors should not need to modify the Python verification
framework.

### 1. Locate the control metadata

Find the relevant entry in the benchmark `metadata.json` file and confirm:

- framework;
- benchmark;
- version;
- control ID;
- policy file;
- automation status;
- audit type.

### 2. Inspect the Rego policy

Review the policy to determine:

- required input fields;
- compliant behaviour;
- non-compliant behaviour;
- useful boundary or edge cases.

### 3. Create a fixture directory

For example:

```text
engine/tests/fixtures/compliance/cis_1_1_3/
```

### 4. Add representative fixtures

A typical control should include at least:

```text
compliant.json
noncompliant.json
```

Controls with range or boundary logic may benefit from additional cases.

For CIS control `1.1.3`, for example, the verification suite includes:

```text
3 global administrators → compliant
1 global administrator  → non-compliant
5 global administrators → non-compliant
```

### 5. Run the verification framework

From `engine/`:

```bash
python -m scripts.validate_engine
```

If the fixture metadata matches an existing policy-backed control, the framework
will automatically:

- discover the fixture;
- find the control metadata;
- locate the Rego policy;
- read the Rego package;
- construct the OPA query;
- execute the policy;
- validate the result;
- compare the expected and actual result;
- include the control in behavioural coverage.

No control-specific Python changes should be required.

---

## OPA Execution

The framework executes the real Rego policy through the OPA CLI.

The fixture `input` object is passed directly to OPA. The runner then extracts
the evaluated `result` object returned by the policy.

Conceptually:

```text
fixture input
    ↓
OPA CLI
    ↓
real AutoAudit Rego policy
    ↓
policy result
```

If OPA cannot be found, policy execution fails, or OPA returns an unexpected
result structure, the framework reports an error and exits unsuccessfully.

OPA must therefore be available on the developer or CI environment `PATH`.

---

## Result Contract Validation

Before comparing the expected compliance decision, the framework validates that
the policy result follows the standard AutoAudit result contract.

The required result structure is described in the
[policy result contract](policy-result-contract.md):

```json
{
  "status": "passed",
  "reason": null,
  "message": "Human-readable explanation",
  "details": {}
}
```

The framework requires:

```text
result              → JSON object
result.status       → "passed", "failed" or "indeterminate" (not null)
result.reason       → "evidence_unavailable" or "needs_review" when
                      indeterminate, null or left out otherwise
result.message      → string
result.details      → object
```

Policies that haven't been migrated yet return `result.compliant` (boolean)
instead of `status` and `reason`. A result with both `status` and `compliant`
fails, because a migrated policy should drop `compliant`.

Additional fields are allowed.

This allows the framework to detect two different classes of regression:

### Behavioural regression

The policy returns the wrong compliance decision.

Example:

```text
Expected: compliant = false
Actual:   compliant = true
```

### Contract regression

The policy returns a malformed result that may not be safely consumed by the
rest of AutoAudit.

Example:

```json
{
  "pass": true,
  "msg": "Control passed"
}
```

Even if the logical decision is correct, this does not satisfy the expected
AutoAudit result contract.

---

## Behavioural Coverage

The framework reports the proportion of ready automated policy-backed controls
that currently have behavioural verification fixtures.

A control is included in the coverage denominator when:

```text
automation_status == "ready"
AND
benchmark_audit_type == "Automated"
```

A control counts as behaviour-tested when at least one valid fixture maps to its
fully-qualified control identity.

A failing fixture still counts as behavioural coverage. Coverage measures
whether verification exists, not whether the policy currently passes its
verification.

At the time of writing, the framework reports:

```text
Ready automated controls:   104
Behaviour-tested controls:   94
Behavioural coverage:        90.4%
```
TEAM-033 added 102 fixtures for 21 CIS Microsoft 365 Foundations v6.0.0 controls
and three Essential Eight v2025 controls. Each control has passed, failed and
missing-data cases. The missing-data fixtures expect `indeterminate` with
`evidence_unavailable`. Additional cases cover malformed evidence and
confirmed failures even when other evidence is missing.

| Benchmark group | Fixture directories |
| --- | --- |
| CIS 5.x | [5.2.2.3](../../engine/tests/fixtures/compliance/cis_5_2_2_3/), [5.2.3.5](../../engine/tests/fixtures/compliance/cis_5_2_3_5/), [5.2.3.7](../../engine/tests/fixtures/compliance/cis_5_2_3_7/), [5.3.2](../../engine/tests/fixtures/compliance/cis_5_3_2/), [5.3.3](../../engine/tests/fixtures/compliance/cis_5_3_3/), [5.3.4](../../engine/tests/fixtures/compliance/cis_5_3_4/), [5.3.5](../../engine/tests/fixtures/compliance/cis_5_3_5/) |
| CIS 6.x | [6.1.1](../../engine/tests/fixtures/compliance/cis_6_1_1/), [6.1.2](../../engine/tests/fixtures/compliance/cis_6_1_2/), [6.2.2](../../engine/tests/fixtures/compliance/cis_6_2_2/), [6.3.1](../../engine/tests/fixtures/compliance/cis_6_3_1/), [6.5.1](../../engine/tests/fixtures/compliance/cis_6_5_1/), [6.5.4](../../engine/tests/fixtures/compliance/cis_6_5_4/), [6.5.5](../../engine/tests/fixtures/compliance/cis_6_5_5/) |
| CIS 7.x | [7.2.1](../../engine/tests/fixtures/compliance/cis_7_2_1/), [7.2.2](../../engine/tests/fixtures/compliance/cis_7_2_2/), [7.2.3](../../engine/tests/fixtures/compliance/cis_7_2_3/), [7.2.5](../../engine/tests/fixtures/compliance/cis_7_2_5/), [7.2.7](../../engine/tests/fixtures/compliance/cis_7_2_7/), [7.2.11](../../engine/tests/fixtures/compliance/cis_7_2_11/), [7.3.1](../../engine/tests/fixtures/compliance/cis_7_3_1/) |
| Essential Eight | [E8-MAC-1.4](../../engine/tests/fixtures/compliance/e8_mac_1_4/), [E8-MAC-2.1](../../engine/tests/fixtures/compliance/e8_mac_2_1/), [E8-UAH-2.1](../../engine/tests/fixtures/compliance/e8_uah_2_1/) |
---

## Current Verification Scenarios

### CIS 1.1.1 — Administrative accounts are cloud-only

Migrated to the new statuses (TEAM-018). The policy fails if any administrator
is synced from on-premises AD.

Current fixtures verify:

```text
one cloud-only administrator       → passed
synced administrator               → failed
two of three administrators synced → failed
admin list missing, null or empty  → indeterminate (evidence_unavailable)
```

### CIS 1.1.3 — Global Administrator count

The policy requires between two and four Global Administrators, counting
users in role-assignable groups once. If the collector couldn't expand a
group, the count can't be trusted.

Current fixtures verify:

```text
2, 3 or 4 administrators          → passed
valid count, admin list empty     → passed
valid count, admin list omitted   → passed
0, 1, 5 or 10 administrators      → failed
count missing                     → indeterminate (evidence unavailable)
group expansion failed            → indeterminate (evidence unavailable)
```

The v3.1.0 policy keeps its `compliant` result: a group expansion error is
non-compliant, and `error: null` is ignored.

### CIS 1.1.4 — Ensure administrative accounts uses licenses with a reduced application footprint

The policy passes when all administrators are using a reduced license footprint.

Current fixtures verify:

```text
admin with reduced footprint license     → passed
admin with high footprint licenses       → failed
multiple admins, one with high footprint → failed
zero admins detected                     → indeterminate (evidence_unavailable)
missing admin_accounts key               → indeterminate (evidence_unavailable)
admin_acocunts is null                   → indeterminate (evidence_unavailable)
```

### CIS 1.2.1 — Ensure that only organizationally managed/approved public groups exist

The policy passes when no public groups exist, and requires review when public groups exist so that a person can determine if they are organizationally managed. This policy has no fail case.

Current fixtures verify:

```text
public groups list is empty      → passed
public groups list is not empty  → indeterminate (needs_review)
public_groups key is missing     → indeterminate (evidence_unavailable)
```
### CIS 1.3.7 — Third-party storage restricted in Microsoft 365 on the web

The policy passes when the Third Party Storage Services service principal
exists and is disabled.

Current fixtures verify:

```text
service principal disabled              → passed
service principal enabled               → failed
service principal never created         → failed
service principal exists, enabled null  → indeterminate (evidence unavailable)
no data                                 → indeterminate (evidence unavailable)
```

### CIS 1.3.9 — Shared Bookings pages restricted

The policy passes when the default OWA policy or the tenant-wide setting
restricts Bookings.

Current fixtures verify:

```text
OWA policy disables Bookings               → passed
tenant disables Bookings, OWA flag missing → passed
both allow Bookings                        → failed
OWA allows Bookings, tenant flag missing   → indeterminate (evidence unavailable)
no data                                    → indeterminate (evidence unavailable)
```

### CIS 2.1.1 — Safe Links for Office applications

The policy passes when any Safe Links policy enables Safe Links for Office.

Current fixtures verify:

```text
only policy enables it                       → passed
one policy enables it, another missing value → passed
no policy enables it                         → failed
policy missing the setting                   → indeterminate (evidence unavailable)
no policies                                  → indeterminate (evidence unavailable)
```

### CIS 2.1.2 — Common attachment types filter enabled

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
file filter on                     → passed
file filter off                    → failed
setting null or missing            → indeterminate (evidence_unavailable)
default_policy null                → indeterminate (evidence_unavailable)
default_policy null, top-level off → failed
collector error                    → indeterminate (evidence_unavailable)
```

### CIS 2.1.3 — Internal malware sender notifications

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
notifications on with an address   → passed
notifications off or no address    → failed
known failure plus unknown policy  → failed
no policies or setting missing     → indeterminate (evidence_unavailable)
collector error                    → indeterminate (evidence_unavailable)
```

### CIS 2.1.5 — Safe Attachments for SharePoint, OneDrive and Teams

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
all three settings correct         → passed
a setting has the wrong value      → failed
wrong setting plus missing setting → failed
policy null, missing or empty      → indeterminate (evidence_unavailable)
```

### CIS 2.1.6 — Outbound spam notifies administrators

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
Bcc and notify on with recipients  → passed
either setting off or no recipient → failed
known failure plus missing setting → failed
settings or recipients missing     → indeterminate (evidence_unavailable)
default_policy null                → indeterminate (evidence_unavailable)
default_policy null, Bcc off       → failed
collector error                    → indeterminate (evidence_unavailable)
```

### CIS 2.1.8 — SPF records published

Every domain needs one SPF record starting `v=spf1` followed by a space or
the end of the record (RFC 7208).

Current fixtures verify:

```text
every domain has SPF          → passed
no TXT records for a domain   → failed
record starts with v=spf10    → failed
more than one SPF record      → failed
lookup timed out              → indeterminate (evidence unavailable)
```

### CIS 2.1.9 — DKIM enabled

Every DKIM config must be enabled with Status "Valid". Enabled false or any
other Status fails, even on a config with no Domain.

Current fixtures verify:

```text
DKIM enabled on every domain      → passed
DKIM disabled on a domain         → failed
DKIM enabled, Status CnameMissing → failed
DKIM disabled, Domain missing     → failed
no DKIM configs                   → indeterminate (evidence unavailable)
```

### CIS 2.1.10 — DMARC published

Every domain needs one DMARC record whose first tag is `v=DMARC1`, with
p=quarantine or p=reject, pct absent or 100, and non-empty rua= and ruf=.

Current fixtures verify:

```text
every domain has an enforcing record → passed
p=none                               → failed
no ruf tag                           → failed
more than one DMARC record           → failed
lookup failed                        → indeterminate (evidence unavailable)
```
### CIS 2.1.11 — Ensure comprehensive attachment filtering is applied

To pass, the filter must be enabled with all recommended file types blocked. A policy that covers at least 90% of the listed extensions is acceptable if there are documented exceptions, so this scenario requires review.

Current fixtures verify:

```text
filter enabled and all recommended file types blocked   → passed
filter disabled                                         → failed
filter enabled with less than 90% of file types blocked → failed
filter enabled with 90% of file types blocked           → indeterminate (needs_review)
no default policy returned                              → indeterminate (evidence_unavailable)
FileTypes is not a list                                 → indeterminate (evidence_unavailable)
EnableFileFilter is null                                → indeterminate (evidence_unavailable)
```

### CIS 2.1.12 — Connection filter IP allow list not used

The default connection filter policy's IPAllowList must be empty or null.

Current fixtures verify:

```text
empty allow list                 → passed
null allow list                  → passed
allow list has an IP range       → failed
real entry beside a blank string → failed
no default policy                → indeterminate (evidence unavailable)
```

### CIS 2.1.13 — Connection filter safe list off

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
EnableSafeList false                → passed
EnableSafeList true                 → failed
setting null or missing             → indeterminate (evidence_unavailable)
default_policy null                 → indeterminate (evidence_unavailable)
default_policy null, safe list on   → failed
```

The collectors send `"default_policy": null` when the cmdlet returns nothing, so 2.1.2, 2.1.6 and 2.1.13 only read `default_policy` when it is an object.

### CIS 2.1.14 — Inbound anti-spam has no allowed domains

No inbound anti-spam policy may list allowed sender domains. One policy
that does fails the control, even beside a policy that can't be read.

Current fixtures verify:

```text
every policy clean                          → passed
custom policy allows a domain               → failed
one policy allows a domain, another unread  → failed
no policies                                 → indeterminate (evidence unavailable)
```
### CIS 2.4.2 — Priority accounts have 'Strict protection' enabled
Ensure the built-in Strict Preset Security Policy is enabled and scoped to specific recipients (accounts/groups) for both Defender for Office 365 (ATP) and Exchange Online Protection (EOP). The engine can confirm both rules exist, are enabled and cover the same recipients.

It can't confirm those recipients are the organisation's priority accounts, so a correctly configured tenant returns indeterminate (needs_review) rather than passed.

Current fixtures verify:

```text
both rules enabled and scoped to same group      → indeterminate (needs_review)
both rules enabled and scoped to same recipients → indeterminate (needs_review)
a rule is disabled                               → failed
one or both rules are missing                    → failed
rules are enabled but not scoped                 → failed
rules are scoped to different recipients         → failed
a found rule has no state                        → indeterminate (evidence_unavailable)
found is not true or false                       → indeterminate (evidence_unavailable)
```
### CIS 2.4.4 — Zero-hour auto purge for Teams

The policy reads the collector's zap_enabled flag.

Current fixtures verify:

```text
ZAP enabled                              → passed
ZAP enabled, no policy object            → passed
ZAP disabled                             → failed
zap_enabled missing, nested value true   → indeterminate (evidence unavailable)
no policy returned                       → indeterminate (evidence unavailable)
```

### CIS 3.1.1 — Audit log search enabled

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
audit log ingestion enabled  → passed
audit log ingestion disabled → failed
setting null or missing      → indeterminate (evidence_unavailable)
```

### CIS 4.1 — Devices without a compliance policy marked not compliant

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
secureByDefault and scheduled actions on → passed
either setting off                       → failed
one setting off, the other missing       → failed
either setting null or missing           → indeterminate (evidence_unavailable)
```

### CIS 5.1.2.2 — Third-party integrated apps not allowed

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
allowedToCreateApps false           → passed
allowedToCreateApps true            → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.2.3 — Non-admin users cannot create tenants

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
allowedToCreateTenants false        → passed
allowedToCreateTenants true         → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.3.1 — Dynamic group for guest users

A dynamic group's rule must select guests (userType -eq "Guest") without an
-or or -not that widens or negates it.

Current fixtures verify:

```text
guest rule present           → passed
no guest rule                → failed
guest clause -or Member      → failed
guest clause negated by -not → failed
no data                      → indeterminate (evidence unavailable)
```

### CIS 5.1.3.2 — Users cannot create security groups

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
allowedToCreateSecurityGroups false → passed
allowedToCreateSecurityGroups true  → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.4.1 — Device join restricted

Migrated to the new statuses (TEAM-018). The collector reads `azureADJoin.allowedToJoin`, because Graph doesn't return `allowedUsers`. The policy checks its `@odata.type`, the same way 5.1.4.4 handles `registeringUsers`.

Current fixtures verify:

```text
enumerated membership (selected users/groups) → passed
no membership (no one can join)               → passed
all users membership                          → failed
type null or missing                          → indeterminate (evidence_unavailable)
type not recognised                           → indeterminate (evidence_unavailable)
```

### CIS 5.1.4.2 — Maximum devices per user limited

The policy passes when the device quota is 20 or less.

Current fixtures verify:

```text
quota 20         → passed
quota 50         → failed
quota not number → indeterminate (evidence unavailable)
no data          → indeterminate (evidence unavailable)
```

### CIS 5.1.4.3 — Global Administrators not added as local admins

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
enableGlobalAdmins false            → passed
enableGlobalAdmins true             → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.4.4 — Local admin assignment limited during Entra join

Migrated to the new statuses (TEAM-018).

An unrecognised membership type returns indeterminate as well as null. This keeps main's earlier behaviour, where an unrecognised type was already "unable to determine". If Microsoft adds a new type, we can't know whether it limits local admin rights, so passing it could be a false pass and failing it a false fail.

Current fixtures verify:

```text
enumerated or no membership        → passed
all users membership               → failed
type null, missing or unrecognised → indeterminate (evidence_unavailable)
```

### CIS 5.1.4.5 — LAPS enabled

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
LAPS enabled                        → passed
LAPS disabled                       → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.4.6 — Users cannot recover BitLocker keys

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
key recovery not allowed            → passed
key recovery allowed                → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.5.1 — User consent to apps disabled

Migrated to the new statuses (TEAM-018). Fails only when `ManagePermissionGrantsForSelf.microsoft-user-default-low` or `ManagePermissionGrantsForSelf.microsoft-user-default-legacy` is assigned, as the benchmark says (TEAM-043). Other entries, such as Teams resource-specific consent (`ManagePermissionGrantsForOwnedResource.*`), don't fail it.

Current fixtures verify:

```text
no policies assigned                       → passed
only an OwnedResource (Teams RSC) policy   → passed
user-default-low assigned                  → failed
user-default-legacy assigned               → failed
legacy plus an OwnedResource policy        → failed
policy list null or missing                → indeterminate (evidence_unavailable)
```

### CIS 5.1.5.2 — Admin consent workflow enabled

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
workflow enabled                    → passed
workflow disabled                   → failed
setting null, missing or wrong type → indeterminate (evidence_unavailable)
```

### CIS 5.1.6.2 — Guest user access restricted

Migrated to the new statuses (TEAM-018).

Current fixtures verify:

```text
limited or most restrictive role → passed
same as members or other role    → failed
role id null or missing          → indeterminate (evidence_unavailable)
```

### CIS 5.1.6.3 — Guest invitations limited

Migrated to the new statuses (TEAM-018). The benchmark asks for adminsAndGuestInviters "or more restrictive", so `none` also passes.

Current fixtures verify:

```text
adminsAndGuestInviters          → passed
none (most restrictive)         → passed
any other value                 → failed
setting null, missing or empty  → indeterminate (evidence_unavailable)
```

### CIS 5.2.2.2 — MFA for all users

An enabled Conditional Access policy must require MFA for all users and all
apps, with no grant that lets users skip MFA and no exclusion other than
Microsoft Rights Management Services. If every such policy excludes users,
the result needs review.

Current fixtures verify:

```text
MFA for all users, no exclusions        → passed
only Rights Management excluded         → passed
one policy excludes an app, another not → passed
another app excluded                    → failed
apps excluded by filter                 → failed
Rights Management and another excluded  → failed
MFA OR compliant device                 → failed
break-glass account excluded            → indeterminate (needs review)
no data                                 → indeterminate (evidence unavailable)
```
### CIS 5.2.2.9 — Managed devices required for authentication

To pass, at least one enabled Conditional Access policy must require a managed (compliant) device as a grant control for all users across all cloud applications, with no exceptions.

Current fixtures verify:

```text
at least one qualifying policy with no exclusions             → passed
no policies require a compliant device for all users and apps → failed
at least one qualifying policy with exclusions                → indeterminate (needs_review)
includeUsers isn't an array                                   → indeterminate (evidence_unavailable)
```
### CIS 5.2.2.12 — Ensure device code sign-in flow is blocked

To pass, at least one enabled Conditional Access policy must block device code sign-in flow with no exceptions.

Current fixtures verify:

```text
an enabled CA policy blocks device code flow → passed
disabled CA policy                           → failed
CA policy is enabled with exceptions         → indeterminate (needs_review)
includeApplications isn't a list             → indeterminate (evidence_unavailable)
```
### CIS 5.2.3.1 — MFA fatigue protection

The policy checks whether Microsoft Authenticator number matching is enabled, to protect against MFA fatigue.

Current fixtures verify:

```text
number matching enabled with no exclusions  → passed
number matching disabled                    → failed
number matching enabled with exclusions     → indeterminate (needs_review)
number matching set to Microsoft-managed    → indeterminate (needs_review)
number_matching_state.state is missing      → indeterminate (evidence_unavailable)
```

### CIS 5.2.3.2 — Custom banned passwords

The check must be on and the custom list populated. No Password Rule
Settings object fails.

Current fixtures verify:

```text
check on, list populated   → passed
check off                  → failed
check on, list blank       → failed
no settings object         → failed
no data                    → indeterminate (evidence unavailable)
```

### CIS 5.2.3.3 — On-premises password protection

The check must be on in Enforce mode. Audit mode or no Password Rule
Settings object fails.

Current fixtures verify:

```text
check on, Enforce          → passed
check off                  → failed
check on, Audit            → failed
check missing, Audit       → failed
no settings object         → failed
no data                    → indeterminate (evidence unavailable)
```
### 5.2.3.4 — All member users are 'MFA capable'

To pass, all members must have registered MFA methods. Sync accounts without MFA methods should be checked to see if they are exempt.

Current fixtures verify:

```text
every user is MFA capable           → passed
one or more user is not MFA capable → failed
a sync account is not MFA capable   → indeterminate (needs_review)
registration details is empty       → indeterminate (evidence_unavailable)
```
### 5.2.3.6 — System-preferred MFA is enabled

To pass, system-preferred MFA should be enabled for everyone with no exceptions.

Current fixtures verify:

```text
MFA enabled with no excluded groups          → passed
MFA disabled                                 → failed
MFA enabled with one excluded group          → indeterminate (needs_review)
MFA set to Microsoft-managed                 → indeterminate (needs_review)
systemCredentialPreferences.state is missing → indeterminate (evidence_unavailable)
```
### CIS 6.1.3 — Audit Bypass is not enabled on mailboxes

Audit bypass should be disabled on all accounts. A documented exception is required to enable this setting, so this control cannot fail.

Current fixtures verify:

```text
no accounts have bypass enabled → passed
one account has bypass enabled → indeterminate (needs_review)
accounts_with_bypass_enabled is not a list → indeterminate (evidence_unavailable)
bypass counts do not match → indeterminate (evidence_unavailable)
```
### CIS 6.2.1 Block or disable mail forwarding

All forms of mail forwarding should be blocked or disabled. To pass, auto-forwarding should be off on all outbound spam filter policies, and there should be no whitelist or forwarding rules.

Current fixtures verify:

```text
auto-forwarding always off, no forwarding or whitelist rules → passed
whitelist rules enabled                                      → failed
auto-forwarding on                                           → failed
forwarding rules enabled                                     → indeterminate (needs_review)
a non-default policy has auto-forwarding on                  → indeterminate (needs_review)
forwarding_rules is not a list                               → indeterminate (evidence_unavailable)
```
### CIS 6.2.3 — External sender tagging

External sender tagging should be enabled in Outlook settings, with an empty allow list or approved exceptions.

Current fixtures verify:

```text
tagging enabled with empty allow list    → passed
tagging disabled                         → failed
tagging enabled with items in allow list → indeterminate (needs_review)
AllowList is not a list                  → indeterminate (evidence_unavailable)
```
### CIS 6.5.2 — MailTips enabled for end users

MailTips should be enabled for all end users, with the large audience threshold within the recommended limit of 25.

Current fixtures verify:

```text
all tips enabled and threshold <= 25 → passed
one tip type disabled                → failed
all tips enabled and threshold > 25  → indeterminate (needs_review)
threshold is not a number            → indeterminate (evidence_unavailable)
```

### CIS 6.5.3 — Additional storage providers restricted in OWA

Every OWA mailbox policy must set AdditionalStorageProvidersAvailable to false.

Current fixtures verify:

```text
every policy restricts storage              → passed
a policy allows storage                     → failed
one allows storage, another missing setting → failed
policy missing setting                      → indeterminate (evidence unavailable)
no policies                                 → indeterminate (evidence unavailable)
```
### CIS 7.2.8 — External sharing restricted by security group

The policy passes only when external sharing is disabled tenant-wide. When
security groups are set, their membership needs a person to review.

CIS rates this control Manual, so these fixtures run but are not counted in
behavioural coverage.

Current fixtures verify:

```text
external sharing disabled          → passed
sharing enabled, no groups set     → failed
sharing enabled, blank group entry → indeterminate (evidence_unavailable)
sharing enabled, groups set        → indeterminate (needs_review)
allow list missing                 → indeterminate (evidence_unavailable)
```

### CIS 7.2.9 — Guest access expires

Guest access must expire within 30 days. A day count outside SharePoint's
30–730 range can't be the real setting.

Current fixtures verify:

```text
expires after 30 days     → passed
expires after 60 days     → failed
expiration not required   → failed
731 days                  → indeterminate (evidence unavailable)
no data                   → indeterminate (evidence unavailable)
```

### CIS 7.2.10 — Reauthentication with verification code

Reauthentication must be required within 15 days. A day count outside
SharePoint's 1–365 range can't be the real setting.

Current fixtures verify:

```text
every 15 days             → passed
every 30 days             → failed
reauthentication off      → failed
366 days                  → indeterminate (evidence unavailable)
no data                   → indeterminate (evidence unavailable)
```
### Essential Eight E8-AC-1.1 — Application Control deployed and enforced

Passes when application control is enforced by at least one policy and is enforced tenant-wide.

Current fixtures verify:

```text
policy enforced and assigned with no exclusions → passed
policy enforced and assigned with no exclusions → indeterminate (needs_review)
policy exists but is not enforced               → failed
policy exists but is not assigned               → failed
policy trusts on reputation alone               → failed
assignment scope is unknown                     → indeterminate (evidence_unavailable)
```
### Essential Eight E8-BAK-1.1 — Regular backups

Passes when Exchange, SharePoint, and OneDrive for Business are covered
by an active protection policy, each has produced a restore point within the last 24 hours, at least one restore session has been recorded within the last 12 months, and membership in the three backup admin roles is limited to an appropriate set of users (five or less).

There is no fail outcome: a missing backup check or too many backup admins needs a person to judge.

Current fixtures verify:

```text
active protection, recent restore point, completed restore session, and 3 backup admins             → passed
no active protection policy for OneDrive                                                            → indeterminate (needs_review)
six backup admins                                                                                   → indeterminate (needs_review)
protection_policies is not a list                                                                   → indeterminate (evidence_unavailable)
```
### Essential Eight E8-MAC-1.1 — Macros disabled

Passes when the VBA Macro Notification Setting is disabling macros across Word, Excel and PowerPoint, across all devices and users.

Current fixtures verify:

```text
macros disabled across all apps and devices → passed
macros disabled with exclusions             → indeterminate (needs_review)
macros disabled for groups only             → indeterminate (needs_review)
macros enabled                              → failed
VBA macro policy switched off for one app   → failed
macros disabled, with no assignments        → failed
VBA macro settings missing for one app      → indeterminate (evidence_unavailable)
```
### Essential Eight E8-MAC-1.2 — Internet macros blocked

Passes when "Block macros from running in Office files from the Internet" setting is enabled across Word, Excel and PowerPoint, across all devices and users.

Current fixtures verify:

```text
internet macros blocked across all apps and devices → passed
macros blocked with exclusions                      → indeterminate (needs_review)
macros blocked for groups only                      → indeterminate (needs_review)
macros enabled                                      → failed
macros blocked, with no assignments                 → failed
internet macros settings missing for one app        → indeterminate (evidence_unavailable)
```
### Essential Eight E8-MAC-1.3 — AMSI scanning for Office macros

Passes when AMSI macro scanning is enabled for Microsoft Office Macros, across all devices and users.

Current fixtures verify:

```text
AMSI scanning enabled across all apps and devices → passed
AMSI scanning enabled with exclusions             → indeterminate (needs_review)
AMSI scanning enabled for groups only             → indeterminate (needs_review)
macros enabled                                    → failed
AMSI macro scanning is disabled                   → failed
AMSI macro scanning enabled, with no assignments  → failed
children array is missing from settings           → indeterminate (evidence_unavailable)
```
### Essential Eight E8-MAC-3.1 — Signed macros only

Passes when the VBA Macro Notification Setting is set to "Disable all except digitally signed macros" across Word, Excel and PowerPoint, across all devices and users.

Current fixtures verify:

```text
VBA policy set to signed macros only across all apps and devices → passed
VBA policy set to signed macros only with exclusions             → indeterminate (needs_review)
VBA policy set to signed macros only for groups only             → indeterminate (needs_review)
macros enabled                                                   → failed
VBA policy set to signed macros only, with no assignments        → failed
VBA policy switched off for one app                              → failed
VBA policy settings missing for one app                          → indeterminate (evidence_unavailable)
```

### Essential Eight E8-MFA-2.1 — MFA enforcement

The policy checks whether qualifying Conditional Access policies enforce MFA for privileged users or all users across Microsoft 365 services.

Current fixtures verify:

```text
MFA enforced for all users and apps                  → passed
MFA policy does not cover all apps                   → failed
MFA enforced for all users and apps, with exclusions → indeterminate (needs_review)
MFA enforced for all apps and some users             → indeterminate (needs_review)
missing policies list                                → indeterminate (evidence_unavailable)
missing targets_all_apps value                       → indeterminate (evidence_unavailable)
```

### Essential Eight E8-POS-1.1 — OS patches within timeframe

Every Windows Update for Business ring must have updates active within 14
days (deferral + deadline + grace period), set a deadline and not be paused.

Current fixtures verify:

```text
every ring within 14 days     → passed
a ring takes 15 days          → failed
a ring sets no deadline       → failed
a ring has no pause flag      → indeterminate (evidence unavailable)
no update profile             → indeterminate (evidence unavailable)
```
### Essential Eight E8-PRIV-1.1 — Restrict admin privileges

Passes when there are 1-5 cloud-only administrators, ensuring that administrative privileges are restricted to an appropriate set of users.

Current fixtures verify:

```text
two cloud-only admins → passed
six synced admins     → failed
one synced admin      → failed
six cloud-only admins → failed
missing admins        → indeterminate (evidence_unavailable)
missing sync flag     → indeterminate (evidence_unavailable)
```

---

## Running Locally

From the `engine/` directory, activate the project virtual environment and
install development dependencies:

```bash
source .venv/bin/activate
python -m pip install -e ".[dev]"
```

Ensure OPA is available:

```bash
opa version
```

Run behavioural verification:

```bash
python -m scripts.validate_engine
```

Run framework unit tests:

```bash
pytest --tb=line   tests/test_compliance_validator.py   tests/test_compliance_coverage.py   tests/test_validate_engine.py
```

Run the existing structural wiring tests:

```bash
pytest --tb=line tests/test_wiring.py
```

Run static type checking:

```bash
mypy \
  validation \
  scripts/validate_engine.py \
  tests/test_compliance_validator.py \
  tests/test_compliance_coverage.py \
  tests/test_validate_engine.py
```

Run Pylint:

```bash
pylint \
  validation \
  scripts/validate_engine.py \
  tests/test_compliance_validator.py \
  tests/test_compliance_coverage.py \
  tests/test_validate_engine.py
```

---

## Example Output

A successful verification run currently looks similar to:

```text
AutoAudit Compliance Engine Verification
========================================

PASS  1.1.3 - Three global administrators configured
PASS  1.1.3 - Only one global administrator configured
PASS  1.1.3 - Five global administrators configured
PASS  5.2.3.1 - MFA number matching enabled
PASS  5.2.3.1 - MFA number matching disabled
PASS  E8-MFA-2.1 - MFA enforced for all users and all cloud apps
PASS  E8-MFA-2.1 - No MFA policies configured

Fixtures executed: 7
Passed:            7
Failed:            0

Ready automated controls:   79
Behaviour-tested controls:  3
Behavioural coverage:        3.8%
```

If a fixture does not match the real policy result, the runner reports the
difference and exits with a non-zero status.

Example:

```text
FAIL  1.1.3 - Five global administrators configured
      Expected compliant: True
      Actual compliant:   False
```

This allows the same runner to act as a CI gate.

---

## CI Integration

The verification framework is integrated into the Engine GitHub Actions workflow
as a dedicated compliance verification job.

The CI job:

1. checks out the repository;
2. sets up Python;
3. installs engine development dependencies;
4. installs the OPA CLI;
5. runs framework unit tests;
6. runs the behavioural verification framework.

Because `validate_engine.py` returns a non-zero exit status when verification
fails, incorrect policy behaviour causes the CI job to fail.

This allows behavioural regressions to be detected before changes are merged.

The framework therefore complements existing AutoAudit CI checks:

```text
Structural engine validation
        +
Behavioural policy verification
        =
stronger compliance-engine assurance
```

---

## Existing Structural Tests vs Behavioural Verification

The verification framework does not replace `tests/test_wiring.py`.

The existing structural checks validate relationships such as:

- policy files existing;
- collectors being registered;
- package names matching expected paths;
- metadata consistency;
- duplicate control IDs;
- orphaned policies or collectors.

The behavioural framework answers a different question:

> Given known input data, does the policy make the correct compliance decision
> and return that decision in the expected result structure?

Both layers are required for stronger confidence in the compliance engine.

---

## Current Limitations

The framework currently has several intentional limitations:

- Behavioural coverage is still low relative to the full set of ready automated
  controls.
- Fixtures must currently be authored manually.
- Coverage is reported at control level rather than scenario or branch level.
- The result contract validates the common top-level fields but does not enforce
  control-specific `details` schemas.
- The framework executes policies through the local OPA CLI rather than the
  runtime OPA REST service.
- There is currently no dashboard or persistent historical coverage tracking.

These limitations do not prevent the framework from being used. They represent
opportunities for future contributors to extend the verification capability.

---

## Recommended Future Improvements

Future contributors may extend the framework by:

- adding behavioural fixtures for additional ready automated controls;
- adding edge-case fixtures for existing controls;
- defining optional control-specific result schemas;
- producing JSON or Markdown verification reports as CI artifacts;
- tracking behavioural coverage changes between pull requests;
- enforcing a minimum behavioural coverage threshold once sufficient baseline
  coverage exists;
- adding fixture schema validation;
- adding changed-policy-aware execution for faster CI;
- expanding verification to additional benchmarks as AutoAudit grows.

The preferred expansion path is to increase coverage through fixtures without
changing the underlying runner unless a genuine new framework requirement is
identified.

---

## Design Principles

The framework was built around the following principles:

1. **Policy-agnostic execution**
   The runner should not contain control-specific policy paths or queries.

2. **Metadata-driven discovery**
   Existing AutoAudit metadata should remain the source of truth for locating
   policies.

3. **Version-aware identity**
   Controls are identified by framework, benchmark, version, and control ID
   rather than control ID alone.

4. **Fixture-driven extensibility**
   Adding verification for a new control should normally require only new
   fixture data.

5. **Real policy execution**
   Tests execute the actual Rego policy through OPA instead of recreating policy
   logic in Python.

6. **Separation of structure and behaviour**
   Existing wiring tests remain responsible for structural consistency, while
   this framework validates behavioural correctness.

7. **CI-enforceable failures**
   Verification failures must produce a non-zero exit code so policy regressions
   can be blocked in CI.

---

## Summary

The Compliance Engine Verification Framework provides AutoAudit with a reusable
mechanism for continuously checking the behavioural correctness of its
compliance policies.

Rather than only confirming that policies are present and correctly wired, the
framework verifies that real Rego policies:

- receive known inputs;
- produce the expected compliance decisions;
- return a valid AutoAudit result structure;
- remain verifiable as the policy catalogue evolves.

Future contributors can expand behavioural coverage primarily by adding
fixtures, allowing the verification capability to grow alongside AutoAudit
without requiring repeated changes to the core framework.
