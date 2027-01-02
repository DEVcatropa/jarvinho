# Independent audit — phases 1–5 (2027-01-02)

Criteria: test quality, architecture integration, security, autonomy,
stability. Baseline: 210 tests passing; logic coverage 81–100% in phase
files, screens 0%.

## Fixed in this PR (each with a test in test/audit_phases_test.dart)

1. **Sandbox allowlist bypass (critical).** Prefix matching allowed
   `ls\nrm`, `cat ~/.ssh/id_rsa`, `cat .env`, `flutter test $(...)`,
   `git diff --output=file`. Now strict: no shell metacharacters, exact
   commands, safe relative paths only, no dotfiles.
2. **Verifier self-approval.** `parseVerdict` accepted `VERDICT: OK`
   anywhere in the text, including quoted inside issues. Now only the
   first line counts.
3. **Tool-description prompt injection.** Server-controlled descriptions
   and schemas entered the system prompt verbatim and unbounded. Now
   flattened and capped; duplicate tool names deduped.
4. **JSON answers triggering tools.** Any reply containing
   `{"tool":...}` executed a tool. Now a tool request must be the whole
   reply. Tool calls time out (60s) and results are capped in history.
5. **MCP client robustness.** SSE notifications broke parsing, response
   id was not checked, non-map results crashed, `isError` was treated
   as success, tool list/schema unbounded. All fixed; `close()` added.
6. **Learning distortion.** Quality recording double-counted success and
   latency; one sample swung routing. Quality is now separate and the
   bonus shrinks for small samples.
7. **Orchestrator budget/roles.** Budget errors were retried across
   providers; coordinator/verifier could be the weakest provider. Budget
   is checked before each attempt; roles go to next-best providers.
8. **Corrupted local data crashed features.** Memory and self-evaluation
   now skip bad records; memory caps entries/text, generic prefixes
   (`nota:`) no longer delete unrelated memories, context is capped.
9. **Integration gaps.** Long-term memory never reached the chat model
   and self-evaluation was never recorded. Both are now wired
   (chat `contextFor`, orchestrator run recording).

## Known limitations (not fixed here)

- Supervised task runner has no UI/PC companion yet; a confirmed fix is
  proposed but not applied before retest, so a green retest can mislead.
- Orchestrator screen does not wire multi-key rotation (no multi-key UI).
- Tool loop uses JSON-in-prompt, not native provider tool-calling;
  sensitive-tool confirmation is per-tool enablement, not per-call.
- Memory relevance is token overlap, not embeddings; concurrent
  read-modify-write of prefs can still lose a record.
- Screens have no widget tests (0% coverage); provider calls in the
  orchestrator/chat have no timeout of their own.
