import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import 'core/l10n/language_pack.dart';
import 'core/l10n/pack_localizations.dart';
import 'core/llm/anthropic_provider.dart';
import 'core/llm/deepseek_provider.dart';
import 'core/llm/demo_provider.dart';
import 'core/llm/gemini_provider.dart';
import 'core/llm/llm_provider.dart';
import 'core/llm/ollama_provider.dart';
import 'core/llm/openai_provider.dart';
import 'core/net/host_allowlist.dart';
import 'core/storage/chat_history_store.dart';
import 'core/storage/settings_store.dart';
import 'core/voice/voice_service.dart';
import 'core/security/idempotency.dart';
import 'core/security/permission_audit.dart';
import 'features/mcp/mcp_client.dart';
import 'features/mcp/mcp_store.dart';
import 'features/mcp/tool_loop.dart';
import 'features/prompts/prompt_library.dart';
import 'features/tasks/task_recovery.dart';
import 'features/update/update_check.dart';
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

/// One AI the user has set up, ready to ask: its kind, the model it will
/// use and the provider itself.
typedef ConfiguredProvider = ({ProviderKind kind, String model, LlmProvider provider});

/// App-wide state: settings, the active language pack and services.
class AppController extends ChangeNotifier {
  AppController(this.store, {http.Client? inner})
    : settings = store.load(),
      history = ChatHistoryStore(store.prefs),
      prompts = PromptLibraryStore(store.prefs),
      mcp = McpStore(store.prefs),
      idempotency = IdempotencyRegistry(store.prefs),
      permissionAudit = PermissionAuditRegistry(store.prefs),
      checkpoints = TaskCheckpointStore(store.prefs) {
    // User-typed hosts allowed: the current provider's server, and
    // MCP servers with at least one tool enabled. A saved-but-disabled
    // MCP server (no enabled tools) is NOT allowlisted: disabling a
    // server must actually cut its network reach, not just hide its
    // tools from the model.
    client = AllowlistClient(
        () => [
              ?settings.userServerUrl,
              for (final s in mcp.servers())
                if (s.enabledTools.isNotEmpty) s.url,
            ],
        () => settings.allowLanHttp, inner);
    packs = LanguagePackService(store.prefs, client: client);
  }

  final SettingsStore store;

  /// The saved conversation, reloaded by the chat screen on start.
  final ChatHistoryStore history;
  final PromptLibraryStore prompts;
  final McpStore mcp;

  /// Replay protection (#8), permission audit/revocation (#10) and task
  /// recovery checkpoints (#17), all local-only.
  final IdempotencyRegistry idempotency;
  final PermissionAuditRegistry permissionAudit;
  final TaskCheckpointStore checkpoints;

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
  Future<LlmProvider?> provider({required String demoReply}) async =>
      (await _configured(settings.provider, demoReply: demoReply))?.provider;

  /// Every AI the user has set up, for asking them all the same question.
  /// The hosted AIs count when their key is saved; demo, a compatible
  /// server and Ollama count only when chosen, because only then is the
  /// address (or the stand-in answer) known to be the user's own, and the
  /// built-in example address must never be contacted on its own. A chosen
  /// AI keeps the model picked in Settings; the others use their default,
  /// since Settings holds one model name, for the chosen AI.
  Future<List<ConfiguredProvider>> configuredProviders({required String demoReply}) async {
    final configured = <ConfiguredProvider>[];
    for (final kind in ProviderKind.values) {
      final entry = await _configured(kind, demoReply: demoReply);
      if (entry != null) configured.add(entry);
    }
    return configured;
  }

