## What does this PR do?

<!-- One or two sentences. Link the issue: "Closes #123". -->

## Checklist

- [ ] `flutter analyze` and `flutter test` pass locally.
- [ ] **No new dependency**, or I explain below why it is needed and why a smaller option does not work.
- [ ] **No network calls to new hosts.** If this PR adds a host, I explain why and added it to the allowlist in `lib/core/`.
- [ ] **No secrets:** no API keys, tokens, passwords or real `.env` files, not even in tests.
- [ ] API keys and tokens are never logged, printed or sent anywhere except their own provider.
- [ ] No changes to `android/`, Gradle files, `.github/` or build scripts, or I explain them below.
- [ ] No minified, obfuscated, encoded or generated code without its source.

## New dependencies / hosts / build changes (if any)

<!-- Package name and link, what it is for, who maintains it. Or "None". -->
