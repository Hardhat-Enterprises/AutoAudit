# Policy result contract

What a Rego policy returns, and what the worker does with it.

Read this before migrating a policy to the new statuses.

Policies used to return only `compliant: true/false`, with `false` as the default. That meant "we couldn't tell" came out as a fail. This contract adds `status`, so a policy can say passed, failed or indeterminate, and `reason`, so an indeterminate result says why.

## The result object

```rego
result := {
    "status": "indeterminate",        # "passed", "failed" or "indeterminate"
    "reason": "evidence_unavailable", # required when status is "indeterminate", null otherwise
    "message": "No administrative accounts returned; cannot confirm cloud-only admins",
    "details": {"evidence_available": false},
}
```

| Field     | Required                  | Values                                                                 |
| --------- | ------------------------- | ---------------------------------------------------------------------- |
| `status`  | Yes                       | `passed`, `failed` or `indeterminate`                                  |
| `reason`  | Only when `indeterminate` | `evidence_unavailable` or `needs_review`. `null` or left out otherwise |
| `message` | Yes                       | Plain-English summary of the outcome, shown to the user                |
| `details` | Yes                       | Object with the evidence. Use `{}` if there's nothing to show          |

### What each status means

| Status          | Use it when                                                |
| --------------- | ---------------------------------------------------------- |
| `passed`        | The evidence is there and it shows the control is met      |
| `failed`        | The evidence is there and it shows the control is not met  |
| `indeterminate` | The policy can't decide either way (see the reasons below) |

Only return `passed` or `failed` when the evidence is conclusive. If you're not sure, it's `indeterminate`. Only `passed` and `failed` count toward the compliance score.

### Reasons for indeterminate

| `reason`               | Use it when                                                | Example                                                                                     |
| ---------------------- | ---------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| `evidence_unavailable` | The data we need didn't come back, or came back incomplete | The collector returned no mailbox data for 1.2.2                                            |
| `needs_review`         | The data is there, but a person has to judge it            | A user is excluded from the MFA policy in 5.2.2.2, which is only allowed if it's documented |

### Statuses policies don't return

The worker sets these itself, so a policy should never return them:

| Status           | Set by the worker when                                                      |
| ---------------- | --------------------------------------------------------------------------- |
| `not_assessable` | The control is marked `manual` in metadata, so only a person can check it   |
| `skipped`        | The control isn't run in this scan                                          |
| `error`          | Collection or evaluation failed, or the policy didn't return a valid status |

## The default is null, not failed

Every policy keeps a default result, but the default `status` is `null`:

```rego
default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}
```

If none of the policy's rules match, the worker gets `status: null` and records an **error**. That way a gap in the policy shows up as something to fix, instead of looking like the tenant failed.

Missing evidence is not a gap in the policy. Check the evidence first, in an `evidence_complete` rule, and return `indeterminate` with `evidence_unavailable` when it fails, so missing or malformed evidence never falls through to the default.

## How the worker reads the result

This is how the worker reads a policy's result.

| The policy returns                                                                    | The worker saves                    |
| ------------------------------------------------------------------------------------- | ----------------------------------- |
| `status` is `passed` or `failed`                                                      | That status, with a null `reason`   |
| `status` is `indeterminate`, and `reason` is `evidence_unavailable` or `needs_review` | `indeterminate`, with that `reason` |
| `status` is `indeterminate`, and `reason` is missing, `null` or anything else         | `error`                             |
| `status` is `null`, because no rule matched                                           | `error`                             |
| `status` is anything else, like `"pass"` or `"skipped"`                               | `error`                             |
| No `status` field, and `compliant: true`                                              | `passed`                            |
| No `status` field, and `compliant: false`                                             | `failed`                            |
| No `status` field, and `compliant` is missing, `null` or not `true`/`false`           | `error`                             |

The last three rows are for policies that haven't been migrated yet. `true` and `false` work as they do today. A missing or `null` `compliant` used to count as a fail, and is now an error.

Once a policy returns `status`, the worker ignores `compliant`. When you migrate a policy, replace `compliant` with `status` rather than keeping both.

### Reason

The worker saves `reason` on indeterminate results, in `scan_result.reason`. An indeterminate result without a valid reason is saved as an error, like an invalid status, so a missing reason shows up as something to fix. For `passed` and `failed` the worker saves a null `reason`, whatever the policy returns. The database only allows a reason on an indeterminate result.

## Example policy

A made-up control that checks a single setting, `feature_enabled`, and a list of `exceptions`. It shows all three statuses, both reasons, the `evidence_complete` check and the null default.

```rego
package example.control_0_0_0

import rego.v1

default result := {
    "status": null,
    "reason": null,
    "message": "Unable to evaluate this control",
    "details": {},
}

setting := object.get(input, "feature_enabled", null)

exceptions := object.get(input, "exceptions", [])

# Only assess the control when the evidence is there and has the right types.
evidence_complete if {
    is_boolean(setting)
    is_array(exceptions)
}

# The evidence is missing or malformed, so we can't tell.
result := {
    "status": "indeterminate",
    "reason": "evidence_unavailable",
    "message": "Unable to check the setting because it was missing or invalid in the collected data",
    "details": {"evidence_available": false},
} if {
    not evidence_complete
}

result := {
    "status": "passed",
    "reason": null,
    "message": "The feature is enabled",
    "details": {"feature_enabled": true},
} if {
    evidence_complete
    setting == true
    count(exceptions) == 0
}

# Enabled, but with exceptions only a person can judge.
result := {
    "status": "indeterminate",
    "reason": "needs_review",
    "message": "The feature is enabled with exceptions",
    "details": {"feature_enabled": true, "exceptions": exceptions},
} if {
    evidence_complete
    setting == true
    count(exceptions) > 0
}

result := {
    "status": "failed",
    "reason": null,
    "message": "The feature is disabled",
    "details": {"feature_enabled": false},
} if {
    evidence_complete
    setting == false
}
```

Every assessed rule checks `evidence_complete`, so a `passed` or `failed` result always comes from complete evidence. If `feature_enabled` came back as a string, or `exceptions` as something other than a list, the result is `indeterminate` with `evidence_unavailable`. The null default only shows up if a later change leaves a case no rule covers.

## Fixtures

When you migrate a policy, change its fixtures to expect `status`, and `reason` when the status is indeterminate, instead of `compliant`:

```json
"expected": { "status": "indeterminate", "reason": "evidence_unavailable" }
```

Fixtures for policies that haven't been migrated still expect `compliant` and keep working. The fixture check fails if a policy returns both `status` and `compliant`, returns a null `status`, or uses a different field from its fixture, so migrate a policy and its fixtures together. See [compliance engine verification](compliance-engine-verification.md).
