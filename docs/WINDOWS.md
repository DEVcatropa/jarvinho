# Jarvinho on Windows — a guide for non-programmers

You do not need to be a programmer to use Jarvinho. This page walks
you through downloading it, opening it for the first time, and setting
it up, in plain words. If a word here is unfamiliar, the in-app
**Beginner guide** (the **?** button in Chat) explains it.

> **Honest note first:** Jarvinho's ready-made downloads are the
> Android app and the web version (which also works on Windows, in
> your browser). If the Releases page lists a Windows download, the
> steps below apply to it. If it does not, skip to
> [Use Jarvinho in your browser](#use-jarvinho-in-your-browser) —
> nothing to install, and it works the same.

## Download

1. Open the official releases page:
   <https://github.com/DEVcatropa/jarvinho/releases/latest>
2. Under **Assets**, download the Windows file (its name ends in
   `.zip` or `.exe`). Only download Jarvinho from this page — never
   from an ad, a forum attachment or a "free download" site.
3. If there is a `.sha256` file next to it, that is a fingerprint for
   checking the download was not tampered with. Checking it is
   optional; if you want to, open PowerShell in the download folder
   and run `Get-FileHash <file name>` — the long code it prints
   should match the one in the `.sha256` file.

If you downloaded a `.zip`: right-click it → **Extract All…** →
**Extract**. Then open the extracted folder and double-click
`jarvinho.exe`.

## "Windows protected your PC" (SmartScreen)

The first time you open Jarvinho, Windows may show a blue box saying
**"Windows protected your PC"**. This is SmartScreen. It appears for
new or small apps that Windows does not know yet — Jarvinho is a
small open-source project and its early builds are not signed with an
expensive company certificate, so Windows is being cautious.

If — and only if — you downloaded the file from the official
releases page above:

1. Click **More info** in the blue box.
2. Click **Run anyway**.

If you got the file from anywhere else, do not run it: delete it and
download again from the official page. Windows may also ask whether
to allow Jarvinho through the firewall; Jarvinho only makes outgoing
connections to the AI provider you choose, so you can click
**Cancel**/**Block** on any inbound-access prompt and it will still
work.

## First setup

1. **Welcome guide.** The first time, Jarvinho shows a short guide in
   plain words. Read it (two minutes) and tap **Start using
   Jarvinho**. You can reopen it any time with the **?** button in
   Chat, in **Settings**, or by saying "open guide".
2. **Try demo mode.** Jarvinho starts in demo mode: it answers with a
   sample message and needs no account and no key. Type anything in
   Chat and press send to see how it feels.
3. **Choose your AI.** Go to **Settings** (bottom right) and pick an
   **AI provider**:
   - **Anthropic (Claude)**, **OpenAI** or **Google Gemini**: create
     an account on that company's website, create an **API key**
     (a secret password for apps), and paste it into the **API key**
     box in Jarvinho. The key is stored only on your computer.
     **Never share your key** — not in screenshots, not in chat, not
     with "support" that contacts you first.
   - **Ollama**: runs an AI on your own computer, free and private.
     Install Ollama from <https://ollama.com>, then in Jarvinho
     enter its address (usually `http://localhost:11434` on the same
     computer). No key needed.
   - **OpenAI-compatible**: for other services that speak the same
     language as OpenAI; they give you a server address and a key.
4. **Test it.** Tap **Test connection**. "Connection works" means you
   are ready. Then tap **Save**.
5. **Language and voice.** Jarvinho follows your Windows language;
   you can change it in Settings. The microphone button in Chat lets
   you talk instead of typing — Windows will ask for microphone
   permission the first time; allow it if you want voice. Say
   **"open guide"** or **"explain this code"** to try voice commands.
6. **Beginner mode** is on by default: answers use everyday words
   and explain technical terms. Paste any code into Chat and tap
   **Explain in plain words**.

Optional, later: add GitHub repositories in Settings
(`owner/name`, separated by commas) to see pull requests and builds
in the GitHub tab. A read-only GitHub token is only needed for
private repositories.

## Use Jarvinho in your browser

No download at all: open
<https://devcatropa.github.io/jarvinho/app/> in Edge or Chrome.
Everything above (demo mode, choosing an AI, the guide) works the
same. Your API key is stored in your browser on this computer.
You can pin it like an app: in Edge, **… → Apps → Install this site
as an app**; in Chrome, the install icon in the address bar.

## If something goes wrong

- **"Set up an AI provider in Settings first."** You are still in
  demo mode, or the key box is empty. See step 3 above.
- **The AI does not answer / connection test fails.** Check your
  internet, re-paste the API key (no spaces before or after), and
  check the model name in Settings is one your provider offers.
  A brand-new provider account sometimes needs a payment method or a
  few minutes before the key works.
- **Microphone does nothing.** Windows Settings → Privacy & security
  → Microphone: allow apps to use the microphone, and check the
  right microphone is selected. Typing always works.
- **SmartScreen will not let it run.** Make sure the file came from
  the official releases page, then **More info → Run anyway**. On a
  work or school computer, your administrator may block unsigned
  apps entirely — use the browser version there.
- **Antivirus complains.** Small unsigned apps sometimes trigger
  false alarms. Only proceed if the download came from the official
  page and the `.sha256` fingerprint matches; otherwise delete it.

## Updating and removing

- **Update:** download the newest release the same way and replace
  the old folder. Your settings and keys are kept on your computer,
  outside the app folder.
- **Remove:** delete the Jarvinho folder. To also erase your keys
  and history, clear the app's data (browser version: clear site
  data for the Jarvinho site) and delete the API key on your
  provider's website.

## Staying safe

- Your API key and GitHub token stay on your device; there is no
  Jarvinho server collecting them.
- Never paste passwords, bank details or other people's private data
  into any AI chat — including this one.
- Jarvinho's code is open: anyone can read exactly what it does at
  <https://github.com/DEVcatropa/jarvinho>.
