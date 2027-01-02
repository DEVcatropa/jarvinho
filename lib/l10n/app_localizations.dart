import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ja'),
    Locale('pt'),
    Locale('pt', 'BR'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Jarvinho'**
  String get appTitle;

  /// No description provided for @navChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get navChat;

  /// No description provided for @navGithub.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get navGithub;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @chatHint.
  ///
  /// In en, this message translates to:
  /// **'Type a message…'**
  String get chatHint;

  /// No description provided for @chatEmpty.
  ///
  /// In en, this message translates to:
  /// **'Ask me about your code, your builds or your pull requests.'**
  String get chatEmpty;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @listen.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get listen;

  /// No description provided for @stopListening.
  ///
  /// In en, this message translates to:
  /// **'Stop listening'**
  String get stopListening;

  /// No description provided for @speakReplies.
  ///
  /// In en, this message translates to:
  /// **'Read replies aloud'**
  String get speakReplies;

  /// No description provided for @copyAnswer.
  ///
  /// In en, this message translates to:
  /// **'Copy answer'**
  String get copyAnswer;

  /// No description provided for @answerCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get answerCopied;

  /// No description provided for @copyAnswerFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not copy answer'**
  String get copyAnswerFailed;

  /// No description provided for @clearHistory.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get clearHistory;

  /// No description provided for @clearHistoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all saved messages from this device? This cannot be undone.'**
  String get clearHistoryConfirm;

  /// No description provided for @historyCleared.
  ///
  /// In en, this message translates to:
  /// **'History cleared.'**
  String get historyCleared;

  /// No description provided for @regenerateAnswer.
  ///
  /// In en, this message translates to:
  /// **'Regenerate answer'**
  String get regenerateAnswer;

  /// No description provided for @explainError.
  ///
  /// In en, this message translates to:
  /// **'Explain error'**
  String get explainError;

  /// No description provided for @explainErrorDetected.
  ///
  /// In en, this message translates to:
  /// **'That looks like an error.'**
  String get explainErrorDetected;

  /// No description provided for @explainErrorAsk.
  ///
  /// In en, this message translates to:
  /// **'Explain this error in simple words: what caused it, where to look first, and how to fix it, with a short example if it helps. Do not repeat private values from it.\n\n{error}'**
  String explainErrorAsk(String error);

  /// No description provided for @settingsSpeechSpeed.
  ///
  /// In en, this message translates to:
  /// **'Voice speed'**
  String get settingsSpeechSpeed;

  /// No description provided for @speechSpeedSlow.
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get speechSpeedSlow;

  /// No description provided for @speechSpeedNormal.
  ///
  /// In en, this message translates to:
  /// **'Normal'**
  String get speechSpeedNormal;

  /// No description provided for @speechSpeedFast.
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get speechSpeedFast;

  /// No description provided for @voiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Voice input is not available on this device.'**
  String get voiceUnavailable;

  /// No description provided for @thinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get thinking;

  /// No description provided for @errorMessage.
  ///
  /// In en, this message translates to:
  /// **'Error: {message}'**
  String errorMessage(String message);

  /// No description provided for @noProviderConfigured.
  ///
  /// In en, this message translates to:
  /// **'Set up an AI provider in Settings first.'**
  String get noProviderConfigured;

  /// No description provided for @settingsProvider.
  ///
  /// In en, this message translates to:
  /// **'AI provider'**
  String get settingsProvider;

  /// No description provided for @settingsModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get settingsModel;

  /// No description provided for @settingsApiKey.
  ///
  /// In en, this message translates to:
  /// **'API key'**
  String get settingsApiKey;

  /// No description provided for @settingsApiKeyHint.
  ///
  /// In en, this message translates to:
  /// **'Stored only on this device'**
  String get settingsApiKeyHint;

  /// No description provided for @settingsOllamaUrl.
  ///
  /// In en, this message translates to:
  /// **'Ollama address'**
  String get settingsOllamaUrl;

  /// No description provided for @settingsOllamaUrlHint.
  ///
  /// In en, this message translates to:
  /// **'For example http://192.168.0.10:11434'**
  String get settingsOllamaUrlHint;

  /// No description provided for @settingsGithubToken.
  ///
  /// In en, this message translates to:
  /// **'GitHub token (read-only)'**
  String get settingsGithubToken;

  /// No description provided for @settingsRepos.
  ///
  /// In en, this message translates to:
  /// **'Repositories'**
  String get settingsRepos;

  /// No description provided for @settingsReposHint.
  ///
  /// In en, this message translates to:
  /// **'owner/repo, separated by commas'**
  String get settingsReposHint;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsMoreLanguages.
  ///
  /// In en, this message translates to:
  /// **'More languages…'**
  String get settingsMoreLanguages;

  /// No description provided for @settingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get settingsSave;

  /// No description provided for @settingsSaved.
  ///
  /// In en, this message translates to:
  /// **'Settings saved.'**
  String get settingsSaved;

  /// No description provided for @invalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Use HTTPS. Plain HTTP works only for a local-network address, with the Wi-Fi option turned on.'**
  String get invalidUrl;

  /// No description provided for @invalidRepo.
  ///
  /// In en, this message translates to:
  /// **'Invalid repository: {repo}'**
  String invalidRepo(String repo);

  /// No description provided for @langPackDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading language pack…'**
  String get langPackDownloading;

  /// No description provided for @langPackFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the language pack for {locale}. Using English.'**
  String langPackFailed(String locale);

  /// No description provided for @langPackInstalled.
  ///
  /// In en, this message translates to:
  /// **'Language pack installed: {name}'**
  String langPackInstalled(String name);

  /// No description provided for @langPackPrompt.
  ///
  /// In en, this message translates to:
  /// **'Choose a language to download'**
  String get langPackPrompt;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @githubNoRepos.
  ///
  /// In en, this message translates to:
  /// **'Add repositories in Settings to see them here.'**
  String get githubNoRepos;

  /// No description provided for @githubRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get githubRefresh;

  /// No description provided for @githubOpenPrs.
  ///
  /// In en, this message translates to:
  /// **'Open pull requests: {count}'**
  String githubOpenPrs(int count);

  /// No description provided for @githubNoPrs.
  ///
  /// In en, this message translates to:
  /// **'No open pull requests.'**
  String get githubNoPrs;

  /// No description provided for @githubLastRun.
  ///
  /// In en, this message translates to:
  /// **'Last build: {status}'**
  String githubLastRun(String status);

  /// No description provided for @githubNoRuns.
  ///
  /// In en, this message translates to:
  /// **'No builds yet.'**
  String get githubNoRuns;

  /// No description provided for @githubSummarize.
  ///
  /// In en, this message translates to:
  /// **'Summarize with AI'**
  String get githubSummarize;

  /// No description provided for @runSuccess.
  ///
  /// In en, this message translates to:
  /// **'passed'**
  String get runSuccess;

  /// No description provided for @runFailure.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get runFailure;

  /// No description provided for @runInProgress.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get runInProgress;

  /// No description provided for @runCancelled.
  ///
  /// In en, this message translates to:
  /// **'cancelled'**
  String get runCancelled;

  /// No description provided for @privacyTagline.
  ///
  /// In en, this message translates to:
  /// **'Read-only. Your keys stay on your device. No server.'**
  String get privacyTagline;

  /// No description provided for @demoReply.
  ///
  /// In en, this message translates to:
  /// **'Demo mode: this is a sample answer. Open Settings and choose an AI (Claude, OpenAI, a compatible server or Ollama) to get real replies.'**
  String get demoReply;

  /// No description provided for @providerDemo.
  ///
  /// In en, this message translates to:
  /// **'Demo (no key needed)'**
  String get providerDemo;

  /// No description provided for @providerCompatible.
  ///
  /// In en, this message translates to:
  /// **'OpenAI-compatible (OpenRouter, LM Studio, Groq…)'**
  String get providerCompatible;

  /// No description provided for @settingsBaseUrl.
  ///
  /// In en, this message translates to:
  /// **'Server address (base URL)'**
  String get settingsBaseUrl;

  /// No description provided for @settingsBaseUrlHint.
  ///
  /// In en, this message translates to:
  /// **'For example https://openrouter.ai/api/v1'**
  String get settingsBaseUrlHint;

  /// No description provided for @settingsAllowLanHttp.
  ///
  /// In en, this message translates to:
  /// **'Allow unencrypted connections on my Wi-Fi network'**
  String get settingsAllowLanHttp;

  /// No description provided for @settingsAllowLanHttpHint.
  ///
  /// In en, this message translates to:
  /// **'Only for local addresses such as 192.168.x.x or 10.x.x.x'**
  String get settingsAllowLanHttpHint;

  /// No description provided for @settingsTestConnection.
  ///
  /// In en, this message translates to:
  /// **'Test connection'**
  String get settingsTestConnection;

  /// No description provided for @connectionOk.
  ///
  /// In en, this message translates to:
  /// **'Connection works.'**
  String get connectionOk;

  /// No description provided for @securityCheck.
  ///
  /// In en, this message translates to:
  /// **'Security check'**
  String get securityCheck;

  /// No description provided for @checkSite.
  ///
  /// In en, this message translates to:
  /// **'Website'**
  String get checkSite;

  /// No description provided for @checkSystem.
  ///
  /// In en, this message translates to:
  /// **'System or app'**
  String get checkSystem;

  /// No description provided for @checkComputer.
  ///
  /// In en, this message translates to:
  /// **'Computer'**
  String get checkComputer;

  /// No description provided for @checkPhone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get checkPhone;

  /// No description provided for @checkSiteHint.
  ///
  /// In en, this message translates to:
  /// **'example.com'**
  String get checkSiteHint;

  /// No description provided for @checkSiteInvalid.
  ///
  /// In en, this message translates to:
  /// **'Type a public website address, such as example.com.'**
  String get checkSiteInvalid;

  /// No description provided for @checkPermission.
  ///
  /// In en, this message translates to:
  /// **'It is mine, or I have written permission to test it'**
  String get checkPermission;

  /// No description provided for @checkSiteNote.
  ///
  /// In en, this message translates to:
  /// **'The address goes to Mozilla\'s free HTTP Observatory, which reads only what the site shows everyone and attacks nothing.'**
  String get checkSiteNote;

  /// No description provided for @checkDeviceNote.
  ///
  /// In en, this message translates to:
  /// **'Jarvinho cannot scan the device by itself. It asks you questions and points out the weak spots. Never type passwords or keys.'**
  String get checkDeviceNote;

  /// No description provided for @checkStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get checkStart;

  /// No description provided for @checkSiteAsk.
  ///
  /// In en, this message translates to:
  /// **'Security check of the website {host}. Explain each weak point in simple words, from most to least serious, and how to fix it.'**
  String checkSiteAsk(String host);

  /// No description provided for @checkDeviceAsk.
  ///
  /// In en, this message translates to:
  /// **'Security check: {target}. I own it or have permission. Ask me one short question at a time, at most eight, never about passwords or keys. Then list the weak points, from most to least serious, and how to fix each one.'**
  String checkDeviceAsk(String target);

  /// No description provided for @checkResult.
  ///
  /// In en, this message translates to:
  /// **'{host}: grade {grade}, {passed} of {total} checks passed.'**
  String checkResult(String host, String grade, int passed, int total);

  /// No description provided for @checkFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not check this site. See if the address is right and the site is online, then try again in a minute.'**
  String get checkFailed;

  /// No description provided for @githubSummarizePr.
  ///
  /// In en, this message translates to:
  /// **'Summarize this pull request'**
  String get githubSummarizePr;

  /// No description provided for @githubPrSummaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Summary of {repo} #{number}'**
  String githubPrSummaryTitle(String repo, int number);

  /// No description provided for @voiceCommandPullRequest.
  ///
  /// In en, this message translates to:
  /// **'Opening GitHub: pull request #{number}.'**
  String voiceCommandPullRequest(int number);

  /// No description provided for @buildFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Build failed'**
  String get buildFailedTitle;

  /// No description provided for @buildFailedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} watched repo(s) with a failing build. Tap one to hear why.'**
  String buildFailedCount(int count);

  /// No description provided for @navInterview.
  ///
  /// In en, this message translates to:
  /// **'Interview'**
  String get navInterview;

  /// No description provided for @interviewIntro.
  ///
  /// In en, this message translates to:
  /// **'Practice a technical interview: pick a topic and a level, answer each question by typing or speaking, and get a correction and a score.'**
  String get interviewIntro;

  /// No description provided for @interviewTopic.
  ///
  /// In en, this message translates to:
  /// **'Topic'**
  String get interviewTopic;

  /// No description provided for @interviewTopicHint.
  ///
  /// In en, this message translates to:
  /// **'Or type your own topic'**
  String get interviewTopicHint;

  /// No description provided for @interviewLevel.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get interviewLevel;

  /// No description provided for @interviewLevelBeginner.
  ///
  /// In en, this message translates to:
  /// **'Beginner'**
  String get interviewLevelBeginner;

  /// No description provided for @interviewLevelIntermediate.
  ///
  /// In en, this message translates to:
  /// **'Intermediate'**
  String get interviewLevelIntermediate;

  /// No description provided for @interviewLevelAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get interviewLevelAdvanced;

  /// No description provided for @interviewTopicFlutter.
  ///
  /// In en, this message translates to:
  /// **'Dart and Flutter'**
  String get interviewTopicFlutter;

  /// No description provided for @interviewTopicAlgorithms.
  ///
  /// In en, this message translates to:
  /// **'Algorithms'**
  String get interviewTopicAlgorithms;

  /// No description provided for @interviewTopicDatabases.
  ///
  /// In en, this message translates to:
  /// **'Databases'**
  String get interviewTopicDatabases;

  /// No description provided for @interviewTopicSystemDesign.
  ///
  /// In en, this message translates to:
  /// **'System design'**
  String get interviewTopicSystemDesign;

  /// No description provided for @interviewTopicWeb.
  ///
  /// In en, this message translates to:
  /// **'Web development'**
  String get interviewTopicWeb;

  /// No description provided for @interviewTopicMobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile development'**
  String get interviewTopicMobile;

  /// No description provided for @interviewQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question {count}'**
  String interviewQuestion(int count);

  /// No description provided for @githubPrFilesChanged.
  ///
  /// In en, this message translates to:
  /// **'{files} files changed, +{additions} −{deletions} lines'**
  String githubPrFilesChanged(int files, int additions, int deletions);

  /// No description provided for @interviewAnswerHint.
  ///
  /// In en, this message translates to:
  /// **'Type your answer…'**
  String get interviewAnswerHint;

  /// No description provided for @interviewSubmitAnswer.
  ///
  /// In en, this message translates to:
  /// **'Send answer'**
  String get interviewSubmitAnswer;

  /// No description provided for @interviewYourAnswer.
  ///
  /// In en, this message translates to:
  /// **'Your answer'**
  String get interviewYourAnswer;

  /// No description provided for @interviewFeedback.
  ///
  /// In en, this message translates to:
  /// **'Feedback'**
  String get interviewFeedback;

  /// No description provided for @interviewScore.
  ///
  /// In en, this message translates to:
  /// **'Score: {score}/10'**
  String interviewScore(int score);

  /// No description provided for @githubPrNeedsToken.
  ///
  /// In en, this message translates to:
  /// **'Could not read this pull request. If the repository is private, add a GitHub token in Settings.'**
  String get githubPrNeedsToken;

  /// No description provided for @githubPrRateLimited.
  ///
  /// In en, this message translates to:
  /// **'GitHub asked us to slow down. Wait a minute and try again.'**
  String get githubPrRateLimited;

  /// No description provided for @githubPrSummaryFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not summarize this pull request. Check your connection and try again.'**
  String get githubPrSummaryFailed;

  /// No description provided for @compareModels.
  ///
  /// In en, this message translates to:
  /// **'Compare models'**
  String get compareModels;

  /// No description provided for @compareHint.
  ///
  /// In en, this message translates to:
  /// **'Each AI gets only this question, without the chat history.'**
  String get compareHint;

  /// No description provided for @compareQuestion.
  ///
  /// In en, this message translates to:
  /// **'Question'**
  String get compareQuestion;

  /// No description provided for @compareAsk.
  ///
  /// In en, this message translates to:
  /// **'Ask all'**
  String get compareAsk;

  /// No description provided for @compareUseAnswer.
  ///
  /// In en, this message translates to:
  /// **'Use this answer'**
  String get compareUseAnswer;

  /// No description provided for @compareOnlyOne.
  ///
  /// In en, this message translates to:
  /// **'Only one AI is set up. Add another in Settings to compare answers.'**
  String get compareOnlyOne;

  /// No description provided for @compareFailed.
  ///
  /// In en, this message translates to:
  /// **'This AI did not answer.'**
  String get compareFailed;

  /// No description provided for @promptLibrary.
  ///
  /// In en, this message translates to:
  /// **'Prompt library'**
  String get promptLibrary;

  /// No description provided for @promptLibraryDev.
  ///
  /// In en, this message translates to:
  /// **'Development'**
  String get promptLibraryDev;

  /// No description provided for @promptLibrarySecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get promptLibrarySecurity;

  /// No description provided for @promptLibraryMine.
  ///
  /// In en, this message translates to:
  /// **'My prompts'**
  String get promptLibraryMine;

  /// No description provided for @promptAdd.
  ///
  /// In en, this message translates to:
  /// **'Add prompt'**
  String get promptAdd;

  /// No description provided for @promptName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get promptName;

  /// No description provided for @promptText.
  ///
  /// In en, this message translates to:
  /// **'Prompt text'**
  String get promptText;

  /// No description provided for @promptSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get promptSave;

  /// No description provided for @promptDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete prompt'**
  String get promptDelete;

  /// No description provided for @promptLibrarySecurityNote.
  ///
  /// In en, this message translates to:
  /// **'Security prompts work with the offline security knowledge base built into the app.'**
  String get promptLibrarySecurityNote;

  /// No description provided for @buildExplain.
  ///
  /// In en, this message translates to:
  /// **'Why did it fail?'**
  String get buildExplain;

  /// No description provided for @buildAllPassing.
  ///
  /// In en, this message translates to:
  /// **'All watched builds are passing.'**
  String get buildAllPassing;

  /// No description provided for @interviewNextQuestion.
  ///
  /// In en, this message translates to:
  /// **'Next question'**
  String get interviewNextQuestion;

  /// No description provided for @interviewEnd.
  ///
  /// In en, this message translates to:
  /// **'End and summarize'**
  String get interviewEnd;

  /// No description provided for @interviewSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get interviewSummary;

  /// No description provided for @interviewAverageScore.
  ///
  /// In en, this message translates to:
  /// **'Average score: {score}/10'**
  String interviewAverageScore(String score);

  /// No description provided for @interviewAnsweredCount.
  ///
  /// In en, this message translates to:
  /// **'Questions answered: {count}'**
  String interviewAnsweredCount(int count);

  /// No description provided for @interviewNewPractice.
  ///
  /// In en, this message translates to:
  /// **'New practice'**
  String get interviewNewPractice;

  /// No description provided for @cameraCode.
  ///
  /// In en, this message translates to:
  /// **'Scan code with camera'**
  String get cameraCode;

  /// No description provided for @cameraCodeAsk.
  ///
  /// In en, this message translates to:
  /// **'Read the code in this photo, transcribe it, explain what it does and point out bugs or improvements.'**
  String get cameraCodeAsk;

  /// No description provided for @orchestrator.
  ///
  /// In en, this message translates to:
  /// **'Robot team'**
  String get orchestrator;

  /// No description provided for @orchestratorHint.
  ///
  /// In en, this message translates to:
  /// **'Coordinator plans, specialist executes, verifier checks. The best AI for the task is picked automatically.'**
  String get orchestratorHint;

  /// No description provided for @orchestratorTask.
  ///
  /// In en, this message translates to:
  /// **'Describe the task'**
  String get orchestratorTask;

  /// No description provided for @orchestratorRun.
  ///
  /// In en, this message translates to:
  /// **'Orchestrate'**
  String get orchestratorRun;

  /// No description provided for @roleCoordinator.
  ///
  /// In en, this message translates to:
  /// **'Coordinator'**
  String get roleCoordinator;

  /// No description provided for @roleSpecialist.
  ///
  /// In en, this message translates to:
  /// **'Specialist'**
  String get roleSpecialist;

  /// No description provided for @roleVerifier.
  ///
  /// In en, this message translates to:
  /// **'Verifier'**
  String get roleVerifier;

  /// No description provided for @voiceCommandBuilds.
  ///
  /// In en, this message translates to:
  /// **'Opening GitHub to check the builds.'**
  String get voiceCommandBuilds;

  /// No description provided for @voiceCommandNothingToRegenerate.
  ///
  /// In en, this message translates to:
  /// **'There is no answer to regenerate yet.'**
  String get voiceCommandNothingToRegenerate;

  /// No description provided for @voiceCommandExplainErrorNeedText.
  ///
  /// In en, this message translates to:
  /// **'Paste the error first, then say \"explain this error\" again.'**
  String get voiceCommandExplainErrorNeedText;

  /// No description provided for @voiceCommandPromptLoaded.
  ///
  /// In en, this message translates to:
  /// **'Prompt \"{name}\" loaded. Complete it and send.'**
  String voiceCommandPromptLoaded(String name);

  /// No description provided for @voiceCommandPromptNotFound.
  ///
  /// In en, this message translates to:
  /// **'No prompt named \"{name}\" was found. Open the prompt library to see the names.'**
  String voiceCommandPromptNotFound(String name);

  /// No description provided for @navLab.
  ///
  /// In en, this message translates to:
  /// **'Defense Lab'**
  String get navLab;

  /// No description provided for @labIntro.
  ///
  /// In en, this message translates to:
  /// **'A defensive training corner: learn how common vulnerability patterns work and how the fix stops them. Authorized use only, synthetic data only, and nothing here ever runs a payload.'**
  String get labIntro;

  /// No description provided for @labAupTitle.
  ///
  /// In en, this message translates to:
  /// **'Acceptable use'**
  String get labAupTitle;

  /// No description provided for @labAupBody.
  ///
  /// In en, this message translates to:
  /// **'I will use this lab only to learn defense, only with the synthetic data provided, and never against systems I do not own or have written permission to test. I understand lab actions are recorded in the audit list below.'**
  String get labAupBody;

  /// No description provided for @labAupAccept.
  ///
  /// In en, this message translates to:
  /// **'I accept'**
  String get labAupAccept;

  /// No description provided for @labAupAccepted.
  ///
  /// In en, this message translates to:
  /// **'Accepted on {date}. Stored on this device.'**
  String labAupAccepted(String date);

  /// No description provided for @labLocked.
  ///
  /// In en, this message translates to:
  /// **'Accept the acceptable-use policy above to unlock the lab.'**
  String get labLocked;

  /// No description provided for @labSyntheticTitle.
  ///
  /// In en, this message translates to:
  /// **'Synthetic data only'**
  String get labSyntheticTitle;

  /// No description provided for @labSyntheticBody.
  ///
  /// In en, this message translates to:
  /// **'Every record below was invented on this device. Never type real personal data, real credentials or production data into the lab.'**
  String get labSyntheticBody;

  /// No description provided for @labRegenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate synthetic data'**
  String get labRegenerate;

  /// No description provided for @labScenariosTitle.
  ///
  /// In en, this message translates to:
  /// **'Pattern simulation'**
  String get labScenariosTitle;

  /// No description provided for @labScenariosBody.
  ///
  /// In en, this message translates to:
  /// **'Each scenario describes a vulnerability pattern in words and counts how many synthetic records it would reach, with the defense on or off. The pattern is never executed.'**
  String get labScenariosBody;

  /// No description provided for @labPatternLabel.
  ///
  /// In en, this message translates to:
  /// **'Pattern'**
  String get labPatternLabel;

  /// No description provided for @labDefenseLabel.
  ///
  /// In en, this message translates to:
  /// **'Defense'**
  String get labDefenseLabel;

  /// No description provided for @labDefenseToggle.
  ///
  /// In en, this message translates to:
  /// **'Defense on'**
  String get labDefenseToggle;

  /// No description provided for @labSimulate.
  ///
  /// In en, this message translates to:
  /// **'Simulate'**
  String get labSimulate;

  /// No description provided for @labResultBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked: 0 of {total} synthetic records reached.'**
  String labResultBlocked(int total);

  /// No description provided for @labResultExposed.
  ///
  /// In en, this message translates to:
  /// **'Exposed: {exposed} of {total} synthetic records would be reached. Turn the defense on and simulate again.'**
  String labResultExposed(int exposed, int total);

  /// No description provided for @labIsolationTitle.
  ///
  /// In en, this message translates to:
  /// **'Isolation check'**
  String get labIsolationTitle;

  /// No description provided for @labIsolationBody.
  ///
  /// In en, this message translates to:
  /// **'The same guardrails as a full lab (docs/SECURITY_LAB.md), checked here: accepted policy, synthetic data, no network, no payloads, audit on.'**
  String get labIsolationBody;

  /// No description provided for @labIsolationCheck.
  ///
  /// In en, this message translates to:
  /// **'Run isolation check'**
  String get labIsolationCheck;

  /// No description provided for @labCheckAup.
  ///
  /// In en, this message translates to:
  /// **'Acceptable-use policy accepted'**
  String get labCheckAup;

  /// No description provided for @labCheckSynthetic.
  ///
  /// In en, this message translates to:
  /// **'Synthetic data only'**
  String get labCheckSynthetic;

  /// No description provided for @labCheckNoNetwork.
  ///
  /// In en, this message translates to:
  /// **'No network use by the lab'**
  String get labCheckNoNetwork;

  /// No description provided for @labCheckNoPayloads.
  ///
  /// In en, this message translates to:
  /// **'Patterns described, never executed'**
  String get labCheckNoPayloads;

  /// No description provided for @labCheckAudit.
  ///
  /// In en, this message translates to:
  /// **'Audit recording on'**
  String get labCheckAudit;

  /// No description provided for @labAuditTitle.
  ///
  /// In en, this message translates to:
  /// **'Audit events'**
  String get labAuditTitle;

  /// No description provided for @labAuditEmpty.
  ///
  /// In en, this message translates to:
  /// **'No lab events yet.'**
  String get labAuditEmpty;

  /// No description provided for @labEventAup.
  ///
  /// In en, this message translates to:
  /// **'Acceptable-use policy accepted'**
  String get labEventAup;

  /// No description provided for @labEventSimulation.
  ///
  /// In en, this message translates to:
  /// **'Simulation run'**
  String get labEventSimulation;

  /// No description provided for @labEventRegenerated.
  ///
  /// In en, this message translates to:
  /// **'Synthetic data regenerated'**
  String get labEventRegenerated;

  /// No description provided for @labEventIsolation.
  ///
  /// In en, this message translates to:
  /// **'Isolation check run'**
  String get labEventIsolation;

  /// No description provided for @labDocsNote.
  ///
  /// In en, this message translates to:
  /// **'Running a full lab of your own? docs/SECURITY_LAB.md in the project describes the architecture: one HTTPS edge (ports 80/443 only), an isolated internal network with no egress, OAuth2/OIDC with MFA, acceptable-use acceptance, synthetic data only and a persistent audit trail.'**
  String get labDocsNote;

  /// No description provided for @guideTitle.
  ///
  /// In en, this message translates to:
  /// **'Beginner guide'**
  String get guideTitle;

  /// No description provided for @guideWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to Jarvinho'**
  String get guideWelcomeTitle;

  /// No description provided for @guideWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Jarvinho is a friendly helper that talks with the AI you choose, by text or voice. This short guide explains everything in plain words. You can reopen it any time with the ? button.'**
  String get guideWelcomeBody;

  /// No description provided for @guideWhatTitle.
  ///
  /// In en, this message translates to:
  /// **'What this app does'**
  String get guideWhatTitle;

  /// No description provided for @guideWhatBody.
  ///
  /// In en, this message translates to:
  /// **'Ask questions, paste code or an error, take a photo of code, check your GitHub projects and practice interviews. Answers can be read aloud. Your keys stay on your device; there is no Jarvinho server.'**
  String get guideWhatBody;

  /// No description provided for @guideTabsTitle.
  ///
  /// In en, this message translates to:
  /// **'The tabs at the bottom'**
  String get guideTabsTitle;

  /// No description provided for @guideTabsBody.
  ///
  /// In en, this message translates to:
  /// **'Chat: talk with the AI. Interview: practice job interviews. GitHub: see your projects, pull requests and builds. Defense Lab: safe security training with synthetic data. Settings: choose your AI, language and voice.'**
  String get guideTabsBody;

  /// No description provided for @guideFeaturesTitle.
  ///
  /// In en, this message translates to:
  /// **'Helpful buttons in Chat'**
  String get guideFeaturesTitle;

  /// No description provided for @guideFeaturesBody.
  ///
  /// In en, this message translates to:
  /// **'Camera: photograph code and ask about it. Prompt library: ready-made questions. Compare: ask every configured AI the same question. Robot team: several AIs plan, do and check a task. Shield: security check for your site or device. Speaker: read answers aloud or not.'**
  String get guideFeaturesBody;

  /// No description provided for @guideAiTitle.
  ///
  /// In en, this message translates to:
  /// **'AI, provider and API key'**
  String get guideAiTitle;

  /// No description provided for @guideAiBody.
  ///
  /// In en, this message translates to:
  /// **'AI is the smart program that answers. A provider is the company that runs it (for example Anthropic, OpenAI or Google), or your own computer with Ollama. An API key is a secret password that proves the account is yours. Demo mode needs no key. Never share your key with anyone.'**
  String get guideAiBody;

  /// No description provided for @guidePlainTitle.
  ///
  /// In en, this message translates to:
  /// **'Code in plain words'**
  String get guidePlainTitle;

  /// No description provided for @guidePlainBody.
  ///
  /// In en, this message translates to:
  /// **'Paste code, photograph it, or dictate it and say \"explain this code\". Jarvinho answers in everyday words: what it does, what it needs, what you can do next, and the hard words explained. Beginner mode in Settings keeps answers plain; it is on by default.'**
  String get guidePlainBody;

  /// No description provided for @guideVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Voice commands'**
  String get guideVoiceTitle;

  /// No description provided for @guideVoiceBody.
  ///
  /// In en, this message translates to:
  /// **'Tap the microphone and say, in Portuguese or English:\n• \"abre o guia\" / \"open guide\"\n• \"explica esse código\" / \"explain this code\"\n• \"explica esse erro\" / \"explain this error\"\n• \"abre as configurações\" / \"open settings\"\n• \"verifica os builds\" / \"check the builds\"\n• \"resume o PR 28\" / \"summarize PR 28\"\n• \"abre a câmera\" / \"open the camera\"\n• \"para de falar\" / \"stop speaking\"\nAnything else is sent as a normal message.'**
  String get guideVoiceBody;

  /// No description provided for @guideGlossaryTitle.
  ///
  /// In en, this message translates to:
  /// **'Words you may see'**
  String get guideGlossaryTitle;

  /// No description provided for @guideGlossaryPr.
  ///
  /// In en, this message translates to:
  /// **'PR (pull request): a proposed change to a project, waiting for review before it becomes part of it.'**
  String get guideGlossaryPr;

  /// No description provided for @guideGlossaryBuild.
  ///
  /// In en, this message translates to:
  /// **'Build: turning code into a working app or program, and checking it compiles without errors.'**
  String get guideGlossaryBuild;

  /// No description provided for @guideGlossaryCi.
  ///
  /// In en, this message translates to:
  /// **'CI (continuous integration): automatic checks that run on every change, like tests and builds, so problems are found early.'**
  String get guideGlossaryCi;

  /// No description provided for @guideGlossaryToken.
  ///
  /// In en, this message translates to:
  /// **'Token: a secret key an app uses to prove who it is, like the GitHub token in Settings. Treat it like a password.'**
  String get guideGlossaryToken;

  /// No description provided for @guideGlossaryRepo.
  ///
  /// In en, this message translates to:
  /// **'Repository (repo): the folder where a project lives on GitHub, with its code and history. Written as owner/name.'**
  String get guideGlossaryRepo;

  /// No description provided for @guideStart.
  ///
  /// In en, this message translates to:
  /// **'Start using Jarvinho'**
  String get guideStart;

  /// No description provided for @settingsBeginnerMode.
  ///
  /// In en, this message translates to:
  /// **'Beginner mode (plain language)'**
  String get settingsBeginnerMode;

  /// No description provided for @settingsBeginnerModeHint.
  ///
  /// In en, this message translates to:
  /// **'Answers use everyday words and explain technical terms. On by default.'**
  String get settingsBeginnerModeHint;

  /// No description provided for @plainCodeDetected.
  ///
  /// In en, this message translates to:
  /// **'That looks like code.'**
  String get plainCodeDetected;

  /// No description provided for @plainCodeExplain.
  ///
  /// In en, this message translates to:
  /// **'Explain in plain words'**
  String get plainCodeExplain;

  /// No description provided for @plainCodeAsk.
  ///
  /// In en, this message translates to:
  /// **'Explain this code to a complete beginner, in everyday words, with exactly these sections:\n1. What it does\n2. What it asks or needs (inputs, files, permissions, anything it expects)\n3. What you can do / next steps\n4. Words explained (a tiny glossary of the technical words above)\nDo not repeat secrets or private values from the code.\n\n{code}'**
  String plainCodeAsk(String code);

  /// No description provided for @plainCameraCodeAsk.
  ///
  /// In en, this message translates to:
  /// **'Read the code in this photo and explain it to a complete beginner in everyday words, with exactly these sections: 1. What it does 2. What it asks or needs 3. What you can do / next steps 4. Words explained (tiny glossary). Do not repeat secrets or private values.'**
  String get plainCameraCodeAsk;

  /// No description provided for @voiceCommandExplainCodeNeedText.
  ///
  /// In en, this message translates to:
  /// **'Paste or dictate the code first, then say \"explain this code\" again.'**
  String get voiceCommandExplainCodeNeedText;

  /// No description provided for @menuTitle.
  ///
  /// In en, this message translates to:
  /// **'What can I do for you?'**
  String get menuTitle;

  /// No description provided for @menuSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap one thing, or say \"open menu\" anytime.'**
  String get menuSubtitle;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up an AI'**
  String get setupTitle;

  /// No description provided for @setupIntro.
  ///
  /// In en, this message translates to:
  /// **'I will do the setup for you. Pick demo to start now, Ollama if it runs on your computer, or paste a cloud key once. I cannot create accounts or keys for you.'**
  String get setupIntro;

  /// No description provided for @setupDemo.
  ///
  /// In en, this message translates to:
  /// **'Start with demo (no key)'**
  String get setupDemo;

  /// No description provided for @setupOllama.
  ///
  /// In en, this message translates to:
  /// **'Use Ollama on my computer'**
  String get setupOllama;

  /// No description provided for @setupCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud AI: create a free key on the provider site, then paste it here once.'**
  String get setupCloud;

  /// No description provided for @setupPasteKey.
  ///
  /// In en, this message translates to:
  /// **'Paste your key here'**
  String get setupPasteKey;

  /// No description provided for @setupSaveTest.
  ///
  /// In en, this message translates to:
  /// **'Save and test for me'**
  String get setupSaveTest;

  /// No description provided for @setupDone.
  ///
  /// In en, this message translates to:
  /// **'All set! Your AI is configured and tested.'**
  String get setupDone;

  /// No description provided for @setupFailed.
  ///
  /// In en, this message translates to:
  /// **'That did not work yet.'**
  String get setupFailed;

  /// No description provided for @settingsNaturalVoice.
  ///
  /// In en, this message translates to:
  /// **'Natural voice: the best voice on this device is picked automatically. For a better Portuguese voice on Android, install the Google text-to-speech pt-BR voice.'**
  String get settingsNaturalVoice;

  /// No description provided for @settingsPersonality.
  ///
  /// In en, this message translates to:
  /// **'Personality: sarcastic and natural by default (change in code/settings)'**
  String get settingsPersonality;

  /// No description provided for @mcpTitle.
  ///
  /// In en, this message translates to:
  /// **'MCP connectors'**
  String get mcpTitle;

  /// No description provided for @mcpIntro.
  ///
  /// In en, this message translates to:
  /// **'Add an MCP server (GitHub, Google, Gmail, WhatsApp, Android…) by its HTTP address. I test it automatically and list its tools. Servers that only run as local programs (stdio) cannot run on a phone.'**
  String get mcpIntro;

  /// No description provided for @mcpName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get mcpName;

  /// No description provided for @mcpAddTest.
  ///
  /// In en, this message translates to:
  /// **'Add and test automatically'**
  String get mcpAddTest;

  /// No description provided for @mcpOk.
  ///
  /// In en, this message translates to:
  /// **'Connected! Tools found:'**
  String get mcpOk;

  /// No description provided for @mcpFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect.'**
  String get mcpFailed;

  /// No description provided for @firecrawlHelp.
  ///
  /// In en, this message translates to:
  /// **'Firecrawl reads websites for the AI: scrape turns one page into clean text, search finds pages from a question, and crawl reads many pages of a site. The address is already filled in. Paste your Firecrawl API key below (create one at firecrawl.dev/app/api-keys), or test without a key: scrape and search work free with limits, crawl needs a key. Then tap add and test — I check the connection automatically.'**
  String get firecrawlHelp;

  /// No description provided for @firecrawlApiKey.
  ///
  /// In en, this message translates to:
  /// **'Firecrawl API key (optional to test)'**
  String get firecrawlApiKey;

  /// No description provided for @firecrawlTryInput.
  ///
  /// In en, this message translates to:
  /// **'Page address or question to try'**
  String get firecrawlTryInput;

  /// No description provided for @firecrawlResearch.
  ///
  /// In en, this message translates to:
  /// **'Research with sources'**
  String get firecrawlResearch;

  /// No description provided for @firecrawlDomains.
  ///
  /// In en, this message translates to:
  /// **'Allowed domains (optional, e.g. github.com, docs.flutter.dev)'**
  String get firecrawlDomains;

  /// No description provided for @firecrawlLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Daily Firecrawl limit reached on this device. Try again tomorrow.'**
  String get firecrawlLimitReached;

  /// No description provided for @firecrawlSources.
  ///
  /// In en, this message translates to:
  /// **'Sources:'**
  String get firecrawlSources;

  /// No description provided for @firecrawlSavedMemory.
  ///
  /// In en, this message translates to:
  /// **'Saved to memory on this device.'**
  String get firecrawlSavedMemory;

  /// No description provided for @selfTestTitle.
  ///
  /// In en, this message translates to:
  /// **'Test my own system'**
  String get selfTestTitle;

  /// No description provided for @selfTestIntro.
  ///
  /// In en, this message translates to:
  /// **'Safe checks only, for a system you own or may test: public security headers, cookies and redirects, plus an OWASP checklist. No attacks, no payloads, nothing against third parties.'**
  String get selfTestIntro;

  /// No description provided for @selfTestDomain.
  ///
  /// In en, this message translates to:
  /// **'Your domain (example.com)'**
  String get selfTestDomain;

  /// No description provided for @selfTestOwn.
  ///
  /// In en, this message translates to:
  /// **'This system is mine, or I have written permission to test it'**
  String get selfTestOwn;

  /// No description provided for @selfTestRun.
  ///
  /// In en, this message translates to:
  /// **'Run safe checks'**
  String get selfTestRun;

  /// No description provided for @selfTestGate.
  ///
  /// In en, this message translates to:
  /// **'Type your domain and confirm ownership first.'**
  String get selfTestGate;

  /// No description provided for @selfTestHeadersOk.
  ///
  /// In en, this message translates to:
  /// **'Public headers look good. That does not prove the system is safe.'**
  String get selfTestHeadersOk;

  /// No description provided for @selfTestChecklist.
  ///
  /// In en, this message translates to:
  /// **'OWASP checklist to review with your team: access control, authentication+MFA, injection defenses (parameterized queries), XSS output encoding, secure cookies (HttpOnly/Secure/SameSite), CORS restricted, TLS/HSTS, rate limiting, dependencies updated, logs/audit, backups tested. Fix each ✗ above first.'**
  String get selfTestChecklist;

  /// No description provided for @selfTestFailed.
  ///
  /// In en, this message translates to:
  /// **'Check failed.'**
  String get selfTestFailed;

  /// No description provided for @setupDeepSeek.
  ///
  /// In en, this message translates to:
  /// **'Recommended to start: DeepSeek is low-cost and new accounts get free credits. Create your free key at the address below, then paste it here once. I cannot create the account for you.'**
  String get setupDeepSeek;

  /// No description provided for @daybreakHelp.
  ///
  /// In en, this message translates to:
  /// **'Daybreak is OpenAI\'s cyber-defense plugin for Codex: security scans, findings and fixes for your own repository. Honest limit: it runs locally on a computer and has no public internet address, so it cannot connect directly from the phone. If you run your own HTTP bridge to it, paste that bridge address and its token below, then tap add and test.'**
  String get daybreakHelp;

  /// No description provided for @malwarebytesHelp.
  ///
  /// In en, this message translates to:
  /// **'Malwarebytes checks whether a link, email, phone number or domain is known for scams or phishing, using Malwarebytes threat intelligence. The address is already filled in and it needs no account and no key: just tap add and test, and I check the connection automatically. Honest limit: this does not scan or clean your phone; it only checks items you share.'**
  String get malwarebytesHelp;

  /// No description provided for @privacyHawkHelp.
  ///
  /// In en, this message translates to:
  /// **'PrivacyHawk shows which companies hold your personal data, your Privacy Score, and can ask companies to delete your data. The address is already filled in, but it needs a PrivacyHawk account with OAuth sign-in (Google or Apple, the same method you used to create the account). Jarvinho has no sign-in window yet: paste an OAuth access token below if you have one, otherwise the automatic test will answer that sign-in is required.'**
  String get privacyHawkHelp;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'en',
    'es',
    'fr',
    'ja',
    'pt',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'pt':
      {
        switch (locale.countryCode) {
          case 'BR':
            return AppLocalizationsPtBr();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'ja':
      return AppLocalizationsJa();
    case 'pt':
      return AppLocalizationsPt();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
