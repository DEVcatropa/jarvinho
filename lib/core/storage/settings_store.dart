import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../llm/anthropic_provider.dart';
import '../llm/deepseek_provider.dart';
import '../llm/gemini_provider.dart';
import '../llm/ollama_provider.dart';
import '../llm/openai_provider.dart';
import '../net/host_allowlist.dart';

enum ProviderKind { demo, deepseek, anthropic, openai, gemini, compatible, ollama }

/// How fast Jarvinho speaks. [rate] is the flutter_tts speech rate
/// (0.0 to 1.0; 0.5 is the platform default).
enum SpeechSpeed {
  slow(0.35),
  normal(0.5),
  fast(0.65);

  const SpeechSpeed(this.rate);
  final double rate;
}

/// Secrets kept only in secure storage. Each one goes only to its own provider.
enum Personality { normal, sarcastic, funny }

enum Secret { deepseekKey, anthropicKey, openaiKey, geminiKey, compatibleKey, githubToken }

/// Non-secret settings. Keys and tokens never live here.
class AppSettings {
  const AppSettings({
    this.provider = ProviderKind.demo,
    this.model = 'demo',
    this.ollamaUrl = 'http://192.168.0.10:11434',
    this.compatibleUrl = 'https://openrouter.ai/api/v1',
    this.allowLanHttp = false,
    this.localeCode,
    this.speechSpeed = SpeechSpeed.normal,
    this.repos = const [],
    this.beginnerMode = true,
    this.seenWelcome = false,
    this.personality = Personality.sarcastic,
  });

  final ProviderKind provider;
  final String model;
  final String ollamaUrl;

  /// Base URL of an OpenAI-compatible server. The user adds this host explicitly.
  final String compatibleUrl;

  /// Opt-in for plain HTTP to a local-network address (Ollama, LM Studio).
  final bool allowLanHttp;

  /// null = follow the system language.
  final String? localeCode;
  final SpeechSpeed speechSpeed;
  final List<String> repos;

  /// Plain-language answers by default; experienced users can turn
  /// this off in Settings for shorter, technical replies.
  final bool beginnerMode;

  /// The first-run welcome/guide has been shown and dismissed.
  final bool seenWelcome;
  final Personality personality;

  static String defaultModelFor(ProviderKind p) => switch (p) {
    ProviderKind.demo => 'demo',
    ProviderKind.deepseek => DeepSeekProvider.defaultModel,
    ProviderKind.anthropic => AnthropicProvider.defaultModel,
    ProviderKind.openai => OpenAiProvider.defaultModel,
    ProviderKind.gemini => GeminiProvider.defaultModel,
    ProviderKind.compatible => '',
    ProviderKind.ollama => OllamaProvider.defaultModel,
  };

  static List<String> modelsFor(ProviderKind p) => switch (p) {
    ProviderKind.demo => const ['demo'],
    ProviderKind.deepseek => DeepSeekProvider.models,
    ProviderKind.anthropic => AnthropicProvider.models,
    ProviderKind.openai => OpenAiProvider.models,
    ProviderKind.gemini => GeminiProvider.models,
    ProviderKind.compatible => const [],
    ProviderKind.ollama => OllamaProvider.models,
  };

  /// The user-typed server address the current provider uses, if any.
  String? get userServerUrl => switch (provider) {
    ProviderKind.ollama => ollamaUrl,
    ProviderKind.compatible => compatibleUrl,
    _ => null,
  };

  AppSettings copyWith({
    ProviderKind? provider,
    String? model,
    String? ollamaUrl,
    String? compatibleUrl,
    bool? allowLanHttp,
    String? Function()? localeCode,
    SpeechSpeed? speechSpeed,
    List<String>? repos,
    bool? beginnerMode,
    bool? seenWelcome,
    Personality? personality,
  }) => AppSettings(
    provider: provider ?? this.provider,
    model: model ?? this.model,
    ollamaUrl: ollamaUrl ?? this.ollamaUrl,
    compatibleUrl: compatibleUrl ?? this.compatibleUrl,
    allowLanHttp: allowLanHttp ?? this.allowLanHttp,
    localeCode: localeCode != null ? localeCode() : this.localeCode,
    speechSpeed: speechSpeed ?? this.speechSpeed,
    repos: repos ?? this.repos,
    beginnerMode: beginnerMode ?? this.beginnerMode,
    seenWelcome: seenWelcome ?? this.seenWelcome,
    personality: personality ?? this.personality,
  );
}

final repoPattern = RegExp(r'^[A-Za-z0-9-]{1,39}/[A-Za-z0-9._-]{1,100}$');

/// True when [s] has a user server address the allowlist accepts (or needs none).
bool userServerAllowed(AppSettings s) =>
    s.userServerUrl == null || isAllowedUserUrl(s.userServerUrl!, allowLanHttp: s.allowLanHttp);

class SettingsStore {
  SettingsStore(this._prefs, [FlutterSecureStorage? secure])
    : _secure = secure ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secure;

  SharedPreferences get prefs => _prefs;

  AppSettings load() {
    const d = AppSettings();
    final provider = ProviderKind.values.asNameMap()[_prefs.getString('provider')] ?? d.provider;
    return AppSettings(
      provider: provider,
      model: _prefs.getString('model') ?? AppSettings.defaultModelFor(provider),
      ollamaUrl: _prefs.getString('ollamaUrl') ?? d.ollamaUrl,
      compatibleUrl: _prefs.getString('compatibleUrl') ?? d.compatibleUrl,
      allowLanHttp: _prefs.getBool('allowLanHttp') ?? false,
      localeCode: _prefs.getString('locale'),
      speechSpeed: SpeechSpeed.values.asNameMap()[_prefs.getString('speechSpeed')] ?? d.speechSpeed,
      repos: (_prefs.getStringList('repos') ?? []).where(repoPattern.hasMatch).toList(),
      beginnerMode: _prefs.getBool('beginnerMode') ?? true,
      seenWelcome: _prefs.getBool('seenWelcome') ?? false,
      personality: Personality.values.asNameMap()[_prefs.getString('personality')] ?? Personality.sarcastic,
    );
  }

  Future<void> save(AppSettings s) async {
    await _prefs.setString('provider', s.provider.name);
    await _prefs.setString('model', s.model);
    await _prefs.setString('ollamaUrl', s.ollamaUrl);
    await _prefs.setString('compatibleUrl', s.compatibleUrl);
    await _prefs.setBool('allowLanHttp', s.allowLanHttp);
    if (s.localeCode == null) {
      await _prefs.remove('locale');
    } else {
      await _prefs.setString('locale', s.localeCode!);
    }
    await _prefs.setString('speechSpeed', s.speechSpeed.name);
    await _prefs.setStringList('repos', s.repos);
    await _prefs.setBool('beginnerMode', s.beginnerMode);
    await _prefs.setBool('seenWelcome', s.seenWelcome);
    await _prefs.setString('personality', s.personality.name);
  }

  Future<String?> readSecret(Secret s) => _secure.read(key: s.name);

  /// Empty value deletes the secret.
  Future<void> writeSecret(Secret s, String value) =>
      value.isEmpty ? _secure.delete(key: s.name) : _secure.write(key: s.name, value: value);
}
