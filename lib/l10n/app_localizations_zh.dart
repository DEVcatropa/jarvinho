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
}
