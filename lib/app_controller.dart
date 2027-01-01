import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'core/l10n/language_pack.dart';
import 'core/l10n/pack_localizations.dart';
import 'core/llm/anthropic_provider.dart';
import 'core/llm/demo_provider.dart';
import 'core/llm/gemini_provider.dart';
import 'core/llm/llm_provider.dart';
import 'core/llm/ollama_provider.dart';
import 'core/llm/openai_provider.dart';
import 'core/net/host_allowlist.dart';
import 'core/storage/chat_history_store.dart';
import 'core/storage/settings_store.dart';
import 'core/voice/voice_service.dart';
import 'l10n/app_localizations.dart';

/// Native names of the bundled languages, used to tell the AI which language to answer in.
const bundledLanguageNames = {
  'en': 'English',
  'pt_BR': 'Português (Brasil)',
  'es': 'Español',
  'fr': 'Français',
  'ja': '日本語',
  'zh': '中文',
};

/// App-wide state: settings, the active language pack and services.
class AppController extends ChangeNotifier {
  AppController(this.store, {http.Client? inner})
    : settings = store.load(),
      history = ChatHistoryStore(store.prefs) {
    // The only user-typed host allowed is the server of the current provider.
    client = AllowlistClient(() => [?settings.userServerUrl], () => settings.allowLanHttp, inner);
    packs = LanguagePackService(store.prefs, client: client);
  }

  final SettingsStore store;

  /// The saved conversation, reloaded by the chat screen on start.
  final ChatHistoryStore history;

  /// Every network request of the app goes through this allowlisted client.
  late final http.Client client;
  late final LanguagePackService packs;
  final voice = VoiceService();
  AppSettings settings;
  LanguagePack? pack;

  Future<void> init() async {
    final code = settings.localeCode;
    if (code != null && !_isBundled(code)) {
      pack = await packs.cached(code);
      if (pack == null) settings = settings.copyWith(localeCode: () => null);
    }
    notifyListeners();
  }

  static bool _isBundled(String code) => bundledLanguageNames.containsKey(code);

  Locale? get locale {
    final code = settings.localeCode;
    if (code == null) return null;
    final p = code.split('_');
    return Locale(p[0], p.length > 1 ? p[1] : null);
  }

  /// Language tag for voice and for the AI, taken from the language actually shown.
  String languageTag(BuildContext context) {
    final l = Localizations.localeOf(context);
    return l.countryCode == null ? l.languageCode : '${l.languageCode}_${l.countryCode}';
  }

  String languageName(BuildContext context) {
    final tag = languageTag(context);
    return pack?.name ?? bundledLanguageNames[tag] ?? bundledLanguageNames[tag.split('_').first] ?? tag;
  }

  Future<void> saveSettings(AppSettings s) async {
    settings = s;
    await store.save(s);
    notifyListeners();
  }

  Future<void> setLocale(String? code, {LanguagePack? withPack}) async {
    pack = withPack;
    await saveSettings(settings.copyWith(localeCode: () => code));
  }

  /// Builds the configured provider, or null if its key or address is missing.
  /// [demoReply] is the localized canned answer of demo mode.
  Future<LlmProvider?> provider({required String demoReply}) async {
    final s = settings;
    if (!userServerAllowed(s)) return null;
    switch (s.provider) {
      case ProviderKind.demo:
        return DemoProvider(demoReply);
      case ProviderKind.anthropic:
        final key = await store.readSecret(Secret.anthropicKey);
        return key == null ? null : AnthropicProvider(apiKey: key, model: s.model, client: client);
      case ProviderKind.openai:
        final key = await store.readSecret(Secret.openaiKey);
        return key == null ? null : OpenAiProvider(apiKey: key, model: s.model, client: client);
      case ProviderKind.gemini:
        final key = await store.readSecret(Secret.geminiKey);
        return key == null ? null : GeminiProvider(apiKey: key, model: s.model, client: client);
      case ProviderKind.compatible:
        final key = await store.readSecret(Secret.compatibleKey) ?? '';
        return OpenAiProvider(apiKey: key, model: s.model, baseUrl: s.compatibleUrl, client: client);
      case ProviderKind.ollama:
        return OllamaProvider(baseUrl: s.ollamaUrl, model: s.model, client: client);
    }
  }

  String systemPrompt(BuildContext context) =>
      'You are Jarvinho, a concise voice assistant for software developers. '
      'Answer in ${languageName(context)}. Keep replies short and easy to listen to.';
}

/// Serves the bundled translations, or a downloaded pack for any other language.
class JarvinhoLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const JarvinhoLocalizationsDelegate(this.pack);
  final LanguagePack? pack;

  bool _isPack(Locale l) => pack != null && pack!.locale.split('_').first == l.languageCode;

  @override
  bool isSupported(Locale locale) => AppLocalizations.delegate.isSupported(locale) || _isPack(locale);

  @override
  Future<AppLocalizations> load(Locale locale) {
    if (_isPack(locale) && !AppLocalizations.delegate.isSupported(locale)) {
      return Future.value(PackLocalizations(pack!));
    }
    return AppLocalizations.delegate.load(locale);
  }

  @override
  bool shouldReload(JarvinhoLocalizationsDelegate old) => old.pack != pack;
}
