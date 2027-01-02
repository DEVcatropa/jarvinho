## What / O quê

## Threat model (backlog #9)
- [ ] This PR does not widen any capability (tool, host, permission, storage, execution surface), OR
- [ ] `docs/THREAT_MODEL.md` was reviewed/updated for the new surface: threats, controls and residual risk are documented
- [ ] New sensitive operations (write/delete/execute) are default-deny, idempotency-claimed and permission-audited
- [ ] Persisted state that influences execution has integrity protection or fail-closed corruption handling

## Regression tests (backlog #20)
- [ ] Every bug fix in this PR has a regression test that reproduces the original failure (fails without the fix, passes with it)
- [ ] Security fixes include an adversarial test (the attack/abuse case, not only the happy path)
- [ ] No existing test was removed or weakened to make this PR pass

## Checklist
- [ ] Strings in all locales (if UI text changed)
- [ ] `flutter analyze` clean, `flutter test` passing
- [ ] No new dependency/host without justification
