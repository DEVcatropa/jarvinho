# Changelog

## Unreleased

Backlog items 39-43 (long context, autonomy benchmark, costs, smart
fallback, honest UX states):

- Long conversation context (#39): older chat messages are compacted
  locally (extractive, no AI call, no cost) into a persisted,
  provider-neutral summary that pins decisions/preferences verbatim;
  the recent tail stays word-for-word, switching models or restarting
  preserves context, explicit preferences become durable memory, and
  clearing the chat clears the summary.
- Autonomy benchmark (#40): fixed standard suite (one case per routed
  skill) through the orchestrator with a reproducible scorecard —
  verified, autonomous (no correction rounds), unverified claims
  ("completed" without evidence, including verifier-approved answers
  missing required content) and failures counted separately; recorded
  into self-evaluation; runs only on user request from the robot-team
  screen because it spends provider calls.
- Cost management (#41): per-task ledger (calls incl. failures,
  estimated tokens, latency, estimated USD by provider), configurable
  price estimates (not billing truth), budget warning at 80% and a
  hard stop/authorization prompt before exceeding the cap, persisted
  cost history with a daily budget alert.
- Smart fallback (#42): providers ranked before any call by capability
  plus measured quality/success, minus price (weighted by task
  difficulty), latency and unavailability penalties; repeatedly failing
  providers cool down without being excluded; corrections fall back to
  the next provider when the specialist's measured quality is poor;
  DeepSeek got a real skill profile (it previously scored the unknown
  default and was never picked).
- Honest UX states (#43): guarded task-phase machine
  (planning/waiting-for-authorization/executing/verifying/correcting);
  "completed and verified" is reachable only with approved evidence,
  unverified finishes are labelled as such, and the robot-team screen
  shows the live phase, cost report and fallbacks.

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
