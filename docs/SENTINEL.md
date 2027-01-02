# Jarvinho Sentinel

Supply-chain defense skill: a permanent guard for a developer's
repositories. It complements the existing Defense Lab, site check
(Mozilla Observatory), OWASP/NIST/MITRE knowledge base, gitleaks,
dependency-review and OpenSSF Scorecard — it does not duplicate them.
What was missing, and Sentinel adds: dependency inventory of any
project, malicious/typosquatting signals, real-risk prioritization,
proven-fix proposals and continuous monitoring after code lands.

## Phases

1. **Inventory / SBOM** — parses `pubspec.lock`, `package-lock.json`,
   `pnpm-lock.yaml`, `Cargo.lock`, `requirements.txt`, `go.mod`;
   exports CycloneDX 1.5 and SPDX 2.3 JSON with purls.
2. **Threat intel** — OSV (`api.osv.dev`, includes GitHub Advisory
   Database and `MAL-` malicious-package advisories), CISA KEV
   known-exploited catalog, ENISA EUVD lookup; offline heuristics for
   typosquatting (edit distance vs popular packages), abandoned
   packages and maintainer changes.
3. **Exploitability intelligence** — findings are ranked by real risk
   (severity, known exploitation, malicious, reachability in supplied
   code, direct vs transitive, fix availability), not just counted:
   "18 known, 3 affect code in use, 1 known-exploited".
4. **Proven fix** — structured proposal with diff, evidence before,
   test command and re-scan proof plan. Malicious packages get a
   removal proposal. Nothing is applied by Sentinel; an explicit
   human authorization naming the proposal is required, and applying
   happens outside Sentinel (or via the supervised task runner with
   its own approval).
5. **Continuous monitoring** — snapshot history (local, capped),
   alerts for new/resolved findings and added/removed components.

## Safety rules

- Sentinel never executes, installs, edits or publishes anything.
- Lockfile and advisory content is untrusted data: sanitized, capped,
  bounded; it can never authorize an action (AI-agent firewall rule).
- Only package name/version/ecosystem leave the device, through the
  app host allowlist (`api.osv.dev`, `www.cisa.gov`,
  `euvdservices.enisa.europa.eu`). Source code never leaves; the
  optional reachability snippet is analyzed locally.
- No critical fix is applied or published without explicit
  authorization.

## Limitations

- Reachability is import/reference matching in supplied code, not full
  call-graph analysis; transitive use can be missed.
- Typosquatting/abandoned/maintainer signals are heuristics — warnings
  to verify, not proof.
- EUVD/KEV enrichment is best-effort; OSV is the primary source.
- Monitoring runs when the user scans; there is no background daemon
  or push alert yet.
- Version-range resolution beyond lockfiles is out of scope.
