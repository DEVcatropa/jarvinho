// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Jarvinho';

  @override
  String get navChat => '聊天';

  @override
  String get navGithub => 'GitHub';

  @override
  String get navSettings => '设置';

  @override
  String get chatHint => '输入消息…';

  @override
  String get chatEmpty => '问我关于你的代码、构建或拉取请求的问题。';

  @override
  String get send => '发送';

  @override
  String get listen => '说话';

  @override
  String get stopListening => '停止聆听';

  @override
  String get speakReplies => '朗读回复';

  @override
  String get copyAnswer => '复制回答';

  @override
  String get answerCopied => '已复制';

  @override
  String get copyAnswerFailed => '无法复制回答';

  @override
  String get clearHistory => '清除历史记录';

  @override
  String get clearHistoryConfirm => '删除此设备上保存的所有消息？此操作无法撤销。';

  @override
  String get historyCleared => '历史记录已清除。';

  @override
  String get regenerateAnswer => '重新生成回答';

  @override
  String get explainError => '解释错误';

  @override
  String get explainErrorDetected => '这看起来像一个错误。';

  @override
  String explainErrorAsk(String error) {
    return '用简单的话解释这个错误：是什么引起的、先看哪里、如何修复，如有帮助可给一个简短的例子。不要重复其中的私人值。\n\n$error';
  }

  @override
  String get settingsSpeechSpeed => '语音速度';

  @override
  String get speechSpeedSlow => '慢';

  @override
  String get speechSpeedNormal => '正常';

  @override
  String get speechSpeedFast => '快';

  @override
  String get voiceUnavailable => '此设备不支持语音输入。';

  @override
  String get thinking => '思考中…';

  @override
  String errorMessage(String message) {
    return '错误：$message';
  }

  @override
  String get noProviderConfigured => '请先在设置中配置 AI 服务商。';

  @override
  String get settingsProvider => 'AI 服务商';

  @override
  String get settingsModel => '模型';

  @override
  String get settingsApiKey => 'API 密钥';

  @override
  String get settingsApiKeyHint => '仅保存在此设备上';

  @override
  String get settingsOllamaUrl => 'Ollama 地址';

  @override
  String get settingsOllamaUrlHint => '例如 http://192.168.0.10:11434';

  @override
  String get settingsGithubToken => 'GitHub 令牌（只读）';

  @override
  String get settingsRepos => '仓库';

  @override
  String get settingsReposHint => 'owner/repo，用逗号分隔';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsLanguageSystem => '跟随系统';

  @override
  String get settingsMoreLanguages => '更多语言…';

  @override
  String get settingsSave => '保存';

  @override
  String get settingsSaved => '设置已保存。';

  @override
  String get invalidUrl => '请使用 HTTPS。只有在开启 Wi-Fi 选项后，局域网地址才能使用普通 HTTP。';

  @override
  String invalidRepo(String repo) {
    return '无效的仓库：$repo';
  }

  @override
  String get langPackDownloading => '正在下载语言包…';

  @override
  String langPackFailed(String locale) {
    return '无法加载 $locale 语言包，将使用英语。';
  }

  @override
  String langPackInstalled(String name) {
    return '已安装语言包：$name';
  }

  @override
  String get langPackPrompt => '选择要下载的语言';

  @override
  String get cancel => '取消';

  @override
  String get githubNoRepos => '在设置中添加仓库后即可在此查看。';

  @override
  String get githubRefresh => '刷新';

  @override
  String githubOpenPrs(int count) {
    return '未关闭的拉取请求：$count';
  }

  @override
  String get githubNoPrs => '没有未关闭的拉取请求。';

  @override
  String githubLastRun(String status) {
    return '最近一次构建：$status';
  }

  @override
  String get githubNoRuns => '还没有构建。';

  @override
  String get githubSummarize => '用 AI 总结';

  @override
  String get runSuccess => '通过';

  @override
  String get runFailure => '失败';

  @override
  String get runInProgress => '运行中';

  @override
  String get runCancelled => '已取消';

  @override
  String get privacyTagline => '只读。密钥仅保存在你的设备上。没有服务器。';

  @override
  String get demoReply =>
      '演示模式：这是一条示例回复。打开设置并选择一个 AI（Claude、OpenAI、兼容服务器或 Ollama），即可获得真实回复。';

  @override
  String get providerDemo => '演示（无需密钥）';

  @override
  String get providerCompatible => '兼容 OpenAI（OpenRouter、LM Studio、Groq 等）';

  @override
  String get settingsBaseUrl => '服务器地址（Base URL）';

  @override
  String get settingsBaseUrlHint => '例如 https://openrouter.ai/api/v1';

  @override
  String get settingsAllowLanHttp => '允许在我的 Wi-Fi 网络中使用未加密连接';

  @override
  String get settingsAllowLanHttpHint => '仅限 192.168.x.x 或 10.x.x.x 等局域网地址';

  @override
  String get settingsTestConnection => '测试连接';

  @override
  String get connectionOk => '连接正常。';

  @override
  String get securityCheck => '安全检查';

  @override
  String get checkSite => '网站';

  @override
  String get checkSystem => '系统或应用';

  @override
  String get checkComputer => '电脑';

  @override
  String get checkPhone => '手机';

  @override
  String get checkSiteHint => 'example.com';

  @override
  String get checkSiteInvalid => '请输入公开网站的地址，例如 example.com。';

  @override
  String get checkPermission => '它属于我，或我有书面测试许可';

  @override
  String get checkSiteNote =>
      '该地址会发送给 Mozilla 的免费服务 HTTP Observatory。它只读取网站公开显示的内容，不会进行攻击。';

  @override
  String get checkDeviceNote => 'Jarvinho 无法自行扫描设备。它会提问并指出薄弱点。切勿输入密码或密钥。';

  @override
  String get checkStart => '开始';

  @override
  String checkSiteAsk(String host) {
    return '网站 $host 的安全检查。请用简单的话按严重程度从高到低说明每个薄弱点以及修复方法。';
  }

  @override
  String checkDeviceAsk(String target) {
    return '安全检查：$target。它属于我或我已获得许可。请每次只问一个简短的问题，最多八个，不要询问密码或密钥。然后按严重程度从高到低列出薄弱点以及各自的修复方法。';
  }

  @override
  String checkResult(String host, String grade, int passed, int total) {
    return '$host：评级 $grade，$total 项检查中通过 $passed 项。';
  }

  @override
  String get checkFailed => '无法检查此网站。请确认地址正确且网站在线，一分钟后重试。';

  @override
  String get githubSummarizePr => '总结这个拉取请求';

  @override
  String githubPrSummaryTitle(String repo, int number) {
    return '$repo #$number 的总结';
  }

  @override
  String voiceCommandPullRequest(int number) {
    return '正在打开 GitHub：pull request #$number。';
  }

  @override
  String get buildFailedTitle => '构建失败';

  @override
  String buildFailedCount(int count) {
    return '$count 个仓库构建失败。点按一个听原因。';
  }

  @override
  String get navInterview => '面试';

  @override
  String get interviewIntro => '练习技术面试：选择主题和难度，用打字或语音回答每个问题，并获得纠正和评分。';

  @override
  String get interviewTopic => '主题';

  @override
  String get interviewTopicHint => '或输入你自己的主题';

  @override
  String get interviewLevel => '难度';

  @override
  String get interviewLevelBeginner => '初级';

  @override
  String get interviewLevelIntermediate => '中级';

  @override
  String get interviewLevelAdvanced => '高级';

  @override
  String get interviewTopicFlutter => 'Dart 和 Flutter';

  @override
  String get interviewTopicAlgorithms => '算法';

  @override
  String get interviewTopicDatabases => '数据库';

  @override
  String get interviewTopicSystemDesign => '系统设计';

  @override
  String get interviewTopicWeb => 'Web 开发';

  @override
  String get interviewTopicMobile => '移动开发';

  @override
  String interviewQuestion(int count) {
    return '问题 $count';
  }

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) {
    return '$files 个文件已更改，+$additions −$deletions 行';
  }

  @override
  String get interviewAnswerHint => '输入你的回答…';

  @override
  String get interviewSubmitAnswer => '发送回答';

  @override
  String get interviewYourAnswer => '你的回答';

  @override
  String get interviewFeedback => '反馈';

  @override
  String interviewScore(int score) {
    return '评分：$score/10';
  }

  @override
  String get githubPrNeedsToken => '无法读取这个拉取请求。如果仓库是私有的，请在设置中添加 GitHub 令牌。';

  @override
  String get githubPrRateLimited => 'GitHub 要求稍等片刻。请等一分钟再试。';

  @override
  String get githubPrSummaryFailed => '无法总结这个拉取请求。请检查网络连接后重试。';

  @override
  String get compareModels => '比较模型';

  @override
  String get compareHint => '每个 AI 只会收到这个问题，不带聊天记录。';

  @override
  String get compareQuestion => '问题';

  @override
  String get compareAsk => '向全部提问';

  @override
  String get compareUseAnswer => '使用这个回答';

  @override
  String get compareOnlyOne => '目前只设置了一个 AI。在设置中再添加一个，即可比较回答。';

  @override
  String get compareFailed => '这个 AI 没有回答。';

  @override
  String get promptLibrary => '提示词库';

  @override
  String get promptLibraryDev => '开发';

  @override
  String get promptLibrarySecurity => '安全';

  @override
  String get promptLibraryMine => '我的提示词';

  @override
  String get promptAdd => '添加提示词';

  @override
  String get promptName => '名称';

  @override
  String get promptText => '提示词文本';

  @override
  String get promptSave => '保存';

  @override
  String get promptDelete => '删除提示词';

  @override
  String get promptLibrarySecurityNote => '安全提示词与应用内置的离线安全知识库配合使用。';

  @override
  String get buildExplain => '为什么失败？';

  @override
  String get buildAllPassing => '所有构建都通过了。';

  @override
  String get interviewNextQuestion => '下一个问题';

  @override
  String get interviewEnd => '结束并总结';

  @override
  String get interviewSummary => '总结';

  @override
  String interviewAverageScore(String score) {
    return '平均评分：$score/10';
  }

  @override
  String interviewAnsweredCount(int count) {
    return '已回答问题：$count';
  }

  @override
  String get interviewNewPractice => '新的练习';

  @override
  String get cameraCode => '拍摄代码';

  @override
  String get cameraCodeAsk => '读取这张照片中的代码，转录并解释其作用，指出错误或改进之处。';

  @override
  String get orchestrator => '机器人团队';

  @override
  String get orchestratorHint => '协调者计划，专家执行，验证者检查。';

  @override
  String get orchestratorTask => '描述任务';

  @override
  String get orchestratorRun => '编排';

  @override
  String get roleCoordinator => '协调者';

  @override
  String get roleSpecialist => '专家';

  @override
  String get roleVerifier => '验证者';

  @override
  String get voiceCommandBuilds => '正在打开 GitHub 查看构建。';

  @override
  String get voiceCommandNothingToRegenerate => '还没有可以重新生成的回答。';

  @override
  String get voiceCommandExplainErrorNeedText => '请先粘贴错误，然后再说一次“解释这个错误”。';

  @override
  String voiceCommandPromptLoaded(String name) {
    return '已载入提示词“$name”。请补全后发送。';
  }

  @override
  String voiceCommandPromptNotFound(String name) {
    return '未找到名为“$name”的提示词。打开提示词库查看名称。';
  }

  @override
  String get navLab => '防御实验室';

  @override
  String get labIntro =>
      '防御训练区：了解常见漏洞模式如何运作以及修复如何阻止它们。仅限授权使用，仅使用合成数据，这里永远不会运行任何载荷。';

  @override
  String get labAupTitle => '可接受使用';

  @override
  String get labAupBody =>
      '我只会用这个实验室学习防御，只使用提供的合成数据，绝不针对我不拥有或没有书面许可测试的系统。我理解实验室操作会记录在下面的审计列表中。';

  @override
  String get labAupAccept => '我接受';

  @override
  String labAupAccepted(String date) {
    return '已于 $date 接受。保存在此设备上。';
  }

  @override
  String get labLocked => '接受上面的可接受使用政策以解锁实验室。';

  @override
  String get labSyntheticTitle => '仅合成数据';

  @override
  String get labSyntheticBody => '下面的每条记录都是在此设备上虚构的。切勿在实验室中输入真实个人数据、真实凭据或生产数据。';

  @override
  String get labRegenerate => '重新生成合成数据';

  @override
  String get labScenariosTitle => '模式模拟';

  @override
  String get labScenariosBody =>
      '每个场景用文字描述一种漏洞模式，并计算在开启或关闭防御时它会触及多少条合成记录。该模式永远不会被执行。';

  @override
  String get labPatternLabel => '模式';

  @override
  String get labDefenseLabel => '防御';

  @override
  String get labDefenseToggle => '开启防御';

  @override
  String get labSimulate => '模拟';

  @override
  String labResultBlocked(int total) {
    return '已阻止：$total 条合成记录中触及 0 条。';
  }

  @override
  String labResultExposed(int exposed, int total) {
    return '已暴露：$total 条合成记录中有 $exposed 条会被触及。开启防御后再次模拟。';
  }

  @override
  String get labIsolationTitle => '隔离检查';

  @override
  String get labIsolationBody =>
      '与完整实验室相同的防护（docs/SECURITY_LAB.md），在此检查：已接受政策、合成数据、无网络、无载荷、审计开启。';

  @override
  String get labIsolationCheck => '运行隔离检查';

  @override
  String get labCheckAup => '已接受可接受使用政策';

  @override
  String get labCheckSynthetic => '仅合成数据';

  @override
  String get labCheckNoNetwork => '实验室不使用网络';

  @override
  String get labCheckNoPayloads => '模式仅描述，永不执行';

  @override
  String get labCheckAudit => '审计记录开启';

  @override
  String get labAuditTitle => '审计事件';

  @override
  String get labAuditEmpty => '尚无实验室事件。';

  @override
  String get labEventAup => '已接受可接受使用政策';

  @override
  String get labEventSimulation => '已运行模拟';

  @override
  String get labEventRegenerated => '已重新生成合成数据';

  @override
  String get labEventIsolation => '已运行隔离检查';

  @override
  String get labDocsNote =>
      '要运行自己的完整实验室？项目中的 docs/SECURITY_LAB.md 描述了架构：一个 HTTPS 边缘（仅 80/443 端口）、无出口的隔离内部网络、带 MFA 的 OAuth2/OIDC、可接受使用接受、仅合成数据和持久审计记录。';

  @override
  String get guideTitle => '新手指南';

  @override
  String get guideWelcomeTitle => '欢迎使用 Jarvinho';

  @override
  String get guideWelcomeBody =>
      'Jarvinho 是一个友好的助手，可以用文字或语音与你选择的 AI 交谈。这份简短指南用通俗的话解释一切。你可以随时用 ? 按钮重新打开。';

  @override
  String get guideWhatTitle => '这个应用能做什么';

  @override
  String get guideWhatBody =>
      '可以提问、粘贴代码或错误、拍摄代码照片、查看 GitHub 项目并练习面试。回答可以朗读。你的密钥只保存在设备上；没有 Jarvinho 服务器。';

  @override
  String get guideTabsTitle => '底部的标签页';

  @override
  String get guideTabsBody =>
      '聊天：与 AI 交谈。面试：练习求职面试。GitHub：查看项目、拉取请求和构建。防御实验室：使用合成数据的安全培训。设置：选择 AI、语言和语音。';

  @override
  String get guideFeaturesTitle => '聊天中的实用按钮';

  @override
  String get guideFeaturesBody =>
      '相机：拍摄代码并提问。提示词库：现成的问题。比较：向所有已配置的 AI 问同一个问题。机器人团队：多个 AI 规划、执行并检查任务。盾牌：安全检查。扬声器：是否朗读回答。';

  @override
  String get guideAiTitle => 'AI、提供商和 API 密钥';

  @override
  String get guideAiBody =>
      'AI 是回答问题的智能程序。提供商是运行它的公司（例如 Anthropic、OpenAI 或 Google），或装有 Ollama 的你自己的电脑。API 密钥是证明账户属于你的秘密密码。演示模式不需要密钥。切勿与任何人分享密钥。';

  @override
  String get guidePlainTitle => '用通俗的话讲代码';

  @override
  String get guidePlainBody =>
      '粘贴代码、拍摄代码，或口述后说“解释这段代码”。Jarvinho 会用日常用语回答：它做什么、需要什么、你接下来能做什么，并解释难懂的词。设置中的新手模式让回答保持通俗；默认开启。';

  @override
  String get guideVoiceTitle => '语音命令';

  @override
  String get guideVoiceBody =>
      '点按麦克风，用葡萄牙语或英语说：\n• “abre o guia” / “open guide”\n• “explica esse código” / “explain this code”\n• “explica esse erro” / “explain this error”\n• “abre as configurações” / “open settings”\n• “verifica os builds” / “check the builds”\n• “resume o PR 28” / “summarize PR 28”\n• “abre a câmera” / “open the camera”\n• “para de falar” / “stop speaking”\n其他内容会作为普通消息发送。';

  @override
  String get guideGlossaryTitle => '你可能看到的词';

  @override
  String get guideGlossaryPr => 'PR（拉取请求）：对项目提出的更改，在成为项目一部分之前等待审查。';

  @override
  String get guideGlossaryBuild => '构建（build）：把代码变成可运行的应用或程序，并检查它能无错误地编译。';

  @override
  String get guideGlossaryCi => 'CI（持续集成）：每次更改时自动运行的检查，如测试和构建，以便尽早发现问题。';

  @override
  String get guideGlossaryToken =>
      '令牌（token）：应用用来证明身份的秘密密钥，如设置中的 GitHub 令牌。像密码一样对待它。';

  @override
  String get guideGlossaryRepo =>
      '仓库（repo）：项目在 GitHub 上的文件夹，包含代码和历史。写作 owner/name。';

  @override
  String get guideStart => '开始使用 Jarvinho';

  @override
  String get settingsBeginnerMode => '新手模式（通俗语言）';

  @override
  String get settingsBeginnerModeHint => '回答使用日常用语并解释技术术语。默认开启。';

  @override
  String get plainCodeDetected => '这看起来像代码。';

  @override
  String get plainCodeExplain => '用通俗的话解释';

  @override
  String plainCodeAsk(String code) {
    return '用日常用语向完全的新手解释这段代码，严格使用这些部分：\n1. 它做什么\n2. 它要求或需要什么（输入、文件、权限、它期望的东西）\n3. 你能做什么／下一步\n4. 词语解释（上面技术词的小词表）\n不要重复代码中的秘密或私人值。\n\n$code';
  }

  @override
  String get plainCameraCodeAsk =>
      '读取这张照片中的代码，用日常用语向完全的新手解释，严格使用这些部分：1. 它做什么 2. 它要求或需要什么 3. 你能做什么／下一步 4. 词语解释（小词表）。不要重复秘密或私人值。';

  @override
  String get voiceCommandExplainCodeNeedText => '请先粘贴或口述代码，然后再说一次“解释这段代码”。';

  @override
  String get menuTitle => '我能为你做什么？';

  @override
  String get menuSubtitle => '点一项，或随时说“打开菜单”。';

  @override
  String get setupTitle => '设置 AI';

  @override
  String get setupIntro => '我来完成设置。选择演示、Ollama，或粘贴一次密钥。我不能替你创建账户或密钥。';

  @override
  String get setupDemo => '用演示开始';

  @override
  String get setupOllama => '使用 Ollama';

  @override
  String get setupCloud => '云 AI：在提供商网站创建免费密钥并粘贴一次。';

  @override
  String get setupPasteKey => '粘贴密钥';

  @override
  String get setupSaveTest => '保存并测试';

  @override
  String get setupDone => '完成！AI 已设置并测试。';

  @override
  String get setupFailed => '还不行。';

  @override
  String get settingsNaturalVoice => '自动选择自然语音。';

  @override
  String get settingsPersonality => '性格：讽刺自然';

  @override
  String get mcpTitle => 'MCP 连接器';

  @override
  String get mcpIntro => '添加 HTTP MCP 服务器，我会自动测试。';

  @override
  String get mcpName => '名称';

  @override
  String get mcpAddTest => '添加并测试';

  @override
  String get mcpOk => '已连接！工具：';

  @override
  String get mcpFailed => '无法连接。';

  @override
  String get firecrawlHelp =>
      'Firecrawl 为 AI 读取网站：scrape 把一个页面变成干净文本，search 根据问题查找页面，crawl 读取一个网站的许多页面。地址已填好。粘贴你的 Firecrawl API 密钥（在 firecrawl.dev/app/api-keys 创建），或无密钥测试：scrape 和 search 免费但有限额，crawl 需要密钥。';

  @override
  String get firecrawlApiKey => 'Firecrawl API 密钥（测试时可选）';

  @override
  String get firecrawlTryInput => '要试的页面地址或问题';

  @override
  String get firecrawlResearch => '带来源调研';

  @override
  String get firecrawlDomains => '允许的域名（可选）';

  @override
  String get firecrawlLimitReached => '已达到 Firecrawl 每日上限。';

  @override
  String get firecrawlSources => '来源：';

  @override
  String get firecrawlSavedMemory => '已保存到本机内存。';

  @override
  String get selfTestTitle => '测试我的系统';

  @override
  String get selfTestIntro => '仅安全检查你自己的系统。';

  @override
  String get selfTestDomain => '你的域名';

  @override
  String get selfTestOwn => '这是我的系统或我有许可';

  @override
  String get selfTestRun => '运行检查';

  @override
  String get selfTestGate => '请填写域名并确认。';

  @override
  String get selfTestHeadersOk => '公开标头良好。';

  @override
  String get selfTestChecklist => 'OWASP 清单。';

  @override
  String get selfTestFailed => '检查失败。';

  @override
  String get setupDeepSeek =>
      '推荐从这里开始：DeepSeek 价格低，新账户有免费额度。在下方地址创建免费密钥，然后在此粘贴一次。我无法替你创建账户。';

  @override
  String get daybreakHelp =>
      'Daybreak 是 OpenAI 为 Codex 提供的网络防御插件。诚实的限制：它在电脑本地运行，没有公开互联网地址，所以不能从手机直接连接。如果你运行自己的 HTTP 桥接，把桥接地址和令牌粘贴在下面，再点添加并测试。';

  @override
  String get malwarebytesHelp =>
      'Malwarebytes 检查链接、邮箱、电话号码或域名是否涉及诈骗或钓鱼。地址已填好，无需账户和密钥：点添加并测试即可。诚实的限制：它不会扫描或清理你的手机，只检查你分享的内容。';

  @override
  String get privacyHawkHelp =>
      'PrivacyHawk 显示哪些公司持有你的个人数据，并可要求公司删除数据。地址已填好，但需要带 OAuth 登录（Google 或 Apple）的 PrivacyHawk 账户。Jarvinho 还没有登录窗口：如果你有 OAuth 访问令牌就粘贴在下面，否则自动测试会提示需要登录。';
}
