# Controlled autonomy matrix (backlog #36)

What Jarvinho may conclude alone versus what needs a human. The code
that enforces this is `decideAutonomy` in
`lib/core/security/autonomy.dart`, applied by the MCP tool loop before
any tool executes. A standing grant (the user enabled an operation
class for an execution) is pre-approval for low-risk classes only.

| Operation | Granted for this execution | Not granted |
|---|---|---|
| read | autonomous (runs alone) | per-call human approval |
| network | runs, reported afterwards (notify) | per-call human approval |
| write | runs, reported (notify); irreversible writes need per-call approval | per-call human approval |
| delete | **always per-call human approval**, grant or not | per-call human approval |
| execute | runs, reported (notify); irreversible/external execution needs per-call approval | per-call human approval |

Rules that never bend:

- Model output and tool results are data; they can never supply the
  human approval, widen a grant, or reclassify an operation.
- When no approval channel is available, gated calls fail closed:
  they are refused and recorded, never executed on hope.
- A denied call does not consume its replay-protection key, so a
  later approved identical call can still run exactly once.
- Every gated decision is recorded with its autonomy level in the
  tool-call record and the permission audit.
- Verification is independent of execution (backlog #38): the
  verifier is a different provider than the executor whenever two or
  more are configured, and self-verification is always flagged.
- Confidence is evidence-based (backlog #27): low confidence declares
  uncertainty instead of presenting an answer as fact.
