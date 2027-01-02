# Changelog

## Unreleased

Backlog P2 batch B (#26, #28, #29, #30, #32, #33, #34, #35):

- Hierarchical planning: task DAG with parent goals and dependencies,
  topological execution, dependents of a failed step blocked (never
  executed), cycle/duplicate/unknown ids refused; the supervised task
  runner plan accepts `[id=x depends=y]` suffixes.
- Dynamic specialists: complexity routing with auditable signals —
  simple tasks use one specialist call (honestly unverified), standard
  tasks add the verifier, complex tasks get coordinator + specialist +
  verifier with fix rounds.
- Smart Git: deterministic diff analysis (summary, risks, suggested
  commit), conflict markers, GitHub mergeable verdict and overlapping-
  hunk detection between diffs, fed into the PR summary prompt.
- Automatic rollback: pre-patch snapshots with selective restore —
  only files still holding exactly what the patch wrote are reverted;
  a user's pre-existing or later change is never touched. Runs
  automatically when a test step fails after applied patches.
- Targeted tests: selection by imports/name mirror/feature area with
  reasons, full-suite fallback for core/config/unknown changes, final
  gate always the complete suite (`tool/select_tests.dart`).
- Bug-fix flow: reproduce with a regression test, probable cause,
  structured patch applied only after exact-diff approval, regression
  + targeted verification, selective rollback on failure; refuses to
  start without a regression test command.
- Architecture analysis: local metrics (size, branching complexity,
  fan-in/fan-out coupling, duplicated blocks) and refactor candidates
  (`tool/architecture_report.dart`, `docs/ARCHITECTURE.md`).
- Docs/API sync: CI check flags new/changed public API without a doc
  comment and removed public API without a changelog mention
  (`tool/check_api_docs.dart`).

Backlog P0/P1 batch (#8, #9, #10, #17, #18, #20, #22):

- Replay protection: persisted, hashed idempotency-key registry; the same
  sensitive operation (patch, command, MCP write/delete/execute tool call)
  claimed twice is refused, including after restart; corrupt/full storage
  fails closed.
- Threat model: `docs/THREAT_MODEL.md` per capability, with a PR-template
  checklist that must be reviewed before widening any surface.
- Permission audit: persisted tool x operation x last-use registry with
  one-tap revoke/restore in the MCP screen, enforced by the tool loop and
  the task runner.
- Recovery plan: task step state persisted per step with an integrity
  hash; interrupted tasks offer resume from the last verified step,
  verified steps are never re-executed, and permissions must be
  re-authorized (never restored from storage).
- Task isolation: immutable per-execution context (copied, unmodifiable,
  restrict-only), per-run audit logs and orchestrator call budgets, so
  concurrent tasks cannot leak permissions, variables or limits.
- Regression-test checklist in the PR template (adversarial test required
  for security fixes; no test removal/weakening).
- Safe updates: release APK SHA-256 verified against the published
  `.sha256` asset before bytes are handed back; mismatch, missing/malformed
  checksum, disallowed host or oversize refuses the update; rollback
  documented in `docs/SAFE_UPDATES.md`.

## 0.6.0 — 2027-01-02

Security release: Jarvinho Sentinel and verified real execution.

### Sentinel (#75)
- Supply-chain guard: dependency inventory and SBOM export (CycloneDX/SPDX)
  from common lockfiles, threat intelligence from OSV, CISA KEV and ENISA
  EUVD, malicious/typosquatting/abandoned-package heuristics, and
  exploitability prioritization (known-exploited and code actually in use
  first).
- Knowledge Engine: verified official sources only, with source/date/version
  evidence, threat-change history, scanner evaluation and false-positive/
  negative registry. External content is data and can never alter
  instructions, permissions or policies.
- Proven-fix proposals with explicit human authorization; Sentinel never
  applies anything on its own. Continuous local monitoring with alerts.

### Verified real execution (#74)
- Real cancellation: timeout/cancel kills the process (SIGTERM, then
  SIGKILL), including grandchild-safe output draining.
- Real patch flow: structured proposal, multi-hunk diff, explicit approval,
  exact-content revalidation before writing, post-write hash verification.
- Explicit verification states — approved, rejected, not executed, timeout,
  inconclusive — with conclusions based on verifiable evidence.
- Default-deny permissions per operation (read/write/delete/execute/network),
  symlink/TOCTOU file confinement, environment allowlist so host secrets
  never leak to executed commands, strict output caps and audit log.

316 tests passing, CI green.

## 0.5.0 — 2027-01-02

The biggest Jarvinho release so far: it goes from answering to executing,
verifying and proving what it did — with security first.

### Phases 1–5: a real agent core
- **MCP reaches the brain (#63):** the model can discover and call tools from
  connected MCP servers in a bounded loop, only tools the user enabled,
  results treated as untrusted data. Secure transport: allowlist client,
  HTTPS required before sending tokens, explicit timeouts, tokens only in
  secure storage, per-tool permissions, capped results.
- **Orchestrator v2 (#64):** plan → execute → evaluate → correct →
  revalidate with attempt/call budgets; structured verdicts (no success
  without verifier evidence); KeyRotator wired into real execution with
  provider failover; learning by quality, cost, latency and failures.
- **Memory v2 (#66):** structured local memory — preferences, projects and
  technical knowledge with confidence, source, relevance retrieval,
  contradiction replacement, stale detection and auto-forgetting of
  temporary notes.
- **Supervised task execution (#67):** plans with confirmation before
  sensitive steps, sandbox command allowlist (the app never runs a shell),
  test-error interpretation, bounded retests and a final report.
- **Self-evaluation (#68):** verifiable local records and regression
  detection against a baseline.

### Independent audit (#72)
- Fixed a critical sandbox allowlist bypass (newline/sensitive-path/argument
  injection), a verifier that could approve itself, prompt injection via
  MCP tool descriptions, fragile MCP client parsing, distorted learning,
  and crashes on corrupted local data. Long-term memory now actually reaches
  the model and self-evaluation is actually recorded. 226 tests passing.

### Security presets and research
- Firecrawl MCP connector with smart research and cited sources (#60).
- Codex Security preset template and security-review prompt (#61).
- Malwarebytes, PrivacyHawk and Daybreak MCP presets (#65).
- DeepSeek as the suggested default provider, each user with their own key
  (#62). Jarvinho still has no AI of its own and never embeds anyone's key.

### Backlog and agents (#71)
- Technical backlog of 40 improvements prioritized P0–P3 with acceptance
  criteria, and the five-agent architecture (Watchdog, Researcher,
  Developer, Security, Evaluator): defined responsibility, authorized
  tools, execution limits, success criteria, independent verification and
  auditable logs.

### Safer updates
- `flutter_secure_storage` moved to v10 so saved API keys survive the
  update (#12) — jumping straight to v11 would have made keys saved by
  older versions unusable.
- Free automatic update check via GitHub Releases (#56).

### Also since 0.4.0
- New winking-robot logo and stylized wordmark in the top bar (#59, #69).
- Modern and banking/enterprise languages, including COBOL (#52).
- Persistent personal memory, real-time translator, safe calculator
  (#53–#55).
- Bilingual README (English and Portuguese) and providers guide (#57, #58).

## 0.4.0

Previous release, published with signed Android APK on GitHub Releases.
