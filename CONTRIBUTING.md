# Contributing to Jarvinho

Thanks for helping! Contributions in English or Portuguese are both fine.

## How to start

1. Look for issues labeled `good first issue`.
2. Comment on the issue to say you're working on it.
3. Fork the repo, create a branch, and open a pull request.

## Ground rules

- Keep it simple. Small PRs are reviewed faster.
- Run `flutter analyze` and `flutter test` before opening a PR.
- Never commit API keys or tokens.
- New AI providers go in `lib/core/llm/` and implement `LlmProvider`.
- Be kind. Everyone here is learning.

## Security

Jarvinho handles people's API keys, so every PR is reviewed with security in mind.

- **Found a vulnerability?** Don't open an issue. Report it privately; see [SECURITY.md](SECURITY.md).
- **No new dependencies** without a reason in the PR description. Prefer the Dart/Flutter SDK or a package we already use.
- **No new network hosts.** The app only talks to the AI providers, `api.github.com`, `raw.githubusercontent.com` (language packs), Mozilla's HTTP Observatory (website security check) and the user's own Ollama. A new host needs a reason and a change to the allowlist in `lib/core/`.
- **Keys stay in `flutter_secure_storage`** and are never logged, printed or sent to any host but their own provider.
- **No obfuscated, minified or generated code** without its source, and no code that downloads and runs other code.
- Changes to `pubspec.*`, `android/`, `.github/` or `lib/core/` get an extra-careful review from the code owner.
- CI must pass: analyze, tests, CodeQL, dependency review and secret scan. Workflows from first-time contributors run after a maintainer approves them.
