<p align="center">
  <img src="docs/brand/jarvinho-wordmark.svg" width="520" alt="Jarvinho: winking robot logo with stylized jarvinho lettering">
</p>

<p align="center">
  <b>An open-source voice assistant for developers — and for beginners.</b><br>
  <a href="https://github.com/DEVcatropa/jarvinho/releases/latest">Download</a> ·
  <a href="https://devcatropa.github.io/jarvinho/">Website</a> ·
  <a href="https://devcatropa.github.io/jarvinho/app/">Use in the browser</a> ·
  <a href="https://github.com/DEVcatropa/jarvinho/discussions">Discussions</a>
</p>

<p align="center">
  <b>English</b> · <a href="README.pt-BR.md">Português (Brasil)</a>
</p>

Talk to the AI you choose, and check on your projects from anywhere. Ask
"did my build pass?", "what's in the new PR?" or "explain this code in
plain words" — and hear the answer. **Bring your own AI:** Jarvinho has
no server and no account; your API keys stay on your device.

Open Jarvinho and a home menu shows everything it can do, one tap each:
chat, plain-language code explanation, GitHub, model comparison, prompt
library, interview practice, camera code, robot team, Defense Lab,
beginner guide, guided AI setup, MCP connectors, **Task execution** and
**Sentinel**. Current release: **v0.6.0** (Sentinel + verified real
execution); the backlog P0/P1 protections below are already on `main`
for the next release. A [docs robot](docs/DOCS_ROBOT.md) refreshes this
page and its previews as features land.

<p align="center">
  <img src="docs/screenshots/home-menu.svg" width="340" alt="Home menu preview: every feature one tap away, including Task execution and Sentinel">
  <img src="docs/screenshots/demo.svg" width="220" alt="Demo: chat, settings, GitHub panel and chat in Japanese">
</p>

<sub>Home-menu preview rendered from the app's current labels/order
(`python3 tool/generate_previews.py`); demo cycles real screenshots.</sub>

