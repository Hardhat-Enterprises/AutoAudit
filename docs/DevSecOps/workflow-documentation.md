# GitHub Actions Workflow Documentation

Reference for anyone picking up the project who wants to understand what runs in `.github/workflows/`, when it runs, and why.

---

## Naming Convention

Workflow files use a prefix to group them by purpose:

| Prefix | Purpose |
|---|---|
| `ci.` | Code quality checks on PRs and pushes to main |
| `ops.` | Scheduled or operational jobs not tied to code review |
| `pr.` | PR metadata management |

---

## CI Workflows

| Workflow | Watches |
|---|---|
| `ci.backend-api.yml` | `backend-api/**` |
| `ci.frontend.yml` | `frontend/**` |
| `ci.engine.yml` | `engine/**` |
| `ci.security.yml` | `security/**` |

### When they run

Each workflow triggers on pull requests and pushes to `main`, but only when files inside its watched directory changed. If a PR only touches `frontend/`, the backend, engine, and security workflows never start and do not appear in the Actions tab.

The weekly schedule bypasses path filtering and runs everything regardless.

### Jobs

When triggered, two jobs run in parallel:

**`analyze`** runs CodeQL static analysis and reports findings to the GitHub Security tab. The backend-api workflow also runs Bandit inside the same job as a Python-specific check.

**`run-lint`** runs Super Linter across changed files. Several linters are disabled to keep it focused on the languages used in each area.

### PR status comment

After both jobs finish, a `report` job posts a table on the PR showing which jobs passed or failed with a link to the run logs. On subsequent pushes the comment updates in place.

```
analyze  ─┐
           ├─→  report
run-lint ─┘
```

The report job only runs on PR events, not on push or schedule.

### `ci.security.yml`

The `security/` directory contains the TPRM Scanner from T2 2025 and is no longer actively maintained. The workflow is kept so changes to that directory are still scanned but is not expected to trigger under normal development.

---

## Grype Dependency Scan

Two workflows manage dependency vulnerabilities.

### `ci.grype-whitelist.yml` — the gate

Runs on pull requests and pushes to `main` when `frontend/`, `backend-api/`, `engine/`, the
whitelist, the gate script or the workflow itself change, and weekly on Thursdays 20:37 UTC.
`fail-build: false` allows the scan to defer to the `grype-diff.py` script for decision to
PASS or FAIL.
The [Grype verification write-up](26T3-DEV-BH-002_grype-verification.md), updated 25 November
2026, records that Grype is not a required status check on `main`, so its red result does not
block merging.

See [Dependency checks and automatic updates](sca-setup.md) for Grype, dependency review, Dependabot schedules, and how to read a failure.

1. Grype (via `anchore/scan-action` - pinned version should be regularly updated and kept
   in sync in both grype CI workflows for consistency) scans the repository and writes a
   JSON report.
2. `.github/scripts/grype-diff.py` compares every finding at or above `FAIL_ON_SEVERITY`
   against `grype-whitelist.yaml` and fails the job on anything not covered by an unexpired
   entry. The job summary lists the blocking findings and the report and summary are uploaded
   as the `grype-whitelist-report` artifact.
3. A second scan produces a SARIF covering every severity, uploaded to the Security tab.

The whitelist that counts is the file as checked out. On a pull request that is git's merge of
`main` and the PR, so a PR sees its own whitelist edits and the entries already merged to
`main`. This is by-design: a PR that introduces a vulnerability can whitelist that vulnerability
itself, to pass CI. Whitelist `reason:` exists for transparency and for code reviewers to
approve or deny.

**Policy.** Set in the job's `env` block:

| Variable | Meaning | Default |
|---|---|---|
| `FAIL_ON_SEVERITY` | findings at this severity or above fail | `CRITICAL` |
| `ALLOW_UNFIXED` | severities whose not-fixed findings only warn | `none` |
| `IGNORE_WHITELISTED` | `false` gates whitelisted findings too (audit) | `true` |

We fail on critical only while the product is young, so security does not slow feature
iteration. As the product matures and security moves up in priority, tighten
`FAIL_ON_SEVERITY` to `HIGH` or lower.

Other behaviours:
 - an entry whose `expires` is in the past does not suppress its finding (the summary tags
   it `expired`).
 - a finding more severe than its entry's `severity` always fails (tagged `escalated` as
   this will typically happen if grype has increased the severity of the vulnerability).

### `ops.grype-whitelist-cleanup.yml` — the cleanup

Runs weekly on Saturdays 20:00 UTC. Scans `main`, removes the whitelist entries whose
(vulnerability, package) no longer appears in the scan, and opens a pull request with the
removal. Never adds entries.

### Suggested changes

- **Remove the `paths:` filters.** Today the gate only runs when a PR touches `frontend/`,
  `backend-api/`, `engine/`, the whitelist, the script or the workflow itself, which skips
  various paths with dependencies. Removing paths will ensure the workflow runs on all
  PRs (minimal impact).
- **Make the check required.** Until "Whitelist gate" is a required status check, a red gate is
  advisory (PR can still be merged by reviewer). This **requires** the `paths:` filter to be
  removed for it to work as expected.
- **Security tab reporting.** The security tab currently shows a different set of
  vulnerabilities to the CI reporting. This is by design: the security tab is informative of
  all SEVERITY vulnerabilities in the repo, including whitelisted ones. The gate, inherently,
  hides this information within the whitelist. Changing this behaviour is not recommended.

---

## Ops Workflows

**`ops.collector.yml`** runs the audit engine collector on the `engine-development` branch when changes are pushed there.

**`ops.workflow-cleanup.yml`** runs on a schedule to delete old workflow run history.

**`ops.short-test.yml`** a minimal workflow used to verify cleanup is working. Only triggers when its own file changes.

---

## Other CI Workflows

**`ci.opa-eval.yml`** evaluates OPA policies used by the audit engine. Runs on `engine-development` and on any pull request.

**`ci.validate-alerts.yml`** was intended to validate Prometheus alerting rules under `infrastructure/monitoring/alerts/`. It was left by a previous team member as a conceptual piece and does not do anything meaningful in its current state. Left in place for reference.

---

## Weekly Scheduled Scans

| Workflow | Schedule | Purpose |
|---|---|---|
| `ci.backend-api.yml` | Saturdays 23:32 UTC | CodeQL and lint scan of backend-api |
| `ci.frontend.yml` | Saturdays 23:32 UTC | CodeQL and lint scan of frontend |
| `ci.engine.yml` | Saturdays 23:32 UTC | CodeQL and lint scan of engine |
| `ci.security.yml` | Saturdays 23:32 UTC | CodeQL and lint scan of security |
| `ci.grype-whitelist.yml` | Thursdays 20:37 UTC | Dependency vulnerability gate and Security tab upload |
| `ops.grype-whitelist-cleanup.yml` | Saturdays 20:00 UTC | Removes stale Grype whitelist entries (opens a PR) |
| `ops.workflow-cleanup.yml` | Saturdays 23:32 UTC | Cleans up old workflow run history |

Scheduled runs do not post PR comments.
