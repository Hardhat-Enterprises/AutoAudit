# Code Review Guidelines

## Vulnerabilities (the Grype gate)

Every pull request runs the Grype whitelist gate (`ci.grype-whitelist.yml`). It scans the
repository's dependencies and fails when a **critical** finding is not covered by an entry in
`grype-whitelist.yaml`. Findings covered by an unexpired entry pass (i.e. we explicitly
and transparently allow certain vulnerabilities into the repository fora given reason).

### Policy

1. **Prefer not to merge with a red Grype check.** A red check means the change introduces, or
   fails to address, a flagged dependency vulnerability.
2. **If the check is red, the reviewer should request changes:**
   - **patch the vulnerability** — bump the affected package to the fixed version shown in
     the "Fixed in" column of the check summary (preferred), or
   - **whitelist it** — add an entry to `grype-whitelist.yaml` with a reason why it is safe to
     allow and a short-term expiry date (a few weeks is recommended). Allowing a vulnerability
     should have a substantial reason (e.g. upgrading would be disruptive to other areas, or
     the vulnerability is not critically relevant to the way the project uses the dependency).
3. **It is the responsibility of the developer and the code reviewer to use their judgement**
   in picking the right option(s). Once the vulnerable package is bumped, or whitelisted, the
   **check will be green**.

### Why this process

Transparency. Code as documentation. By design, the whitelist is a versioned record of
*who* allowed *what*, *why*, and *when we will come back to it*.

### Whitelist entry template

```yaml
  - vulnerability: CVE-2026-12345        # grype's vulnerability id, exactly as reported
    package: package-name                # grype's package name, exactly as reported
    severity: CRITICAL                   # severity at acceptance, exactly as reported
    reason: "Not reachable from the API, surface is not exposed."
    expires: 2027-01-10                  # an whitelist entry is disabled if it is expired
```
