// Serves a downloaded language pack. Every getter falls back to English.
// When you add a key to app_en.arb, add its override here too
// (test/language_pack_test.dart checks that none is missing).

import '../../l10n/app_localizations_en.dart';
import 'language_pack.dart';

class PackLocalizations extends AppLocalizationsEn {
  PackLocalizations(this.pack) : super(pack.locale);
  final LanguagePack pack;

  String _s(String key, String english, [Map<String, Object> args = const {}]) {
    final v = pack.strings[key];
    if (v == null) return english;
    return v.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '${args[m.group(1)] ?? m.group(0)}');
  }

  @override
  String get appTitle => _s('appTitle', super.appTitle);

  @override
  String get navChat => _s('navChat', super.navChat);

  @override
  String get navGithub => _s('navGithub', super.navGithub);

  @override
  String get navSettings => _s('navSettings', super.navSettings);

  @override
  String get chatHint => _s('chatHint', super.chatHint);

  @override
  String get chatEmpty => _s('chatEmpty', super.chatEmpty);

  @override
  String get send => _s('send', super.send);

  @override
  String get listen => _s('listen', super.listen);

  @override
  String get stopListening => _s('stopListening', super.stopListening);

  @override
  String get speakReplies => _s('speakReplies', super.speakReplies);

  @override
  String get copyAnswer => _s('copyAnswer', super.copyAnswer);

  @override
  String get answerCopied => _s('answerCopied', super.answerCopied);

  @override
  String get copyAnswerFailed => _s('copyAnswerFailed', super.copyAnswerFailed);

  @override
  String get clearHistory => _s('clearHistory', super.clearHistory);

  @override
  String get clearHistoryConfirm => _s('clearHistoryConfirm', super.clearHistoryConfirm);

  @override
  String get historyCleared => _s('historyCleared', super.historyCleared);

  @override
  String get regenerateAnswer => _s('regenerateAnswer', super.regenerateAnswer);
  @override
  String get cameraCode => _s('cameraCode', super.cameraCode);
  @override
  String get cameraCodeAsk => _s('cameraCodeAsk', super.cameraCodeAsk);
  @override
  String get promptLibrary => _s('promptLibrary', super.promptLibrary);
  @override
  String get promptLibraryDev => _s('promptLibraryDev', super.promptLibraryDev);
  @override
  String get promptLibrarySecurity => _s('promptLibrarySecurity', super.promptLibrarySecurity);
  @override
  String get promptLibraryMine => _s('promptLibraryMine', super.promptLibraryMine);
  @override
  String get promptAdd => _s('promptAdd', super.promptAdd);
  @override
  String get promptName => _s('promptName', super.promptName);
  @override
  String get promptText => _s('promptText', super.promptText);
  @override
  String get promptSave => _s('promptSave', super.promptSave);
  @override
  String get promptDelete => _s('promptDelete', super.promptDelete);
  @override
  String get promptLibrarySecurityNote => _s('promptLibrarySecurityNote', super.promptLibrarySecurityNote);

  @override
  String get explainError => _s('explainError', super.explainError);

  @override
  String get explainErrorDetected => _s('explainErrorDetected', super.explainErrorDetected);

  @override
  String explainErrorAsk(String error) =>
      _s('explainErrorAsk', super.explainErrorAsk(error), {'error': error});

  @override
  String get buildFailedTitle => _s('buildFailedTitle', super.buildFailedTitle);
  @override
  String buildFailedCount(int count) => _s('buildFailedCount', super.buildFailedCount(count), {'count': count});
  @override
  String get buildExplain => _s('buildExplain', super.buildExplain);
  @override
  String get buildAllPassing => _s('buildAllPassing', super.buildAllPassing);

  @override
  String get settingsSpeechSpeed => _s('settingsSpeechSpeed', super.settingsSpeechSpeed);

  @override
  String get speechSpeedSlow => _s('speechSpeedSlow', super.speechSpeedSlow);

  @override
  String get speechSpeedNormal => _s('speechSpeedNormal', super.speechSpeedNormal);

  @override
  String get speechSpeedFast => _s('speechSpeedFast', super.speechSpeedFast);

  @override
  String get voiceUnavailable => _s('voiceUnavailable', super.voiceUnavailable);

  @override
  String get thinking => _s('thinking', super.thinking);

  @override
  String get noProviderConfigured => _s('noProviderConfigured', super.noProviderConfigured);

  @override
  String get settingsProvider => _s('settingsProvider', super.settingsProvider);

  @override
  String get settingsModel => _s('settingsModel', super.settingsModel);

  @override
  String get settingsApiKey => _s('settingsApiKey', super.settingsApiKey);

  @override
  String get settingsApiKeyHint => _s('settingsApiKeyHint', super.settingsApiKeyHint);

  @override
  String get settingsOllamaUrl => _s('settingsOllamaUrl', super.settingsOllamaUrl);

  @override
  String get settingsOllamaUrlHint => _s('settingsOllamaUrlHint', super.settingsOllamaUrlHint);

  @override
  String get settingsGithubToken => _s('settingsGithubToken', super.settingsGithubToken);

  @override
  String get settingsRepos => _s('settingsRepos', super.settingsRepos);

  @override
  String get settingsReposHint => _s('settingsReposHint', super.settingsReposHint);

  @override
  String get settingsLanguage => _s('settingsLanguage', super.settingsLanguage);

  @override
  String get settingsLanguageSystem => _s('settingsLanguageSystem', super.settingsLanguageSystem);

  @override
  String get settingsMoreLanguages => _s('settingsMoreLanguages', super.settingsMoreLanguages);

  @override
  String get settingsSave => _s('settingsSave', super.settingsSave);

  @override
  String get settingsSaved => _s('settingsSaved', super.settingsSaved);

  @override
  String get invalidUrl => _s('invalidUrl', super.invalidUrl);

  @override
  String get langPackDownloading => _s('langPackDownloading', super.langPackDownloading);

  @override
  String get langPackPrompt => _s('langPackPrompt', super.langPackPrompt);

  @override
  String get cancel => _s('cancel', super.cancel);

  @override
  String get githubNoRepos => _s('githubNoRepos', super.githubNoRepos);

  @override
  String get githubRefresh => _s('githubRefresh', super.githubRefresh);

  @override
  String get githubNoPrs => _s('githubNoPrs', super.githubNoPrs);

  @override
  String get githubNoRuns => _s('githubNoRuns', super.githubNoRuns);

  @override
  String get githubSummarize => _s('githubSummarize', super.githubSummarize);

  @override
  String get runSuccess => _s('runSuccess', super.runSuccess);

  @override
  String get runFailure => _s('runFailure', super.runFailure);

  @override
  String get runInProgress => _s('runInProgress', super.runInProgress);

  @override
  String get runCancelled => _s('runCancelled', super.runCancelled);

  @override
  String get privacyTagline => _s('privacyTagline', super.privacyTagline);

  @override
  String get demoReply => _s('demoReply', super.demoReply);

  @override
  String get providerDemo => _s('providerDemo', super.providerDemo);

  @override
  String get providerCompatible => _s('providerCompatible', super.providerCompatible);

  @override
  String get settingsBaseUrl => _s('settingsBaseUrl', super.settingsBaseUrl);

  @override
  String get settingsBaseUrlHint => _s('settingsBaseUrlHint', super.settingsBaseUrlHint);

  @override
  String get settingsAllowLanHttp => _s('settingsAllowLanHttp', super.settingsAllowLanHttp);

  @override
  String get settingsAllowLanHttpHint => _s('settingsAllowLanHttpHint', super.settingsAllowLanHttpHint);

  @override
  String get settingsTestConnection => _s('settingsTestConnection', super.settingsTestConnection);

  @override
  String get connectionOk => _s('connectionOk', super.connectionOk);

  @override
  String errorMessage(String message) =>
      _s('errorMessage', super.errorMessage(message), {'message': message});

  @override
  String invalidRepo(String repo) => _s('invalidRepo', super.invalidRepo(repo), {'repo': repo});

  @override
  String langPackFailed(String locale) =>
      _s('langPackFailed', super.langPackFailed(locale), {'locale': locale});

  @override
  String langPackInstalled(String name) =>
      _s('langPackInstalled', super.langPackInstalled(name), {'name': name});

  @override
  String githubOpenPrs(int count) => _s('githubOpenPrs', super.githubOpenPrs(count), {'count': count});

  @override
  String githubLastRun(String status) => _s('githubLastRun', super.githubLastRun(status), {'status': status});

  @override
  String get securityCheck => _s('securityCheck', super.securityCheck);

  @override
  String get checkSite => _s('checkSite', super.checkSite);

  @override
  String get checkSystem => _s('checkSystem', super.checkSystem);

  @override
  String get checkComputer => _s('checkComputer', super.checkComputer);

  @override
  String get checkPhone => _s('checkPhone', super.checkPhone);

  @override
  String get checkSiteHint => _s('checkSiteHint', super.checkSiteHint);

  @override
  String get checkSiteInvalid => _s('checkSiteInvalid', super.checkSiteInvalid);

  @override
  String get checkPermission => _s('checkPermission', super.checkPermission);

  @override
  String get checkSiteNote => _s('checkSiteNote', super.checkSiteNote);

  @override
  String get checkDeviceNote => _s('checkDeviceNote', super.checkDeviceNote);

  @override
  String get checkStart => _s('checkStart', super.checkStart);

  @override
  String checkSiteAsk(String host) => _s('checkSiteAsk', super.checkSiteAsk(host), {'host': host});

  @override
  String checkDeviceAsk(String target) => _s('checkDeviceAsk', super.checkDeviceAsk(target), {'target': target});

  @override
  String checkResult(String host, String grade, int passed, int total) => _s('checkResult', super.checkResult(host, grade, passed, total), {'host': host, 'grade': grade, 'passed': passed, 'total': total});

  @override
  String get checkFailed => _s('checkFailed', super.checkFailed);

  @override
  String get githubSummarizePr => _s('githubSummarizePr', super.githubSummarizePr);

  @override
  String githubPrSummaryTitle(String repo, int number) =>
      _s('githubPrSummaryTitle', super.githubPrSummaryTitle(repo, number), {'repo': repo, 'number': number});

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) => _s(
    'githubPrFilesChanged',
    super.githubPrFilesChanged(files, additions, deletions),
    {'files': files, 'additions': additions, 'deletions': deletions},
  );

  @override
  String get githubPrNeedsToken => _s('githubPrNeedsToken', super.githubPrNeedsToken);

  @override
  String get githubPrRateLimited => _s('githubPrRateLimited', super.githubPrRateLimited);

  @override
  String get githubPrSummaryFailed => _s('githubPrSummaryFailed', super.githubPrSummaryFailed);
  @override
  String get compareModels => _s('compareModels', super.compareModels);

  @override
  String get compareHint => _s('compareHint', super.compareHint);

  @override
  String get compareQuestion => _s('compareQuestion', super.compareQuestion);

  @override
  String get compareAsk => _s('compareAsk', super.compareAsk);

  @override
  String get compareUseAnswer => _s('compareUseAnswer', super.compareUseAnswer);

  @override
  String get compareOnlyOne => _s('compareOnlyOne', super.compareOnlyOne);

  @override
  String get compareFailed => _s('compareFailed', super.compareFailed);
  @override
  String get navInterview => _s('navInterview', super.navInterview);

  @override
  String get interviewIntro => _s('interviewIntro', super.interviewIntro);

  @override
  String get interviewTopic => _s('interviewTopic', super.interviewTopic);

  @override
  String get interviewTopicHint => _s('interviewTopicHint', super.interviewTopicHint);

  @override
  String get interviewLevel => _s('interviewLevel', super.interviewLevel);

  @override
  String get interviewLevelBeginner => _s('interviewLevelBeginner', super.interviewLevelBeginner);

  @override
  String get interviewLevelIntermediate => _s('interviewLevelIntermediate', super.interviewLevelIntermediate);

  @override
  String get interviewLevelAdvanced => _s('interviewLevelAdvanced', super.interviewLevelAdvanced);

  @override
  String get interviewTopicFlutter => _s('interviewTopicFlutter', super.interviewTopicFlutter);

  @override
  String get interviewTopicAlgorithms => _s('interviewTopicAlgorithms', super.interviewTopicAlgorithms);

  @override
  String get interviewTopicDatabases => _s('interviewTopicDatabases', super.interviewTopicDatabases);

  @override
  String get interviewTopicSystemDesign => _s('interviewTopicSystemDesign', super.interviewTopicSystemDesign);

  @override
  String get interviewTopicWeb => _s('interviewTopicWeb', super.interviewTopicWeb);

  @override
  String get interviewTopicMobile => _s('interviewTopicMobile', super.interviewTopicMobile);

  @override
  String interviewQuestion(int count) => _s('interviewQuestion', super.interviewQuestion(count), {'count': count});

  @override
  String get interviewAnswerHint => _s('interviewAnswerHint', super.interviewAnswerHint);

  @override
  String get interviewSubmitAnswer => _s('interviewSubmitAnswer', super.interviewSubmitAnswer);

  @override
  String get interviewYourAnswer => _s('interviewYourAnswer', super.interviewYourAnswer);

  @override
  String get interviewFeedback => _s('interviewFeedback', super.interviewFeedback);

  @override
  String interviewScore(int score) => _s('interviewScore', super.interviewScore(score), {'score': score});

  @override
  String get interviewNextQuestion => _s('interviewNextQuestion', super.interviewNextQuestion);

  @override
  String get interviewEnd => _s('interviewEnd', super.interviewEnd);

  @override
  String get interviewSummary => _s('interviewSummary', super.interviewSummary);

  @override
  String interviewAverageScore(String score) => _s('interviewAverageScore', super.interviewAverageScore(score), {'score': score});

  @override
  String interviewAnsweredCount(int count) => _s('interviewAnsweredCount', super.interviewAnsweredCount(count), {'count': count});

  @override
  String get interviewNewPractice => _s('interviewNewPractice', super.interviewNewPractice);

  @override
  String get orchestrator => _s('orchestrator', super.orchestrator);

  @override
  String get orchestratorHint => _s('orchestratorHint', super.orchestratorHint);

  @override
  String get orchestratorTask => _s('orchestratorTask', super.orchestratorTask);

  @override
  String get orchestratorRun => _s('orchestratorRun', super.orchestratorRun);

  @override
  String get roleCoordinator => _s('roleCoordinator', super.roleCoordinator);

  @override
  String get roleSpecialist => _s('roleSpecialist', super.roleSpecialist);

  @override
  String get roleVerifier => _s('roleVerifier', super.roleVerifier);

  @override
  String voiceCommandPullRequest(int number) =>
      _s('voiceCommandPullRequest', super.voiceCommandPullRequest(number), {'number': number});

  @override
  String get voiceCommandBuilds => _s('voiceCommandBuilds', super.voiceCommandBuilds);

  @override
  String get voiceCommandNothingToRegenerate =>
      _s('voiceCommandNothingToRegenerate', super.voiceCommandNothingToRegenerate);

  @override
  String get voiceCommandExplainErrorNeedText => _s('voiceCommandExplainErrorNeedText', super.voiceCommandExplainErrorNeedText);

  @override
  String voiceCommandPromptLoaded(String name) =>
      _s('voiceCommandPromptLoaded', super.voiceCommandPromptLoaded(name), {'name': name});

  @override
  String voiceCommandPromptNotFound(String name) =>
      _s('voiceCommandPromptNotFound', super.voiceCommandPromptNotFound(name), {'name': name});

  @override
  String get navLab => _s('navLab', super.navLab);

  @override
  String get labIntro => _s('labIntro', super.labIntro);

  @override
  String get labAupTitle => _s('labAupTitle', super.labAupTitle);

  @override
  String get labAupBody => _s('labAupBody', super.labAupBody);

  @override
  String get labAupAccept => _s('labAupAccept', super.labAupAccept);

  @override
  String labAupAccepted(String date) =>
      _s('labAupAccepted', super.labAupAccepted(date), {'date': date});

  @override
  String get labLocked => _s('labLocked', super.labLocked);

  @override
  String get labSyntheticTitle => _s('labSyntheticTitle', super.labSyntheticTitle);

  @override
  String get labSyntheticBody => _s('labSyntheticBody', super.labSyntheticBody);

  @override
  String get labRegenerate => _s('labRegenerate', super.labRegenerate);

  @override
  String get labScenariosTitle => _s('labScenariosTitle', super.labScenariosTitle);

  @override
  String get labScenariosBody => _s('labScenariosBody', super.labScenariosBody);

  @override
  String get labPatternLabel => _s('labPatternLabel', super.labPatternLabel);

  @override
  String get labDefenseLabel => _s('labDefenseLabel', super.labDefenseLabel);

  @override
  String get labDefenseToggle => _s('labDefenseToggle', super.labDefenseToggle);

  @override
  String get labSimulate => _s('labSimulate', super.labSimulate);

  @override
  String labResultBlocked(int total) =>
      _s('labResultBlocked', super.labResultBlocked(total), {'total': total});

  @override
  String labResultExposed(int exposed, int total) =>
      _s('labResultExposed', super.labResultExposed(exposed, total), {'exposed': exposed, 'total': total});

  @override
  String get labIsolationTitle => _s('labIsolationTitle', super.labIsolationTitle);

  @override
  String get labIsolationBody => _s('labIsolationBody', super.labIsolationBody);

  @override
  String get labIsolationCheck => _s('labIsolationCheck', super.labIsolationCheck);

  @override
  String get labCheckAup => _s('labCheckAup', super.labCheckAup);

  @override
  String get labCheckSynthetic => _s('labCheckSynthetic', super.labCheckSynthetic);

  @override
  String get labCheckNoNetwork => _s('labCheckNoNetwork', super.labCheckNoNetwork);

  @override
  String get labCheckNoPayloads => _s('labCheckNoPayloads', super.labCheckNoPayloads);

  @override
  String get labCheckAudit => _s('labCheckAudit', super.labCheckAudit);

  @override
  String get labAuditTitle => _s('labAuditTitle', super.labAuditTitle);

  @override
  String get labAuditEmpty => _s('labAuditEmpty', super.labAuditEmpty);

  @override
  String get labEventAup => _s('labEventAup', super.labEventAup);

  @override
  String get labEventSimulation => _s('labEventSimulation', super.labEventSimulation);

  @override
  String get labEventRegenerated => _s('labEventRegenerated', super.labEventRegenerated);

  @override
  String get labEventIsolation => _s('labEventIsolation', super.labEventIsolation);

  @override
  String get labDocsNote => _s('labDocsNote', super.labDocsNote);

  @override
  String get guideTitle => _s('guideTitle', super.guideTitle);

  @override
  String get guideWelcomeTitle => _s('guideWelcomeTitle', super.guideWelcomeTitle);

  @override
  String get guideWelcomeBody => _s('guideWelcomeBody', super.guideWelcomeBody);

  @override
  String get guideWhatTitle => _s('guideWhatTitle', super.guideWhatTitle);

  @override
  String get guideWhatBody => _s('guideWhatBody', super.guideWhatBody);

  @override
  String get guideTabsTitle => _s('guideTabsTitle', super.guideTabsTitle);

  @override
  String get guideTabsBody => _s('guideTabsBody', super.guideTabsBody);

  @override
  String get guideFeaturesTitle => _s('guideFeaturesTitle', super.guideFeaturesTitle);

  @override
  String get guideFeaturesBody => _s('guideFeaturesBody', super.guideFeaturesBody);

  @override
  String get guideAiTitle => _s('guideAiTitle', super.guideAiTitle);

  @override
  String get guideAiBody => _s('guideAiBody', super.guideAiBody);

  @override
  String get guidePlainTitle => _s('guidePlainTitle', super.guidePlainTitle);

  @override
  String get guidePlainBody => _s('guidePlainBody', super.guidePlainBody);

  @override
  String get guideVoiceTitle => _s('guideVoiceTitle', super.guideVoiceTitle);

  @override
  String get guideVoiceBody => _s('guideVoiceBody', super.guideVoiceBody);

  @override
  String get guideGlossaryTitle => _s('guideGlossaryTitle', super.guideGlossaryTitle);

  @override
  String get guideGlossaryPr => _s('guideGlossaryPr', super.guideGlossaryPr);

  @override
  String get guideGlossaryBuild => _s('guideGlossaryBuild', super.guideGlossaryBuild);

  @override
  String get guideGlossaryCi => _s('guideGlossaryCi', super.guideGlossaryCi);

  @override
  String get guideGlossaryToken => _s('guideGlossaryToken', super.guideGlossaryToken);

  @override
  String get guideGlossaryRepo => _s('guideGlossaryRepo', super.guideGlossaryRepo);

  @override
  String get guideStart => _s('guideStart', super.guideStart);

  @override
  String get settingsBeginnerMode => _s('settingsBeginnerMode', super.settingsBeginnerMode);

  @override
  String get settingsBeginnerModeHint => _s('settingsBeginnerModeHint', super.settingsBeginnerModeHint);

  @override
  String get plainCodeDetected => _s('plainCodeDetected', super.plainCodeDetected);

  @override
  String get plainCodeExplain => _s('plainCodeExplain', super.plainCodeExplain);

  @override
  String plainCodeAsk(String code) =>
      _s('plainCodeAsk', super.plainCodeAsk(code), {'code': code});

  @override
  String get plainCameraCodeAsk => _s('plainCameraCodeAsk', super.plainCameraCodeAsk);

  @override
  String get voiceCommandExplainCodeNeedText => _s('voiceCommandExplainCodeNeedText', super.voiceCommandExplainCodeNeedText);

  @override
  String get menuTitle => _s('menuTitle', super.menuTitle);

  @override
  String get menuSubtitle => _s('menuSubtitle', super.menuSubtitle);

  @override
  String get setupTitle => _s('setupTitle', super.setupTitle);
  @override
  String get setupDeepSeek => _s('setupDeepSeek', super.setupDeepSeek);

  @override
  String get setupIntro => _s('setupIntro', super.setupIntro);

  @override
  String get setupDemo => _s('setupDemo', super.setupDemo);

  @override
  String get setupOllama => _s('setupOllama', super.setupOllama);

  @override
  String get setupCloud => _s('setupCloud', super.setupCloud);

  @override
  String get setupPasteKey => _s('setupPasteKey', super.setupPasteKey);

  @override
  String get setupSaveTest => _s('setupSaveTest', super.setupSaveTest);

  @override
  String get setupDone => _s('setupDone', super.setupDone);

  @override
  String get setupFailed => _s('setupFailed', super.setupFailed);

  @override
  String get settingsNaturalVoice => _s('settingsNaturalVoice', super.settingsNaturalVoice);

  @override
  String get settingsPersonality => _s('settingsPersonality', super.settingsPersonality);

  @override
  String get mcpTitle => _s('mcpTitle', super.mcpTitle);

  @override
  String get mcpIntro => _s('mcpIntro', super.mcpIntro);

  @override
  String get mcpName => _s('mcpName', super.mcpName);

  @override
  String get mcpAddTest => _s('mcpAddTest', super.mcpAddTest);

  @override
  String get mcpOk => _s('mcpOk', super.mcpOk);

  @override
  String get mcpFailed => _s('mcpFailed', super.mcpFailed);

  @override
  String get firecrawlHelp => _s('firecrawlHelp', super.firecrawlHelp);

  @override
  String get firecrawlApiKey => _s('firecrawlApiKey', super.firecrawlApiKey);

  @override
  String get firecrawlTryInput => _s('firecrawlTryInput', super.firecrawlTryInput);

  @override
  String get firecrawlResearch => _s('firecrawlResearch', super.firecrawlResearch);

  @override
  String get firecrawlDomains => _s('firecrawlDomains', super.firecrawlDomains);

  @override
  String get firecrawlLimitReached => _s('firecrawlLimitReached', super.firecrawlLimitReached);

  @override
  String get firecrawlSources => _s('firecrawlSources', super.firecrawlSources);

  @override
  String get firecrawlSavedMemory => _s('firecrawlSavedMemory', super.firecrawlSavedMemory);

  @override
  String get selfTestTitle => _s('selfTestTitle', super.selfTestTitle);

  @override
  String get selfTestIntro => _s('selfTestIntro', super.selfTestIntro);

  @override
  String get selfTestDomain => _s('selfTestDomain', super.selfTestDomain);

  @override
  String get selfTestOwn => _s('selfTestOwn', super.selfTestOwn);

  @override
  String get selfTestRun => _s('selfTestRun', super.selfTestRun);

  @override
  String get selfTestGate => _s('selfTestGate', super.selfTestGate);

  @override
  String get selfTestHeadersOk => _s('selfTestHeadersOk', super.selfTestHeadersOk);

  @override
  String get selfTestChecklist => _s('selfTestChecklist', super.selfTestChecklist);

  @override
  String get selfTestFailed => _s('selfTestFailed', super.selfTestFailed);
  @override
  String get malwarebytesHelp => _s('malwarebytesHelp', super.malwarebytesHelp);
  @override
  String get privacyHawkHelp => _s('privacyHawkHelp', super.privacyHawkHelp);
  @override
  String get daybreakHelp => _s('daybreakHelp', super.daybreakHelp);
}
