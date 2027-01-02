<p align="center">
  <img src="docs/brand/mascote-jarvinho.svg" width="160" alt="Jarvinho mascot: a friendly sarcastic robot winking">
</p>

<h1 align="center">Jarvinho</h1>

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

<p align="center">
  <img src="docs/screenshots/demo.svg" width="260" alt="Demo: chat, settings, GitHub panel and chat in Japanese">
</p>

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

- 🔌 **Claude (Anthropic)**, **OpenAI**, **Google Gemini**, any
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

Say or tap **"I want to set up an AI"**: the guided setup detects a
local Ollama model, offers demo mode instantly, or opens the
provider's key page so you paste your Claude/OpenAI/Gemini key once —
Jarvinho tests it, saves it on your device and selects the model.
For Ollama, enter your computer's address instead, for example
`http://192.168.0.10:11434`. (In the web version, Ollama must allow
the page's origin through `OLLAMA_ORIGINS`.) Details:
[docs/AI_PROVIDERS.md](docs/AI_PROVIDERS.md).
Open the guided setup (or **Settings**): DeepSeek is suggested first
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
- [ ] Build-failure notifications
- [ ] "PC mode": run allowed commands (tests, logs) on your computer
- [ ] Community plugins (Jira, Vercel, Sentry…)

## License

[MIT](LICENSE)

*Jarvinho is a community project and is not affiliated with Marvel or any film studio.*