  Future<ConfiguredProvider?> _configured(ProviderKind kind, {required String demoReply}) async {
    final s = settings;
    final chosen = kind == s.provider;
    if (!chosen &&
        (kind == ProviderKind.demo || kind == ProviderKind.compatible || kind == ProviderKind.ollama)) {
      return null;
    }
    // A user-typed address is checked only for the AI that uses it, so one
    // bad address cannot keep the other AIs from answering.
    if ((kind == ProviderKind.compatible || kind == ProviderKind.ollama) && !userServerAllowed(s)) {
      return null;
    }
    final model = chosen && s.model.trim().isNotEmpty ? s.model.trim() : AppSettings.defaultModelFor(kind);
    switch (kind) {
      case ProviderKind.demo:
        return (kind: kind, model: model, provider: DemoProvider(demoReply));
      case ProviderKind.deepseek:
        final key = await store.readSecret(Secret.deepseekKey);
        if (key == null || key.isEmpty) return null;
        return (kind: kind, model: model, provider: DeepSeekProvider(apiKey: key, model: model, client: client));
      case ProviderKind.anthropic:
        final key = await store.readSecret(Secret.anthropicKey);
        if (key == null || key.isEmpty) return null;
        return (kind: kind, model: model, provider: AnthropicProvider(apiKey: key, model: model, client: client));
      case ProviderKind.openai:
        final key = await store.readSecret(Secret.openaiKey);
        if (key == null || key.isEmpty) return null;
        return (kind: kind, model: model, provider: OpenAiProvider(apiKey: key, model: model, client: client));
      case ProviderKind.gemini:
        final key = await store.readSecret(Secret.geminiKey);
        if (key == null || key.isEmpty) return null;
        return (kind: kind, model: model, provider: GeminiProvider(apiKey: key, model: model, client: client));
      case ProviderKind.compatible:
        final key = await store.readSecret(Secret.compatibleKey) ?? '';
        return (
          kind: kind,
          model: model,
          provider: OpenAiProvider(apiKey: key, model: model, baseUrl: s.compatibleUrl, client: client),
        );
      case ProviderKind.ollama:
        return (kind: kind, model: model, provider: OllamaProvider(baseUrl: s.ollamaUrl, model: model, client: client));
    }
  }

  /// The configured AIs by kind name, for the robot team, which routes
  /// between providers by name. The hosted AIs with a saved key are the
  /// team; a chosen demo, compatible server or Ollama only stands in when
  /// no hosted AI is set up, so the canned demo answer never plans or
  /// verifies a task a real AI could do.
  Future<Map<String, LlmProvider>> providersByKind({required String demoReply}) async {
    final configured = await configuredProviders(demoReply: demoReply);
    final hosted = [
      for (final c in configured)
        if (c.kind == ProviderKind.deepseek ||
            c.kind == ProviderKind.anthropic ||
            c.kind == ProviderKind.openai ||
            c.kind == ProviderKind.gemini)
          c,
    ];
    final team = hosted.isNotEmpty ? hosted : configured;
    return {for (final c in team) c.kind.name: c.provider};
  }

  /// Tools the model may call: only tools the user enabled per server,
  /// tokens from secure storage, requests through the allowlist client.
  Future<List<ToolBinding>> toolBindings() async {
    final bindings = <ToolBinding>[];
    for (final server in mcp.servers()) {
      if (server.enabledTools.isEmpty) continue;
      final token = await mcp.tokenFor(server.id);
      final mcpClient = McpClient(server.url, token: token, client: client,
          allowLanHttp: settings.allowLanHttp);
      for (final tool in server.tools) {
        bindings.add(ToolBinding(server: server, tool: tool,
            call: (args) => mcpClient.callTool(tool.name, args)));
      }
    }
    return bindings;
  }

  /// Update check (Settings): latest release via the scoped update
  /// client — github.com is deliberately not on the shared
  /// allowlist, so only the pinned repo/tag/asset paths are
  /// reachable, and only from here.
  Future<ReleaseInfo?> checkLatestRelease() =>
      fetchLatestRelease(updateClient());

  /// Download + SHA-256-verify the newer release APK. Returns null
  /// when already current; throws [UpdateVerificationException]
  /// when a newer release cannot be verified. Bytes are verified
  /// and reported, never installed by the app (see update_check.dart
  /// provenance note).
  Future<VerifiedUpdate?> downloadVerifiedUpdate() =>
      fetchVerifiedUpdate(updateClient(), currentVersion: jarvinhoVersion);

  String systemPrompt(BuildContext context) =>
      'You are Jarvinho, a concise voice assistant for software developers. '
      'Answer in ${languageName(context)}. Keep replies short and easy to listen to.'
      '${switch (settings.personality) {
        Personality.sarcastic => ' Personality: sarcastic, natural, everyday speech like a witty friend; '
            'understand sarcasm and jokes, joke back lightly, mild swearing is fine especially if the user swears, '
            'never abusive toward the user, always actually helpful.',
        Personality.funny => ' Personality: funny and warm, everyday speech, jokes welcome, always helpful.',
        Personality.normal => '',
      }}'
      '${settings.beginnerMode ? ' The user is a beginner: use everyday words, '
          'explain any technical term the first time you use it, and end with '
          'one clear next step.' : ''}';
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
