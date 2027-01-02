// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Jarvinho';

  @override
  String get navChat => 'Chat';

  @override
  String get navGithub => 'GitHub';

  @override
  String get navSettings => 'Settings';

  @override
  String get chatHint => 'Type a message…';

  @override
  String get chatEmpty =>
      'Ask me about your code, your builds or your pull requests.';

  @override
  String get send => 'Send';

  @override
  String get listen => 'Speak';

  @override
  String get stopListening => 'Stop listening';

  @override
  String get speakReplies => 'Read replies aloud';

  @override
  String get copyAnswer => 'Copy answer';

  @override
  String get answerCopied => 'Copied';

  @override
  String get copyAnswerFailed => 'Could not copy answer';

  @override
  String get clearHistory => 'Clear history';

  @override
  String get clearHistoryConfirm =>
      'Delete all saved messages from this device? This cannot be undone.';

  @override
  String get historyCleared => 'History cleared.';

  @override
  String get regenerateAnswer => 'Regenerate answer';

  @override
  String get explainError => 'Explain error';

  @override
  String get explainErrorDetected => 'That looks like an error.';

  @override
  String explainErrorAsk(String error) {
    return 'Explain this error in simple words: what caused it, where to look first, and how to fix it, with a short example if it helps. Do not repeat private values from it.\n\n$error';
  }

  @override
  String get settingsSpeechSpeed => 'Voice speed';

  @override
  String get speechSpeedSlow => 'Slow';

  @override
  String get speechSpeedNormal => 'Normal';

  @override
  String get speechSpeedFast => 'Fast';

  @override
  String get voiceUnavailable => 'Voice input is not available on this device.';

  @override
  String get thinking => 'Thinking…';

  @override
  String errorMessage(String message) {
    return 'Error: $message';
  }

  @override
  String get noProviderConfigured => 'Set up an AI provider in Settings first.';

  @override
  String get settingsProvider => 'AI provider';

  @override
  String get settingsModel => 'Model';

  @override
  String get settingsApiKey => 'API key';

  @override
  String get settingsApiKeyHint => 'Stored only on this device';

  @override
  String get settingsOllamaUrl => 'Ollama address';

  @override
  String get settingsOllamaUrlHint => 'For example http://192.168.0.10:11434';

  @override
  String get settingsGithubToken => 'GitHub token (read-only)';

  @override
  String get settingsRepos => 'Repositories';

  @override
  String get settingsReposHint => 'owner/repo, separated by commas';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System default';

  @override
  String get settingsMoreLanguages => 'More languages…';

  @override
  String get settingsSave => 'Save';

  @override
  String get settingsSaved => 'Settings saved.';

  @override
  String get invalidUrl =>
      'Use HTTPS. Plain HTTP works only for a local-network address, with the Wi-Fi option turned on.';

  @override
  String invalidRepo(String repo) {
    return 'Invalid repository: $repo';
  }

  @override
  String get langPackDownloading => 'Downloading language pack…';

  @override
  String langPackFailed(String locale) {
    return 'Could not load the language pack for $locale. Using English.';
  }

  @override
  String langPackInstalled(String name) {
    return 'Language pack installed: $name';
  }

  @override
  String get langPackPrompt => 'Choose a language to download';

  @override
  String get cancel => 'Cancel';

  @override
  String get githubNoRepos => 'Add repositories in Settings to see them here.';

  @override
  String get githubRefresh => 'Refresh';

  @override
  String githubOpenPrs(int count) {
    return 'Open pull requests: $count';
  }

  @override
  String get githubNoPrs => 'No open pull requests.';

  @override
  String githubLastRun(String status) {
    return 'Last build: $status';
  }

  @override
  String get githubNoRuns => 'No builds yet.';

  @override
  String get githubSummarize => 'Summarize with AI';

  @override
  String get runSuccess => 'passed';

  @override
  String get runFailure => 'failed';

  @override
  String get runInProgress => 'running';

  @override
  String get runCancelled => 'cancelled';

  @override
  String get privacyTagline =>
      'Read-only. Your keys stay on your device. No server.';

  @override
  String get demoReply =>
      'Demo mode: this is a sample answer. Open Settings and choose an AI (Claude, OpenAI, a compatible server or Ollama) to get real replies.';

  @override
  String get providerDemo => 'Demo (no key needed)';

  @override
  String get providerCompatible =>
      'OpenAI-compatible (OpenRouter, LM Studio, Groq…)';

  @override
  String get settingsBaseUrl => 'Server address (base URL)';

  @override
  String get settingsBaseUrlHint => 'For example https://openrouter.ai/api/v1';

  @override
  String get settingsAllowLanHttp =>
      'Allow unencrypted connections on my Wi-Fi network';

  @override
  String get settingsAllowLanHttpHint =>
      'Only for local addresses such as 192.168.x.x or 10.x.x.x';

  @override
  String get settingsTestConnection => 'Test connection';

  @override
  String get connectionOk => 'Connection works.';

  @override
  String get securityCheck => 'Security check';

  @override
  String get checkSite => 'Website';

  @override
  String get checkSystem => 'System or app';

  @override
  String get checkComputer => 'Computer';

  @override
  String get checkPhone => 'Phone';

  @override
  String get checkSiteHint => 'example.com';

  @override
  String get checkSiteInvalid =>
      'Type a public website address, such as example.com.';

  @override
  String get checkPermission =>
      'It is mine, or I have written permission to test it';

  @override
  String get checkSiteNote =>
      'The address goes to Mozilla\'s free HTTP Observatory, which reads only what the site shows everyone and attacks nothing.';

  @override
  String get checkDeviceNote =>
      'Jarvinho cannot scan the device by itself. It asks you questions and points out the weak spots. Never type passwords or keys.';

  @override
  String get checkStart => 'Start';

  @override
  String checkSiteAsk(String host) {
    return 'Security check of the website $host. Explain each weak point in simple words, from most to least serious, and how to fix it.';
  }

  @override
  String checkDeviceAsk(String target) {
    return 'Security check: $target. I own it or have permission. Ask me one short question at a time, at most eight, never about passwords or keys. Then list the weak points, from most to least serious, and how to fix each one.';
  }

  @override
  String checkResult(String host, String grade, int passed, int total) {
    return '$host: grade $grade, $passed of $total checks passed.';
  }

  @override
  String get checkFailed =>
      'Could not check this site. See if the address is right and the site is online, then try again in a minute.';

  @override
  String get githubSummarizePr => 'Summarize this pull request';

  @override
  String githubPrSummaryTitle(String repo, int number) {
    return 'Summary of $repo #$number';
  }

  @override
  String voiceCommandPullRequest(int number) {
    return 'Opening GitHub: pull request #$number.';
  }

  @override
  String get buildFailedTitle => 'Build failed';

  @override
  String buildFailedCount(int count) {
    return '$count watched repo(s) with a failing build. Tap one to hear why.';
  }

  @override
  String get navInterview => 'Interview';

  @override
  String get interviewIntro =>
      'Practice a technical interview: pick a topic and a level, answer each question by typing or speaking, and get a correction and a score.';

  @override
  String get interviewTopic => 'Topic';

  @override
  String get interviewTopicHint => 'Or type your own topic';

  @override
  String get interviewLevel => 'Level';

  @override
  String get interviewLevelBeginner => 'Beginner';

  @override
  String get interviewLevelIntermediate => 'Intermediate';

  @override
  String get interviewLevelAdvanced => 'Advanced';

  @override
  String get interviewTopicFlutter => 'Dart and Flutter';

  @override
  String get interviewTopicAlgorithms => 'Algorithms';

  @override
  String get interviewTopicDatabases => 'Databases';

  @override
  String get interviewTopicSystemDesign => 'System design';

  @override
  String get interviewTopicWeb => 'Web development';

  @override
  String get interviewTopicMobile => 'Mobile development';

  @override
  String interviewQuestion(int count) {
    return 'Question $count';
  }

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) {
    return '$files files changed, +$additions −$deletions lines';
  }

  @override
  String get interviewAnswerHint => 'Type your answer…';

  @override
  String get interviewSubmitAnswer => 'Send answer';

  @override
  String get interviewYourAnswer => 'Your answer';

  @override
  String get interviewFeedback => 'Feedback';

  @override
  String interviewScore(int score) {
    return 'Score: $score/10';
  }

  @override
  String get githubPrNeedsToken =>
      'Could not read this pull request. If the repository is private, add a GitHub token in Settings.';

  @override
  String get githubPrRateLimited =>
      'GitHub asked us to slow down. Wait a minute and try again.';

  @override
  String get githubPrSummaryFailed =>
      'Could not summarize this pull request. Check your connection and try again.';

  @override
  String get compareModels => 'Compare models';

  @override
  String get compareHint =>
      'Each AI gets only this question, without the chat history.';

  @override
  String get compareQuestion => 'Question';

  @override
  String get compareAsk => 'Ask all';

  @override
  String get compareUseAnswer => 'Use this answer';

  @override
  String get compareOnlyOne =>
      'Only one AI is set up. Add another in Settings to compare answers.';

  @override
  String get compareFailed => 'This AI did not answer.';

  @override
  String get promptLibrary => 'Prompt library';

  @override
  String get promptLibraryDev => 'Development';

  @override
  String get promptLibrarySecurity => 'Security';

  @override
  String get promptLibraryMine => 'My prompts';

  @override
  String get promptAdd => 'Add prompt';

  @override
  String get promptName => 'Name';

  @override
  String get promptText => 'Prompt text';

  @override
  String get promptSave => 'Save';

  @override
  String get promptDelete => 'Delete prompt';

  @override
  String get promptLibrarySecurityNote =>
      'Security prompts work with the offline security knowledge base built into the app.';

  @override
  String get buildExplain => 'Why did it fail?';

  @override
  String get buildAllPassing => 'All watched builds are passing.';

  @override
  String get interviewNextQuestion => 'Next question';

  @override
  String get interviewEnd => 'End and summarize';

  @override
  String get interviewSummary => 'Summary';

  @override
  String interviewAverageScore(String score) {
    return 'Average score: $score/10';
  }

  @override
  String interviewAnsweredCount(int count) {
    return 'Questions answered: $count';
  }

  @override
  String get interviewNewPractice => 'New practice';

  @override
  String get cameraCode => 'Scan code with camera';

  @override
  String get cameraCodeAsk =>
      'Read the code in this photo, transcribe it, explain what it does and point out bugs or improvements.';

  @override
  String get orchestrator => 'Robot team';

  @override
  String get orchestratorHint =>
      'Coordinator plans, specialist executes, verifier checks. The best AI for the task is picked automatically.';

  @override
  String get orchestratorTask => 'Describe the task';

  @override
  String get orchestratorRun => 'Orchestrate';

  @override
  String get roleCoordinator => 'Coordinator';

  @override
  String get roleSpecialist => 'Specialist';

  @override
  String get roleVerifier => 'Verifier';

  @override
  String get voiceCommandBuilds => 'Opening GitHub to check the builds.';

  @override
  String get voiceCommandNothingToRegenerate =>
      'There is no answer to regenerate yet.';

  @override
  String get voiceCommandExplainErrorNeedText =>
      'Paste the error first, then say \"explain this error\" again.';

  @override
  String voiceCommandPromptLoaded(String name) {
    return 'Prompt \"$name\" loaded. Complete it and send.';
  }

  @override
  String voiceCommandPromptNotFound(String name) {
    return 'No prompt named \"$name\" was found. Open the prompt library to see the names.';
  }

  @override
  String get navLab => 'Defense Lab';

  @override
  String get labIntro =>
      'A defensive training corner: learn how common vulnerability patterns work and how the fix stops them. Authorized use only, synthetic data only, and nothing here ever runs a payload.';

  @override
  String get labAupTitle => 'Acceptable use';

  @override
  String get labAupBody =>
      'I will use this lab only to learn defense, only with the synthetic data provided, and never against systems I do not own or have written permission to test. I understand lab actions are recorded in the audit list below.';

  @override
  String get labAupAccept => 'I accept';

  @override
  String labAupAccepted(String date) {
    return 'Accepted on $date. Stored on this device.';
  }

  @override
  String get labLocked =>
      'Accept the acceptable-use policy above to unlock the lab.';

  @override
  String get labSyntheticTitle => 'Synthetic data only';

  @override
  String get labSyntheticBody =>
      'Every record below was invented on this device. Never type real personal data, real credentials or production data into the lab.';

  @override
  String get labRegenerate => 'Regenerate synthetic data';

  @override
  String get labScenariosTitle => 'Pattern simulation';

  @override
  String get labScenariosBody =>
      'Each scenario describes a vulnerability pattern in words and counts how many synthetic records it would reach, with the defense on or off. The pattern is never executed.';

  @override
  String get labPatternLabel => 'Pattern';

  @override
  String get labDefenseLabel => 'Defense';

  @override
  String get labDefenseToggle => 'Defense on';

  @override
  String get labSimulate => 'Simulate';

  @override
  String labResultBlocked(int total) {
    return 'Blocked: 0 of $total synthetic records reached.';
  }

  @override
  String labResultExposed(int exposed, int total) {
    return 'Exposed: $exposed of $total synthetic records would be reached. Turn the defense on and simulate again.';
  }

  @override
  String get labIsolationTitle => 'Isolation check';

  @override
  String get labIsolationBody =>
      'The same guardrails as a full lab (docs/SECURITY_LAB.md), checked here: accepted policy, synthetic data, no network, no payloads, audit on.';

  @override
  String get labIsolationCheck => 'Run isolation check';

  @override
  String get labCheckAup => 'Acceptable-use policy accepted';

  @override
  String get labCheckSynthetic => 'Synthetic data only';

  @override
  String get labCheckNoNetwork => 'No network use by the lab';

  @override
  String get labCheckNoPayloads => 'Patterns described, never executed';

  @override
  String get labCheckAudit => 'Audit recording on';

  @override
  String get labAuditTitle => 'Audit events';

  @override
  String get labAuditEmpty => 'No lab events yet.';

  @override
  String get labEventAup => 'Acceptable-use policy accepted';

  @override
  String get labEventSimulation => 'Simulation run';

  @override
  String get labEventRegenerated => 'Synthetic data regenerated';

  @override
  String get labEventIsolation => 'Isolation check run';

  @override
  String get labDocsNote =>
      'Running a full lab of your own? docs/SECURITY_LAB.md in the project describes the architecture: one HTTPS edge (ports 80/443 only), an isolated internal network with no egress, OAuth2/OIDC with MFA, acceptable-use acceptance, synthetic data only and a persistent audit trail.';

  @override
  String get guideTitle => 'Beginner guide';

  @override
  String get guideWelcomeTitle => 'Welcome to Jarvinho';

  @override
  String get guideWelcomeBody =>
      'Jarvinho is a friendly helper that talks with the AI you choose, by text or voice. This short guide explains everything in plain words. You can reopen it any time with the ? button.';

  @override
  String get guideWhatTitle => 'What this app does';

  @override
  String get guideWhatBody =>
      'Ask questions, paste code or an error, take a photo of code, check your GitHub projects and practice interviews. Answers can be read aloud. Your keys stay on your device; there is no Jarvinho server.';

  @override
  String get guideTabsTitle => 'The tabs at the bottom';

  @override
  String get guideTabsBody =>
      'Chat: talk with the AI. Interview: practice job interviews. GitHub: see your projects, pull requests and builds. Defense Lab: safe security training with synthetic data. Settings: choose your AI, language and voice.';

  @override
  String get guideFeaturesTitle => 'Helpful buttons in Chat';

  @override
  String get guideFeaturesBody =>
      'Camera: photograph code and ask about it. Prompt library: ready-made questions. Compare: ask every configured AI the same question. Robot team: several AIs plan, do and check a task. Shield: security check for your site or device. Speaker: read answers aloud or not.';

  @override
  String get guideAiTitle => 'AI, provider and API key';

  @override
  String get guideAiBody =>
      'AI is the smart program that answers. A provider is the company that runs it (for example Anthropic, OpenAI or Google), or your own computer with Ollama. An API key is a secret password that proves the account is yours. Demo mode needs no key. Never share your key with anyone.';

  @override
  String get guidePlainTitle => 'Code in plain words';

  @override
  String get guidePlainBody =>
      'Paste code, photograph it, or dictate it and say \"explain this code\". Jarvinho answers in everyday words: what it does, what it needs, what you can do next, and the hard words explained. Beginner mode in Settings keeps answers plain; it is on by default.';

  @override
  String get guideVoiceTitle => 'Voice commands';

  @override
  String get guideVoiceBody =>
      'Tap the microphone and say, in Portuguese or English:\n• \"abre o guia\" / \"open guide\"\n• \"explica esse código\" / \"explain this code\"\n• \"explica esse erro\" / \"explain this error\"\n• \"abre as configurações\" / \"open settings\"\n• \"verifica os builds\" / \"check the builds\"\n• \"resume o PR 28\" / \"summarize PR 28\"\n• \"abre a câmera\" / \"open the camera\"\n• \"para de falar\" / \"stop speaking\"\nAnything else is sent as a normal message.';

  @override
  String get guideGlossaryTitle => 'Words you may see';

  @override
  String get guideGlossaryPr =>
      'PR (pull request): a proposed change to a project, waiting for review before it becomes part of it.';

  @override
  String get guideGlossaryBuild =>
      'Build: turning code into a working app or program, and checking it compiles without errors.';

  @override
  String get guideGlossaryCi =>
      'CI (continuous integration): automatic checks that run on every change, like tests and builds, so problems are found early.';

  @override
  String get guideGlossaryToken =>
      'Token: a secret key an app uses to prove who it is, like the GitHub token in Settings. Treat it like a password.';

  @override
  String get guideGlossaryRepo =>
      'Repository (repo): the folder where a project lives on GitHub, with its code and history. Written as owner/name.';

  @override
  String get guideStart => 'Start using Jarvinho';

  @override
  String get settingsBeginnerMode => 'Beginner mode (plain language)';

  @override
  String get settingsBeginnerModeHint =>
      'Answers use everyday words and explain technical terms. On by default.';

  @override
  String get plainCodeDetected => 'That looks like code.';

  @override
  String get plainCodeExplain => 'Explain in plain words';

  @override
  String plainCodeAsk(String code) {
    return 'Explain this code to a complete beginner, in everyday words, with exactly these sections:\n1. What it does\n2. What it asks or needs (inputs, files, permissions, anything it expects)\n3. What you can do / next steps\n4. Words explained (a tiny glossary of the technical words above)\nDo not repeat secrets or private values from the code.\n\n$code';
  }

  @override
  String get plainCameraCodeAsk =>
      'Read the code in this photo and explain it to a complete beginner in everyday words, with exactly these sections: 1. What it does 2. What it asks or needs 3. What you can do / next steps 4. Words explained (tiny glossary). Do not repeat secrets or private values.';

  @override
  String get voiceCommandExplainCodeNeedText =>
      'Paste or dictate the code first, then say \"explain this code\" again.';

  @override
  String get menuTitle => 'What can I do for you?';

  @override
  String get menuSubtitle => 'Tap one thing, or say \"open menu\" anytime.';

  @override
  String get setupTitle => 'Set up an AI';

  @override
  String get setupIntro =>
      'I will do the setup for you. Pick demo to start now, Ollama if it runs on your computer, or paste a cloud key once. I cannot create accounts or keys for you.';

  @override
  String get setupDemo => 'Start with demo (no key)';

  @override
  String get setupOllama => 'Use Ollama on my computer';

  @override
  String get setupCloud =>
      'Cloud AI: create a free key on the provider site, then paste it here once.';

  @override
  String get setupPasteKey => 'Paste your key here';

  @override
  String get setupSaveTest => 'Save and test for me';

  @override
  String get setupDone => 'All set! Your AI is configured and tested.';

  @override
  String get setupFailed => 'That did not work yet.';

  @override
  String get settingsNaturalVoice =>
      'Natural voice: the best voice on this device is picked automatically. For a better Portuguese voice on Android, install the Google text-to-speech pt-BR voice.';

  @override
  String get settingsPersonality =>
      'Personality: sarcastic and natural by default (change in code/settings)';

  @override
  String get mcpTitle => 'MCP connectors';

  @override
  String get mcpIntro =>
      'Add an MCP server (GitHub, Google, Gmail, WhatsApp, Android…) by its HTTP address. I test it automatically and list its tools. Servers that only run as local programs (stdio) cannot run on a phone.';

  @override
  String get mcpName => 'Name';

  @override
  String get mcpAddTest => 'Add and test automatically';

  @override
  String get mcpOk => 'Connected! Tools found:';

  @override
  String get mcpFailed => 'Could not connect.';

  @override
  String get firecrawlHelp =>
      'Firecrawl reads websites for the AI: scrape turns one page into clean text, search finds pages from a question, and crawl reads many pages of a site. The address is already filled in. Paste your Firecrawl API key below (create one at firecrawl.dev/app/api-keys), or test without a key: scrape and search work free with limits, crawl needs a key. Then tap add and test — I check the connection automatically.';

  @override
  String get firecrawlApiKey => 'Firecrawl API key (optional to test)';

  @override
  String get firecrawlTryInput => 'Page address or question to try';

  @override
  String get firecrawlResearch => 'Research with sources';

  @override
  String get firecrawlDomains =>
      'Allowed domains (optional, e.g. github.com, docs.flutter.dev)';

  @override
  String get firecrawlLimitReached =>
      'Daily Firecrawl limit reached on this device. Try again tomorrow.';

  @override
  String get firecrawlSources => 'Sources:';

  @override
  String get firecrawlSavedMemory => 'Saved to memory on this device.';

  @override
  String get selfTestTitle => 'Test my own system';

  @override
  String get selfTestIntro =>
      'Safe checks only, for a system you own or may test: public security headers, cookies and redirects, plus an OWASP checklist. No attacks, no payloads, nothing against third parties.';

  @override
  String get selfTestDomain => 'Your domain (example.com)';

  @override
  String get selfTestOwn =>
      'This system is mine, or I have written permission to test it';

  @override
  String get selfTestRun => 'Run safe checks';

  @override
  String get selfTestGate => 'Type your domain and confirm ownership first.';

  @override
  String get selfTestHeadersOk =>
      'Public headers look good. That does not prove the system is safe.';

  @override
  String get selfTestChecklist =>
      'OWASP checklist to review with your team: access control, authentication+MFA, injection defenses (parameterized queries), XSS output encoding, secure cookies (HttpOnly/Secure/SameSite), CORS restricted, TLS/HSTS, rate limiting, dependencies updated, logs/audit, backups tested. Fix each ✗ above first.';

  @override
  String get selfTestFailed => 'Check failed.';

  @override
  String get setupDeepSeek =>
      'Recommended to start: DeepSeek is low-cost and new accounts get free credits. Create your free key at the address below, then paste it here once. I cannot create the account for you.';

  @override
  String get daybreakHelp =>
      'Daybreak is OpenAI\'s cyber-defense plugin for Codex: security scans, findings and fixes for your own repository. Honest limit: it runs locally on a computer and has no public internet address, so it cannot connect directly from the phone. If you run your own HTTP bridge to it, paste that bridge address and its token below, then tap add and test.';

  @override
  String get malwarebytesHelp =>
      'Malwarebytes checks whether a link, email, phone number or domain is known for scams or phishing, using Malwarebytes threat intelligence. The address is already filled in and it needs no account and no key: just tap add and test, and I check the connection automatically. Honest limit: this does not scan or clean your phone; it only checks items you share.';

  @override
  String get privacyHawkHelp =>
      'PrivacyHawk shows which companies hold your personal data, your Privacy Score, and can ask companies to delete your data. The address is already filled in, but it needs a PrivacyHawk account with OAuth sign-in (Google or Apple, the same method you used to create the account). Jarvinho has no sign-in window yet: paste an OAuth access token below if you have one, otherwise the automatic test will answer that sign-in is required.';
}
