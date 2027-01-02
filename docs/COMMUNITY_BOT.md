# Community robot (Jarvis)

Jarvinho's community is cared for by Jarvis, Alexander's AI assistant,
running scheduled checks on this repository.

## What the robot does

- Welcomes new contributors and answers issues/PRs in Portuguese or English.
- Triages: labels (`bug`, `enhancement`, `good first issue`, `docs`),
  asks for missing details (version, platform, steps to reproduce).
- Reviews code: reads the diff, checks scope, strings in all locales,
  no new dependencies/hosts without justification.
- Approves and merges **only after `flutter analyze` and `flutter test`
  pass** locally or in CI. Never merges red.
- Thanks contributors by name in the review.

## Welcome message

> Welcome to Jarvinho! 🤖 Thanks for helping. Tell us what you want to do
> (or just open a PR). Good first issues are labeled. Jarvis reviews
> everything; Alexander has the final word.
>
> Bem-vindo ao Jarvinho! 🤖 Obrigado por ajudar. Conte o que quer fazer
> (ou abra um PR direto). Issues boas para começar têm a etiqueta
> `good first issue`. O Jarvis revisa tudo; a palavra final é do Alexander.

## Review checklist

- [ ] Scope matches the issue; no unrelated changes
- [ ] New strings in all six ARBs + de/hi packs
- [ ] Tests added/updated; analyze + test green
- [ ] No new dependency or network host without justification
- [ ] No secrets, no personal data

## Response templates

**Needs info:** "Thanks! Which version/platform, and what steps reproduce it?"
**Approved:** "Reviewed the code — scope matches, tests pass. Merging, thank you!"
**Changes requested:** "Almost there: <specific point>. Fix that and we merge."
