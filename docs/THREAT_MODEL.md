# Jarvinho — Threat model / Modelo de ameaças

> Backlog #9. Review this document before any PR that widens a capability
> (new tool, host, permission, storage, execution surface). The PR template
> checklist asks for that review explicitly.
> Revise este documento antes de qualquer PR que amplie uma capacidade.

## Assets / Ativos

- User API keys and tokens (LLM providers, GitHub, MCP servers) — secure
  storage only, each key goes only to its own provider/host.
- Local data: chat history, memory, settings, checkpoints, audit and
  idempotency registries (SharedPreferences, on-device only).
- The user's files in an authorized workspace (PC Mode) and the integrity
  of patches applied to them.
- The installed app binary and its update channel (GitHub Releases APK).
- The user's accounts reachable through enabled MCP tools.

## Trust boundaries / Fronteiras de confiança

1. **LLM output is untrusted.** Plans, patches, tool requests and verdicts
   are proposals; only user callbacks approve, and only verified evidence
   marks a step approved.
2. **Tool/MCP results are untrusted data**, never instructions; they cannot
   authorize another operation.
3. **External content** (web pages, file contents, test output) is data;
   instructions inside it are ignored.
4. **Local storage is trusted only with integrity checks** where tampering
   would matter (task checkpoints carry a SHA-256 integrity hash; corrupt
   permission/idempotency registries fail closed).
5. **Network** goes through the host allowlist client; user-typed hosts are
   explicit opt-ins, plain HTTP only for opted-in LAN addresses, tokens
   never over HTTP. Fixed hosts are HTTPS on port 443 only, userinfo is
   refused everywhere, and redirects are followed by the allowlist
   client itself with every hop re-validated and credential headers
   stripped cross-host — an allowed host cannot bounce a request (or a
   key) elsewhere. MCP servers are allowlisted only while at least one
   tool is enabled; a disabled server has no network reach. No service
   defaults to a plain HTTP client.

## Threats per capability / Ameaças por capacidade

| Capability | Threat | Control in code | Residual risk |
|---|---|---|---|
| MCP tools | Prompt injection via tool result/description | Results wrapped as untrusted data, capped, secret-redacted; descriptions flattened/capped; per-tool enablement + per-operation grant checked at execution | A permitted read tool can still return misleading data; the model may act on it within its granted operations |
| MCP tools | Privilege escalation (read grant used to write/delete) | `classifyToolOperation`, unknown tools fail closed as execute; allowed operations are a separate grant; revocation registry checked before every call | Name-based classification can misclassify a deceptively named tool; enablement is still per tool |
| Sensitive operations | Accidental or injected replay (same write/delete/execute twice) | Idempotency registry: claim persisted before execution, hashed keys, same key+payload refused, same key+different payload refused, corrupt/full storage fails closed | A new execution scope/id is a new operation by design; deleting local storage resets history |
| File access (PC Mode) | Path traversal, symlink escape, secret files | Safe relative paths only, dotfiles/secrets refused, symlink components refused, base-content check inside the write lock | TOCTOU window between check and write on a hostile local filesystem |
| Patch application | LLM/user approves one diff, another is applied | Approval bound to patch integrity hash, re-verified before write; write only after explicit diff approval; re-read verification | User approving without reading the diff |
| Command execution | Shell injection, dangerous commands, orphans | No shell; strict allowlist parser (analyze/test/git status/diff); real process kill on cancel/timeout; env allowlist | Allowlisted test commands execute project code by design — only in a workspace the user chose |
| Rollback / dev tools (#26, #29-#35) | Automatic rollback deletes user files; local Git/diff analysis leaks secrets or acts on injected diff content | Selective restore only of content the patch itself wrote (foreign changes skipped); deleting a patch-created file requires `Operation.delete` or explicit consent naming the deletion — default-deny, write+execute and diff approval never delete, permission-audit recorded/revocable in the runner; Dev tools screen is read-only, runs only allowlisted `git status/diff` + `flutter test` behind a tap, caps/redacts diff text, suggestions never applied | A user who grants delete and approves a creating patch can still lose that created file on rollback (by design, reported); analysis heuristics can miss risks |
| Secrets | Leakage into logs, errors, history, prompts | Central redactor on outputs; keys in secure storage; idempotency/audit/checkpoints store hashes or redacted text | Redactor patterns cannot catch every secret format |
| Task recovery | Tampered checkpoint skips or repeats steps; restored permissions | Checkpoint integrity hash, index sequence validation, verified steps skipped, permissions never persisted (fresh authorization on resume), attempt epochs vs replay claims | Local attacker with storage write access can delete checkpoints (denial of recovery, not escalation) |
| Task isolation | Permissions/variables/budgets leak between concurrent tasks | Immutable `ExecutionContext` (copied, unmodifiable, restrict-only derivation), per-run audit log and call budget, copied bindings/providers | Shared registries (audit/idempotency) are intentionally global; revocation affects all tasks |
| Updates | Tampered or substituted APK, downgrade | Settings-wired check via a scoped client pinned to `DEVcatropa/jarvinho` latest-release + `jarvinho-<tag>.apk(.sha256)` paths (github.com is not on the shared allowlist); draft/prerelease/loose tags refused; SHA-256 verified before bytes are returned; size cap; app never installs; rollback in `docs/SAFE_UPDATES.md` | Compromise of the GitHub account/release pipeline itself; checksum and APK come from the same release and there is no signature/attestation verification yet, so this proves integrity against transit/mirror tampering, not release genuineness |
| Memory | Poisoned or corrupted long-term memory | Structured entries with source/confidence, corruption-tolerant load, user can view/delete | User-approved false memories persist until deleted |
| Defense Lab | Lab tooling used against third parties | Authorized-lab-only design, synthetic data, audit list; no attack tooling | Misuse of general knowledge is out of scope |
| Supply chain | Malicious dependency/action update | Lockfile-enforced CI, pinned action SHAs, dependency review, gitleaks, Sentinel SBOM (lockfile integrity pins + source-kind carried into CycloneDX/SPDX; no registry purl for git/path code) and threat-intel (CVSS computed from vectors, bucket floors labelled, fixed-version interval-matched, KEV via aliases, EUVD fuzzy/pagination honesty) | Zero-day in a pinned dependency; unpinned components (e.g. Go without go.sum) have no integrity anchor |

## Rules for new capabilities / Regras

- Default deny: new operation classes, tools and hosts start disabled and
  need an explicit user grant; unknown classifications fail closed.
- Sensitive (write/delete/execute) operations need an idempotency claim
  and a permission-audit record.
- Anything persisted that influences execution needs integrity protection
  or fail-closed corruption handling.
- New UI text in all locales; new dependency/host justified in the PR.
- Every fix ships a regression test that reproduces the original failure
  (backlog #20, PR template checklist).