> 🚧 Early stage, actively developed. Contributions are very welcome —
> see [Contributing](#contributing) and the
> [good first issues](https://github.com/DEVcatropa/jarvinho/labels/good%20first%20issue).

## Features

### Chat and voice

- 💬 Chat with your AI by text or voice; history is saved on the device,
  answers can be copied or regenerated.
- 🎙️ Speech-to-text and text-to-speech with your device's own voices, at
  no cost, in the app's language. Replies are spoken sentence by
  sentence, at a speed you choose.
- 🗣️ **Voice commands** in Portuguese or English run instead of being
  sent as messages — anything longer is dictated as usual:
  - "abre o guia" / "open guide" · "abre as configurações" / "open settings"
  - "explica esse erro" / "explain this error" · "explica esse código" / "explain this code"
  - "compara os modelos" / "compare the models"
  - "abre a biblioteca de prompts" / "open the prompt library" · "usa o prompt revisão de código" / "use the prompt code review"
  - "abre a câmera" / "open the camera" · "abre a equipe de robôs" / "open the robot team"
  - "abre o laboratório" / "open lab" · "inicia a entrevista" / "start an interview"
  - "resume o PR 28" / "summarize PR 28" · "verifica os builds" / "check the builds"
  - "apaga o histórico" / "clear the history" · "regenera a resposta" / "regenerate the answer" · "para de falar" / "stop speaking"

### Bring your own AI — yes, the AIs already work

Jarvinho already talks to real AIs today. Pick one, paste your key
**once** in the guided setup ("I want to set up an AI"), and start
talking — Jarvinho tests the key, saves it and selects the provider
and model for you. No key? **Demo mode** and a local
**[Ollama](https://ollama.com)** model work with no key at all.
Full plain-language guide: [docs/AI_PROVIDERS.md](docs/AI_PROVIDERS.md).

- 🔌 **DeepSeek** (suggested first in the setup wizard: low-cost, free
  credits on signup — still your own key, pasted once), **Anthropic
  (Claude)**, **OpenAI**, **Google Gemini**, any
  **OpenAI-compatible** server (OpenRouter, LM Studio, Groq…), a local
  model through **Ollama**, or **demo mode** with no key at all. The
  model is your choice.
- ⚖️ **Compare models:** ask every configured AI the same question and
  pick the answer you like.
- 🤖 **Robot team (orchestrator):** a coordinator plans, a specialist
  executes and a verifier checks, routing between your configured AIs,
  rotating/failing over between keys and providers, and learning which
  one does best at each kind of task.
- 🔒 Your keys stay only on your device, in secure storage. Jarvinho
  has no server and no account; messages go straight to the provider
  you chose (or nowhere, with Ollama/demo).

### Developer tools

- 🐙 **GitHub panel:** open pull requests and the latest Actions build
  of the repos you pick. Tap a PR for an AI summary — title, files
  changed, what the diff does — on screen and aloud. Failing builds are
  surfaced with an AI explanation of the likely reason.
- 🐛 **Explain error:** paste a stack trace and Jarvinho detects it and
  offers a plain explanation: cause, where to look, how to fix.
- 📷 **Camera code:** photograph code and ask a vision AI about it.
- 📚 **Prompt library:** ready-made development and security prompts,
  plus your own saved prompts.
- 🎤 **Interview practice:** pick a topic and level, answer by text or
  voice, get a correction and a score per answer and a summary at the end.
- 🧑‍💻 **Many programming languages:** detects and explains modern and
  banking/enterprise code — Python, Java, JavaScript/TypeScript, COBOL
  (incl. CICS), C/C++/C#, Go, Rust, PHP, Ruby, Kotlin, Swift, Dart, SQL,
  PL/I, RPG/ILE, ABAP, JCL, DB2 and more — with plain-language
  translation/modernization help and a banking glossary.
- 🧠 **Local memory:** Jarvinho remembers preferences, projects and
  technical notes on the device only, retrieves what is relevant, and
  replaces contradicted facts instead of piling them up.
- 🌐 **Real-time translator** (voice/text, conversation mode) and a
  **safe calculator** (voice/text, step-by-step plain explanation, no
  `eval`).
- 🔄 **Free update check:** Jarvinho checks GitHub Releases and offers
  the new version; the APK's SHA-256 is verified against the published
  `.sha256` before anything is handed to the installer
  ([docs/SAFE_UPDATES.md](docs/SAFE_UPDATES.md)).

### MCP connectors

- 🔌 **MCP tool loop in chat:** the model can call tools from MCP
  servers **you** enable — per-tool permission, results treated as
  untrusted data that can never authorize an action, size/time caps.
- 🔎 **Firecrawl preset:** internet research inside Jarvinho with
  numbered sources/links; useful results saved to local memory; domain
  and daily-call limits, your key only as a Bearer token, never in a URL.
- 🛡️ **Security presets:** Malwarebytes scam/phishing checks (direct,
  no key), PrivacyHawk data-removal (needs your PrivacyHawk OAuth
  token — no in-app OAuth window yet), and bridge templates for
  Daybreak and Codex Security (they run as local stdio servers, so
  they need your own HTTP bridge; stdio cannot run on a phone).
  Details: [docs/SECURITY_MCP.md](docs/SECURITY_MCP.md).

### For beginners

- 👋 **First-run welcome and beginner guide**, reopenable any time (the
  **?** button, Settings, or "abre o guia"): what the app does, each
  tab and feature, what AI/provider/API key mean, the voice commands,
  and a glossary (PR, build, CI, token, repository) — all in plain words.
- 🗨️ **Plain-language code explanation:** paste code, photograph it, or
  dictate it and say "explica esse código". The answer uses everyday
  words: what it does, what it asks/needs, what you can do next, and
  the hard words explained — spoken aloud when voice is on.
- 🌱 **Beginner mode** (on by default) keeps every answer plain and
  explains technical terms; turn it off in Settings for terse,
  technical replies.
- 🪟 Non-programmer on Windows? See [docs/WINDOWS.md](docs/WINDOWS.md):
  download, the SmartScreen prompt, and first setup step by step.

### Security, defensively

- 🔎 **Security check:** the shield button checks a website you own or
  may test (public headers only, through Mozilla's HTTP Observatory),
  or asks about your system, computer or phone, and shows how to fix
  each weak point.
- 🛡️ **Offline security knowledge base:** excerpts from OWASP, NIST
  publications, MITRE ATT&CK, the Brazilian LGPD and an ethical hacking
  guide, searched on your device, so the AI teaches the steps and names
  its source. [Sources and licenses](assets/knowledge/README.md)
- 🧪 **Defense Lab tab:** authorized, defensive training inside the app —
  acceptable-use acceptance stored on the device, synthetic data only,
  abstract vulnerability-pattern simulation that never executes
  payloads, an isolation self-check and an audit list. Running a full
  lab of your own? [docs/SECURITY_LAB.md](docs/SECURITY_LAB.md)
  describes the architecture: one HTTPS edge (ports 80/443 only), an
  isolated internal network with no egress, OAuth2/OIDC + MFA,
  acceptable-use acceptance and audit, synthetic data only.

- 🛡️ **Sentinel (supply-chain guard):** inventories dependencies from
  common lockfiles, exports an SBOM (CycloneDX/SPDX), checks OSV,
  CISA KEV and ENISA EUVD, flags malicious/typosquatting/abandoned
  packages, and prioritizes by real risk — known-exploited and code
  actually in use first ("18 known, 3 affect code in use, 1
  known-exploited"). It proposes proven fixes with evidence and a
  re-scan plan, but **never applies anything without your explicit
  authorization**. Knowledge comes only from verified official sources,
  recorded with source/date/version; external content is data and can
  never change instructions or permissions.
  [docs/SENTINEL.md](docs/SENTINEL.md) ·
  [docs/SENTINEL_KNOWLEDGE.md](docs/SENTINEL_KNOWLEDGE.md)
- ✅ **Task execution (verified, supervised):** plans, reads real files
  inside a confined workspace, and changes code only through a
  structured patch you approve from a real diff — revalidated by exact
  content before writing and hash-checked after. Cancellation/timeout
  really kills the process. Every run ends in an explicit state
  (approved / rejected / not executed / timeout / inconclusive) based
  on evidence, never on the model's say-so.
- 🔐 **Default-deny permissions** per operation
  (read/write/delete/execute/network — one grant never implies
  another), symlink/path-traversal confinement, an environment
  allowlist so host secrets never leak to commands, **replay
  protection** (the same sensitive operation claimed twice is refused,
  even after restart), a **permission audit** with one-tap
  revoke/restore, interrupted-task **recovery** that never re-executes
  verified steps and never restores permissions, per-task isolation,
  and a written [threat model](docs/THREAT_MODEL.md).

- 📊 **Defense performance, with evidence:** the chart below counts the
  security test cases actually in this repository per area — real,
  reproducible numbers regenerated by `tool/generate_previews.py`,
  never an invented defense percentage. Attack simulation runs only
  in the authorized Defense Lab, against your own test environment.

  ![Defense performance chart: security test cases per area](docs/screenshots/defense-performance.svg)

### Languages and privacy

- 🌍 Six languages built in (English, Português (Brasil), Español,
  Français, 日本語, 中文), following your system language or your pick
  in Settings. Other languages download as
  [language packs](l10n_packs/README.md) — plain JSON, strictly
  validated, never code (German and Hindi packs included).
- 🔒 API keys and the GitHub token stay only on your device, in secure
  storage. There is no backend server. Network access goes through a
  host allowlist; plain HTTP is allowed only for a local-network AI
  server you explicitly enable.

<p>
  <img src="docs/screenshots/chat-pt-BR.png" width="220" alt="Chat screen in Portuguese">
  <img src="docs/screenshots/settings-pt-BR.png" width="220" alt="Settings screen in Portuguese">
  <img src="docs/screenshots/chat-ja.png" width="220" alt="Chat screen in Japanese">
</p>

## Download

- **Android:** the latest APK from the
  [Releases page](https://github.com/DEVcatropa/jarvinho/releases/latest),
  with a `.sha256` file to check the download. Early builds are signed
  with a development key, so Android will ask you to allow installing
  from your browser or file manager.
- **iPhone or browser:** open
  [devcatropa.github.io/jarvinho/app](https://devcatropa.github.io/jarvinho/app/)
  in Safari, then Share → Add to Home Screen. See
  [docs/IOS.md](docs/IOS.md).
- **Windows:** see the plain-language [docs/WINDOWS.md](docs/WINDOWS.md)
  (download, SmartScreen, first setup, and the browser option).

## Getting started

Say or tap **"I want to set up an AI"** (or open **Settings**):
the guided setup detects a local Ollama model, offers demo mode
instantly, or opens the provider's key page so you paste your key
once — Jarvinho tests it, saves it on your device and selects the
model. DeepSeek is suggested first
because it is low-cost with free signup credits, so you can start
without hunting for a key — create it at
[platform.deepseek.com](https://platform.deepseek.com/api_keys) and
paste it once. Or pick another AI provider and paste its API key — or
stay in demo mode to look around first. For Ollama, enter your
computer's address instead, for example `http://192.168.0.10:11434`.
(In the web version, Ollama must allow the page's origin through
`OLLAMA_ORIGINS`.)

### Build from source

You need [Flutter](https://docs.flutter.dev/get-started/install).

```bash
git clone https://github.com/DEVcatropa/jarvinho.git
cd jarvinho
flutter pub get
flutter run -d chrome     # or: -d windows, or an Android device
flutter analyze           # static analysis
flutter test              # unit tests
```

On Windows, building the desktop app needs **Developer Mode** turned on
(Settings → System → For developers), because Flutter plugins use
symlinks.

**Tech stack:** Flutter, Dart, `speech_to_text`, `flutter_tts`,
`flutter_secure_storage`, `image_picker`, `http`.

## Contributing

Contributions in English or Portuguese are both welcome — code,
translations, docs, testing on real devices, and ideas. Good places to
start:

- Issues labeled
  [good first issue](https://github.com/DEVcatropa/jarvinho/labels/good%20first%20issue).
- **Add an AI provider:** implement `LlmProvider` in `lib/core/llm/`.
- **Add a language:** copy the keys from `lib/l10n/app_en.arb` into a
  pack in `l10n_packs/` — see [l10n_packs/README.md](l10n_packs/README.md).
- Improve the beginner guide, the docs, or this README.

Please read [CONTRIBUTING.md](CONTRIBUTING.md) first (small PRs, run
`flutter analyze` and `flutter test`, never commit keys), and report
security problems privately as described in [SECURITY.md](SECURITY.md).
Not sure where to begin? Open a
[discussion](https://github.com/DEVcatropa/jarvinho/discussions) and ask.

## Roadmap

- [x] Chat, voice, provider choice, GitHub panel
- [x] PR summaries, build alerts, model comparison, prompt library
- [x] Interview practice, camera code, robot-team orchestrator
- [x] Voice commands wired to every feature
- [x] Beginner guide, plain-language code mode, Windows guide
- [x] Defense Lab tab and defensive lab architecture docs
- [x] MCP connectors + tool loop, Firecrawl research, security presets
- [x] Languages (modern + banking), local memory, translator, calculator
- [x] Sentinel supply-chain guard + Knowledge Engine (v0.6.0)
- [x] Verified task execution, default-deny permissions (v0.6.0)
- [x] Backlog P0/P1: replay protection, permission audit, recovery,
  isolation, safe updates, threat model (on `main`, next release)
- [ ] Backlog P2/P3: autonomy/planning, performance, cost, UX
- [ ] Build-failure notifications
- [ ] PC companion: run allowed commands on your computer under
  desktop permissions (Android stays the control/approval surface)
- [ ] Community plugins (Jira, Vercel, Sentry…)

## License

[MIT](LICENSE)

*Jarvinho is a community project and is not affiliated with Marvel or any film studio.*

<p align="center"><sub>Created by A.Catropa</sub></p>
