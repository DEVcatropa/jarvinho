import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/llm/llm_provider.dart';
import '../../core/storage/settings_store.dart';
import '../../l10n/app_localizations.dart';
import '../guide/guide_screen.dart';
import '../update/update_check.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.app});
  final AppController app;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late ProviderKind _provider = widget.app.settings.provider;
  late bool _allowLanHttp = widget.app.settings.allowLanHttp;
  late SpeechSpeed _speechSpeed = widget.app.settings.speechSpeed;
  late final _model = TextEditingController(text: widget.app.settings.model);
  late final _ollama = TextEditingController(text: widget.app.settings.ollamaUrl);
  late final _compatible = TextEditingController(text: widget.app.settings.compatibleUrl);
  late final _repos = TextEditingController(text: widget.app.settings.repos.join(', '));
  final _apiKey = TextEditingController();
  final _ghToken = TextEditingController();
  String? _error;
  bool _testing = false;
  bool _checkingUpdate = false;
  String? _updateStatus;

  @override
  void initState() {
    super.initState();
    _loadSecrets();
  }

  Future<void> _loadSecrets() async {
    _ghToken.text = await widget.app.store.readSecret(Secret.githubToken) ?? '';
    await _loadKey();
  }

  Secret? get _keySecret => switch (_provider) {
    ProviderKind.deepseek => Secret.deepseekKey,
    ProviderKind.anthropic => Secret.anthropicKey,
    ProviderKind.openai => Secret.openaiKey,
    ProviderKind.gemini => Secret.geminiKey,
    ProviderKind.compatible => Secret.compatibleKey,
    ProviderKind.demo || ProviderKind.ollama => null,
  };

  bool get _usesServerUrl => _provider == ProviderKind.ollama || _provider == ProviderKind.compatible;

  Future<void> _loadKey() async {
    final s = _keySecret;
    _apiKey.text = s == null ? '' : await widget.app.store.readSecret(s) ?? '';
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in [_model, _ollama, _compatible, _repos, _apiKey, _ghToken]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Validates and saves. Returns false when something is invalid.
  Future<bool> _save({bool quiet = false}) async {
    final t = AppLocalizations.of(context);
    final repos = _repos.text.split(',').map((r) => r.trim()).where((r) => r.isNotEmpty).toList();
    final bad = repos.where((r) => !repoPattern.hasMatch(r));
    final app = widget.app;
    final next = app.settings.copyWith(
      provider: _provider,
      model: _model.text.trim().isEmpty ? AppSettings.defaultModelFor(_provider) : _model.text.trim(),
      ollamaUrl: _ollama.text.trim(),
      compatibleUrl: _compatible.text.trim(),
      allowLanHttp: _allowLanHttp,
      speechSpeed: _speechSpeed,
      repos: repos,
    );
    final error = bad.isNotEmpty
        ? t.invalidRepo(bad.first)
        : !userServerAllowed(next)
        ? t.invalidUrl
        : null;
    setState(() => _error = error);
    if (error != null) return false;
    final key = _keySecret;
    if (key != null) await app.store.writeSecret(key, _apiKey.text.trim());
    await app.store.writeSecret(Secret.githubToken, _ghToken.text.trim());
    await app.saveSettings(next);
    if (!quiet && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.settingsSaved)));
    }
    return true;
  }

  Future<void> _testConnection() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    if (!await _save(quiet: true)) return;
    setState(() => _testing = true);
    String result;
    try {
      final provider = await widget.app.provider(demoReply: t.connectionOk);
      if (provider == null) {
        result = t.noProviderConfigured;
      } else {
        await provider.complete([const ChatMessage('user', 'Reply with the single word OK.')]);
        result = t.connectionOk;
      }
    } on LlmException catch (e) {
      result = t.errorMessage(e.message);
    }
    if (!mounted) return;
    setState(() => _testing = false);
    messenger.showSnackBar(SnackBar(content: Text(result)));
  }


  /// Check for a newer release, then — only after the user confirms
  /// in a dialog that states the provenance limits — download and
  /// SHA-256-verify it. The app never installs: verified bytes are
  /// reported with their hash and installation stays manual.
  Future<void> _checkUpdate() async {
    final pt = Localizations.localeOf(context).languageCode == 'pt';
    setState(() { _checkingUpdate = true; _updateStatus = null; });
    try {
      final release = await widget.app.checkLatestRelease();
      if (!mounted) return;
      if (release == null) {
        setState(() => _updateStatus = pt
            ? 'Não foi possível ler a release mais recente; nada foi baixado.'
            : 'Could not read the latest release; nothing was downloaded.');
        return;
      }
      if (compareVersions(release.tag, jarvinhoVersion) <= 0) {
        setState(() => _updateStatus = pt
            ? 'Você já está na versão mais recente ($jarvinhoVersion).'
            : 'You are on the latest version ($jarvinhoVersion).');
        return;
      }
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(pt ? 'Atualização ${release.tag}' : 'Update ${release.tag}'),
          content: Text(pt
              ? 'Baixar o APK de $updateRepo e verificar o SHA-256 publicado '
                  'na mesma release? Isso prova que o download não foi '
                  'adulterado no caminho, não que a release é genuína. '
                  'O app não instala nada: a instalação continua manual.'
              : 'Download the APK from $updateRepo and verify the SHA-256 '
                  'published in the same release? That proves the download '
                  'was not tampered with in transit, not that the release '
                  'itself is genuine. The app installs nothing: '
                  'installation stays manual.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(AppLocalizations.of(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(pt ? 'Baixar e verificar' : 'Download and verify'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final update = await widget.app.downloadVerifiedUpdate();
      if (!mounted) return;
      setState(() => _updateStatus = update == null
          ? (pt ? 'Nenhuma versão mais nova.' : 'No newer version.')
          : (pt
              ? 'Verificado: ${update.assetName} (${update.tag})\n'
                  'SHA-256 ${update.sha256}\n'
                  'Instale manualmente a partir da release no GitHub; '
                  'o Android recusa APK com chave de assinatura diferente.'
              : 'Verified: ${update.assetName} (${update.tag})\n'
                  'SHA-256 ${update.sha256}\n'
                  'Install manually from the GitHub release; Android '
                  'refuses an APK signed with a different key.'));
    } on UpdateVerificationException catch (e) {
      if (mounted) {
        setState(() => _updateStatus = pt
            ? 'Atualização recusada: ${e.reason}. Nada foi instalado.'
            : 'Update refused: ${e.reason}. Nothing was installed.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _updateStatus = pt
            ? 'Falha ao verificar atualização; nada foi instalado.'
            : 'Update check failed; nothing was installed.');
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  Future<void> _pickPackLanguage() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final bundled = bundledLanguageNames.keys.map((k) => k.split('_').first).toSet();
    final options = kMaterialSupportedLanguages.difference(bundled).toList()..sort();
    final code = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(t.langPackPrompt),
        children: [
          SizedBox(
            width: 300,
            height: 400,
            child: ListView(
              children: [
                for (final o in options) ListTile(title: Text(o), onTap: () => Navigator.pop(context, o)),
              ],
            ),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        ],
      ),
    );
    if (code == null) return;
    messenger.showSnackBar(SnackBar(content: Text(t.langPackDownloading)));
    try {
      final pack = await widget.app.packs.download(code);
      await widget.app.setLocale(code, withPack: pack);
      messenger.showSnackBar(SnackBar(content: Text(t.langPackInstalled(pack.name))));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t.langPackFailed(code))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final app = widget.app;
    final current = app.settings.localeCode;
    final languages = {
      null: t.settingsLanguageSystem,
      ...bundledLanguageNames,
      if (app.pack != null) app.pack!.locale: app.pack!.name,
    };
    final models = AppSettings.modelsFor(_provider);
    return Scaffold(
      appBar: AppBar(title: Text(t.navSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<ProviderKind>(
            initialValue: _provider,
            isExpanded: true,
            decoration: InputDecoration(labelText: t.settingsProvider),
            items: [
              DropdownMenuItem(value: ProviderKind.demo, child: Text(t.providerDemo)),
              const DropdownMenuItem(value: ProviderKind.deepseek, child: Text('DeepSeek')),
              const DropdownMenuItem(value: ProviderKind.anthropic, child: Text('Anthropic (Claude)')),
              const DropdownMenuItem(value: ProviderKind.openai, child: Text('OpenAI')),
              const DropdownMenuItem(value: ProviderKind.gemini, child: Text('Google Gemini')),
              DropdownMenuItem(value: ProviderKind.compatible, child: Text(t.providerCompatible)),
              const DropdownMenuItem(value: ProviderKind.ollama, child: Text('Ollama')),
            ],
            onChanged: (p) {
              if (p == null) return;
              setState(() {
                _provider = p;
                _model.text = AppSettings.defaultModelFor(p);
              });
              _loadKey();
            },
          ),
          if (_provider != ProviderKind.demo) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              decoration: InputDecoration(
                labelText: t.settingsModel,
                suffixIcon: models.isEmpty
                    ? null
                    : PopupMenuButton<String>(
                        icon: const Icon(Icons.arrow_drop_down),
                        onSelected: (m) => setState(() => _model.text = m),
                        itemBuilder: (_) => [for (final m in models) PopupMenuItem(value: m, child: Text(m))],
                      ),
              ),
            ),
          ],
          if (_provider == ProviderKind.compatible) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _compatible,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: t.settingsBaseUrl, hintText: t.settingsBaseUrlHint),
            ),
          ],
          if (_provider == ProviderKind.ollama) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _ollama,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: t.settingsOllamaUrl, hintText: t.settingsOllamaUrlHint),
            ),
          ],
          if (_keySecret != null) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _apiKey,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: t.settingsApiKey, helperText: t.settingsApiKeyHint),
            ),
          ],
          if (_usesServerUrl)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _allowLanHttp,
              title: Text(t.settingsAllowLanHttp),
              subtitle: Text(t.settingsAllowLanHttpHint),
              onChanged: (v) => setState(() => _allowLanHttp = v),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: _testing
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.network_check),
            label: Text(t.settingsTestConnection),
            onPressed: _testing ? null : _testConnection,
          ),
          const Divider(height: 32),
          TextField(
            controller: _ghToken,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(labelText: t.settingsGithubToken, helperText: t.settingsApiKeyHint),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _repos,
            decoration: InputDecoration(labelText: t.settingsRepos, hintText: t.settingsReposHint),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: Text(t.settingsSave)),
          const Divider(height: 32),
          DropdownButtonFormField<String?>(
            initialValue: languages.containsKey(current) ? current : null,
            decoration: InputDecoration(labelText: t.settingsLanguage),
            items: [for (final e in languages.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (code) => app.setLocale(code, withPack: code == app.pack?.locale ? app.pack : null),
          ),
          const SizedBox(height: 16),
          Text(t.settingsSpeechSpeed, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final (speed, label) in [
                (SpeechSpeed.slow, t.speechSpeedSlow),
                (SpeechSpeed.normal, t.speechSpeedNormal),
                (SpeechSpeed.fast, t.speechSpeedFast),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _speechSpeed == speed,
                  onSelected: (_) {
                    setState(() => _speechSpeed = speed);
                    // Save right away, like the language picker, so the choice
                    // survives leaving Settings without tapping Save.
                    widget.app.saveSettings(widget.app.settings.copyWith(speechSpeed: speed));
                  },
                ),
            ],
          ),
          const Divider(height: 32),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: app.settings.beginnerMode,
            title: Text(t.settingsBeginnerMode),
            subtitle: Text(t.settingsBeginnerModeHint),
            onChanged: (v) =>
                widget.app.saveSettings(widget.app.settings.copyWith(beginnerMode: v)),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.menu_book_outlined),
            label: Text(t.guideTitle),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => GuideScreen(app: widget.app)),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.download),
            label: Text(t.settingsMoreLanguages),
            onPressed: _pickPackLanguage,
          ),
          const Divider(height: 32),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.system_update_outlined),
            title: Text(
              Localizations.localeOf(context).languageCode == 'pt'
                  ? 'Atualizações'
                  : 'Updates',
            ),
            subtitle: Text(
              Localizations.localeOf(context).languageCode == 'pt'
                  ? 'Versão instalada $jarvinhoVersion. A verificação baixa '
                      'só de $updateRepo e confere o SHA-256 da release.'
                  : 'Installed version $jarvinhoVersion. Checks download '
                      'only from $updateRepo and verify the release SHA-256.',
            ),
          ),
          OutlinedButton.icon(
            icon: _checkingUpdate
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.update),
            label: Text(
              Localizations.localeOf(context).languageCode == 'pt'
                  ? 'Verificar atualização'
                  : 'Check for updates',
            ),
            onPressed: _checkingUpdate ? null : _checkUpdate,
          ),
          if (_updateStatus != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: SelectableText(_updateStatus!),
            ),
        ],
      ),
    );
  }
}
