<p align="center">
  <img src="docs/brand/mascote-jarvinho.svg" width="160" alt="Jarvinho mascot: a friendly robot with terminal-prompt eyes">
</p>

<h1 align="center">Jarvinho</h1>

<p align="center">
  <b>An open-source voice assistant for developers, on your phone.</b><br>
  <a href="https://github.com/DEVcatropa/jarvinho/releases/latest">Download APK</a> ·
  <a href="https://devcatropa.github.io/jarvinho/">Website</a> ·
  <a href="https://devcatropa.github.io/jarvinho/#help">I want to help</a> ·
  <a href="https://github.com/DEVcatropa/jarvinho/discussions">Discussions</a>
</p>

Talk to the AI you choose, and check on your projects from anywhere. Ask "did my build pass?" or "what's in the new PR?" and hear the answer.

<p align="center">
  <img src="docs/screenshots/demo.svg" width="260" alt="Demo: chat, settings, GitHub panel and chat in Japanese">
</p>

> 🚧 Early stage: v0.1 is out. Contributions are very welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [good first issues](https://github.com/DEVcatropa/jarvinho/labels/good%20first%20issue).

## Features (v0.1)

- 💬 Chat with an AI by text or voice
- 🎙️ Speech-to-text and text-to-speech using your device's own voices, at no cost, in the app's language
- 🗣️ Voice commands in Portuguese or English: say "abre as configurações", "verifica os builds", "resume o PR 28" or "para de falar" and Jarvinho does it instead of sending it as a message. Anything longer is dictated as usual.
- 🔌 **Bring your own AI:** Anthropic (Claude, default `claude-sonnet-5-5`), OpenAI, or a local model through [Ollama](https://ollama.com) on your computer. The model is your choice.
- 🐙 GitHub panel: open PRs and the latest Actions build status of the repos you pick, summarized by the AI in one sentence. Tap a PR and the AI summarizes that pull request — title, files changed and what the diff does — on screen and aloud when voice replies are on
- 🎤 Interview practice: pick a topic and a level, answer the AI's questions by text or voice, and get a correction and a score for each answer, with a summary at the end
- 🐙 GitHub panel: open PRs and the latest Actions build status of the repos you pick, summarized by the AI in one sentence
- 🌍 Six languages built in (English, Português (Brasil), Español, Français, 日本語, 中文). Follows your system language, or pick one in Settings. Other languages can be downloaded as [language packs](l10n_packs/README.md) (plain JSON, strictly validated, never code).
- 🔎 Security check: the shield button checks a website you own or may test (public headers only, through Mozilla's HTTP Observatory), or asks you about your system, computer or phone, and shows how to fix each weak point.
- 🛡️ Information security knowledge base: excerpts from OWASP, 26 NIST publications, MITRE ATT&CK, the Brazilian LGPD and an ethical hacking guide, searched on your device, so the AI teaches the steps and names its source. [Sources and licenses](assets/knowledge/README.md)
- 🔒 API keys and the GitHub token stay only on your device, in secure storage. There is no backend server. Plain HTTP is allowed only for Ollama on your local network.

<p>
  <img src="docs/screenshots/chat-pt-BR.png" width="220" alt="Chat screen in Portuguese">
  <img src="docs/screenshots/settings-pt-BR.png" width="220" alt="Settings screen in Portuguese">
  <img src="docs/screenshots/chat-ja.png" width="220" alt="Chat screen in Japanese">
</p>

## Download

**iPhone or browser:** open [devcatropa.github.io/jarvinho/app](https://devcatropa.github.io/jarvinho/app/) in Safari, then Share → Add to Home Screen. Built from this code with `flutter build web --base-href /jarvinho/app/` and copied to `docs/app/` (without `canvaskit/`).

Get the latest Android APK from the [Releases page](https://github.com/DEVcatropa/jarvinho/releases/latest). Each release also has a `.sha256` file so you can check the download.

> Early builds are signed with a development key. Android will ask you to allow installing from your browser or file manager.

## Tech stack

Flutter, Dart, `speech_to_text`, `flutter_tts`, `flutter_secure_storage`, `http`

## Getting started

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer.

```bash
git clone https://github.com/DEVcatropa/jarvinho.git
cd jarvinho
flutter pub get
flutter run -d chrome     # or: -d windows, or an Android device
flutter test              # unit tests
```

On Windows, building the desktop app needs **Developer Mode** turned on (Settings → System → For developers), because Flutter plugins use symlinks.

Open **Settings**, pick an AI provider, and paste your API key. For Ollama, enter your computer's address instead, for example `http://192.168.0.10:11434`. (In the web version, Ollama must allow the page's origin through `OLLAMA_ORIGINS`.)

## Adding a new AI provider

Implement `LlmProvider` in `lib/core/llm/`. This is a great first contribution!

## Roadmap

- [x] v0.1: chat, voice, provider choice, GitHub panel
- [ ] v0.2: notifications when a build fails
- [ ] v0.3: "PC mode", to run allowed commands (tests, logs) on your computer
- [ ] v0.4: iOS
- [ ] Community plugins (Jira, Vercel, Sentry…)

## License

[MIT](LICENSE)

---

### Português

O Jarvinho é um assistente de voz open source para quem programa, direto no celular. Você conversa com a IA que escolher: Claude, OpenAI ou um modelo local pelo Ollama. Ele também mostra o que está acontecendo nos seus projetos do GitHub, como PRs abertos e se o build passou. Não tem servidor próprio, e suas chaves ficam só no seu aparelho. Contribuições são bem-vindas!

*Jarvinho is a community project and is not affiliated with Marvel or any film studio.*
