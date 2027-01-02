import 'dart:async' show unawaited;
import 'dart:convert' show base64Encode;

import 'package:image_picker/image_picker.dart';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/brand/jarvinho_wordmark.dart';
import '../../core/knowledge/knowledge_base.dart';
import '../../core/llm/llm_provider.dart';
import '../../core/security/site_check.dart';
import '../../core/voice/voice_commands.dart';
import '../../l10n/app_localizations.dart';
import 'explain_error.dart';
import 'plain_code.dart';
import '../guide/guide_screen.dart';
import '../compare/compare_screen.dart';
import '../prompts/prompt_library_screen.dart';
import '../mcp/tool_loop.dart';
import '../memory/conversation_context.dart';
import '../memory/memory_store.dart';
import '../orchestrator/orchestrator_screen.dart';
import '../setup/provider_setup_screen.dart';
import '../mcp/mcp_screen.dart';
import 'security_check_sheet.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.app, this.onOpenTab, this.onOpenMenu});
  final AppController app;

  /// Switches the home tab (0 chat, 1 interview, 2 GitHub, 3 lab,
  /// 4 settings)
  /// for voice
  /// commands like "abre as configurações". Null in tests that show the
  /// chat alone; navigation commands then do nothing.
  final void Function(int tab)? onOpenTab;
  final void Function()? onOpenMenu;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = <ChatMessage>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _busy = false;
  bool _listening = false;
  bool _speak = true;
  int _copyRequest = 0;
  Future<void> _pendingSave = Future.value();

  @override
  void initState() {
    super.initState();
    _messages.addAll(widget.app.history.load());
    if (_messages.isNotEmpty) _scrollToBottom();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Saves the conversation on this device, so it is back on next start.
  void _persist() {
    _pendingSave = widget.app.history.save(List.of(_messages));
    unawaited(_pendingSave);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _clearHistory() async {
    final t = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.clearHistory),
        content: Text(t.clearHistoryConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(t.clearHistory)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(_messages.clear);
    await _pendingSave; // a save still in flight must not undo the clear
    await widget.app.history.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(t.historyCleared), duration: const Duration(seconds: 2)));
  }

  Future<void> _openPrompts() async {
    final text = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => PromptLibraryScreen(app: widget.app)),
    );
    if (text == null || !mounted) return;
    setState(() => _input.text = text);
  }

  Future<void> _scanCode() async {
    final t = AppLocalizations.of(context);
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 85);
    if (photo == null || !mounted) return;
    final bytes = await photo.readAsBytes();
    final ask = widget.app.settings.beginnerMode ? t.plainCameraCodeAsk : t.cameraCodeAsk;
    setState(() { _messages.add(ChatMessage('user', ask, imageBase64: base64Encode(bytes))); _busy = true; });
    _persist(); _scrollToBottom();
    await _complete(ask);
  }

  Future<void> _securityCheck() async {
    final request = await showModalBottomSheet<SecurityCheckRequest>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const SecurityCheckSheet(),
    );
    if (request == null || !mounted) return;
    final t = AppLocalizations.of(context);
    final host = request.host;
    _input.text = host == null ? t.checkDeviceAsk(request.target) : t.checkSiteAsk(host);
    await _send(site: host);
  }

  // Sends the pasted error wrapped in the explain-error prompt, through
  // the normal send flow: same provider, and spoken if voice is on.
  Future<void> _explainError() async {
    if (_busy) return;
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final t = AppLocalizations.of(context);
    _input.text = explainErrorPrompt(t.explainErrorAsk, text);
    await _send();
  }

  // Sends the pasted/dictated code wrapped in the plain-language
  // prompt, through the normal send flow: spoken if voice is on.
  Future<void> _explainCode() async {
    if (_busy) return;
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final t = AppLocalizations.of(context);
    _input.text = plainCodePrompt(t.plainCodeAsk, text);
    await _send();
  }

  Future<void> _send({String? site}) async {
    final text = _input.text.trim();
    if (text.isEmpty || _busy) return;
    final t = AppLocalizations.of(context);
    final app = widget.app;
    setState(() {
      _messages.add(ChatMessage('user', text));
      _input.clear();
      _busy = true;
    });
    _persist();
    _scrollToBottom();
    var found = ''; // shown even when the AI fails: it is the real result
    var facts = '';
    if (site != null) {
      try {
        final check = await checkSite(site, app.client);
        found = '${[t.checkResult(site, check.grade, check.passed, check.total), ...check.weakPoints.keys.map((w) => '• $w')].join('\n')}\n\n';
        facts = siteCheckPrompt(site, check);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _messages.add(ChatMessage('error', t.checkFailed));
        });
        _persist();
        _scrollToBottom();
        return;
      }
    }
    await _complete(text, found: found, facts: facts);
  }

  // Asks the provider for a reply to the last user message and appends it.
  // Callers set _busy and put that user message last in _messages first.
  Future<void> _complete(String text, {String found = '', String facts = ''}) async {
    final t = AppLocalizations.of(context);
    final app = widget.app;
    final system = app.systemPrompt(context);
    final lang = app.languageTag(context);
    String reply;
    var role = 'error';
    try {
      final provider = await app.provider(demoReply: t.demoReply);
      if (provider == null) {
        reply = t.noProviderConfigured;
      } else {
        // Long conversations (backlog #39): older messages are compacted
        // locally into a persisted summary pinning decisions/preferences,
        // the recent tail goes verbatim. The summary is provider-neutral,
        // so switching models preserves context; it also stops resending
        // (and paying for) the whole history on every message (#41).
        final history = _messages.where((m) => m.role != 'error').toList();
        final compacted = const ConversationCompactor().compact(
          history,
          previousSummary: app.history.loadSummary(),
        );
        if (compacted.compacted) {
          await app.history.saveSummary(compacted.summary);
          // Explicit preferences leaving the window become durable memory.
          final memory = MemoryStore(app.store.prefs);
          final known = memory.all().toSet();
          for (final fact in extractDurableFacts(
            compacted.summarized,
          )) {
            if (known.contains(fact)) continue;
            await memory.add(
              fact,
              category: MemoryCategory.preference,
              source: 'conversation-summary',
            );
          }
        }
        final sys = system + compacted.systemBlock +
            MemoryStore(app.store.prefs).contextFor(text) +
            await securityKnowledgeFor(text) + facts;
        final bindings = await app.toolBindings();
        reply = bindings.isEmpty
            ? await provider.complete(compacted.recent, system: sys)
            : (await ToolUseLoop(provider, bindings, permissionAudit: app.permissionAudit, idempotency: app.idempotency).run(compacted.recent, system: sys)).answer;
      }
      if (provider != null) {
        role = 'assistant';
        if (_speak) app.voice.speak(reply, lang, rate: app.settings.speechSpeed.rate);
      }
    } on LlmException catch (e) {
      reply = t.errorMessage(e.message);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      // Errors are shown but never sent back to the AI as if it said them.
      _messages.add(ChatMessage(role, '$found$reply'));
    });
    _persist();
    _scrollToBottom();
  }

  // Re-asks the last user question, replacing its answer in place. Only
  // offered on the newest assistant message, so no later history is lost.
  // A regenerated security-check answer loses the check facts prefix,
  // which is not stored with the message.
  Future<void> _regenerate() async {
    if (_busy || _messages.isEmpty || _messages.last.role != 'assistant') return;
    final question = _messages.lastWhere((m) => m.role == 'user', orElse: () => const ChatMessage('', ''));
    if (question.text.isEmpty) return;
    setState(() {
      _messages.removeLast();
      _busy = true;
    });
    await _complete(question.text);
  }

  /// Opens the comparison, starting from the typed text or the last
  /// question asked here. A picked answer joins this chat as a new turn,
  /// with its question when that is not already the last message.
  Future<void> _compare() async {
    if (_busy) return;
    final typed = _input.text.trim();
    final lastQuestion = _messages.lastWhere(
      (m) => m.role == 'user',
      orElse: () => const ChatMessage('', ''),
    );
    final picked = await Navigator.push<({String question, String answer})>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CompareScreen(app: widget.app, initialQuestion: typed.isNotEmpty ? typed : lastQuestion.text),
      ),
    );
    if (picked == null || !mounted) return;
    if (_input.text.trim() == picked.question) _input.clear();
    setState(() {
      if (_messages.isEmpty || _messages.last.role != 'user' || _messages.last.text != picked.question) {
        _messages.add(ChatMessage('user', picked.question));
      }
      _messages.add(ChatMessage('assistant', picked.answer));
    });
    _persist();
    _scrollToBottom();
    if (_speak) {
      widget.app.voice.speak(
        picked.answer,
        widget.app.languageTag(context),
        rate: widget.app.settings.speechSpeed.rate,
      );
    }
  }

  Future<void> _copyAnswer(String answer) async {
    final t = AppLocalizations.of(context);
    final request = ++_copyRequest;
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: answer));
      message = t.answerCopied;
    } on Exception {
      message = t.copyAnswerFailed;
    }
    if (!mounted || request != _copyRequest) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
  }

  Future<void> _toggleMic() async {
    final app = widget.app;
    if (_listening) {
      await app.voice.stopListening();
      setState(() => _listening = false);
      return;
    }
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await app.voice.listen(app.languageTag(context), (text, done) {
      if (!mounted) return;
      // A clear imperative command runs instead of being sent; anything
      // else is dictation and is inserted and sent exactly as before.
      final command = done ? parseVoiceCommand(text) : null;
      if (command != null) {
        setState(() {
          _input.clear();
          _listening = false;
        });
        _runVoiceCommand(command);
        return;
      }
      setState(() {
        _input.text = text;
        if (done) _listening = false;
      });
      if (done) _send();
    });
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(t.voiceUnavailable)));
    } else {
      setState(() => _listening = true);
    }
  }

  /// Runs a recognized voice command against the real feature: the
  /// error explainer, model comparison, the prompt library, the camera
  /// and the robot team included. See voice_commands.dart for the
  /// intent-to-feature mapping.
  void _runVoiceCommand(VoiceCommand command) {
    final t = AppLocalizations.of(context);
    void note(String message) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
    }

    switch (command.intent) {
      case VoiceIntent.openChat:
        widget.onOpenTab?.call(0);
      case VoiceIntent.openGithub:
        widget.onOpenTab?.call(2);
      case VoiceIntent.openSettings:
        widget.onOpenTab?.call(4);
      case VoiceIntent.summarizePullRequest:
        // The GitHub tab lists the open pull requests and can summarize
        // them; the spoken number is kept in the command for the PR
        // summarizer when it lands.
        widget.onOpenTab?.call(2);
        final number = command.pullRequestNumber;
        if (number != null) note(t.voiceCommandPullRequest(number));
      case VoiceIntent.checkBuilds:
        // The GitHub tab shows the latest build run of each repo.
        widget.onOpenTab?.call(2);
        note(t.voiceCommandBuilds);
      case VoiceIntent.clearHistory:
        if (!_busy) _clearHistory();
      case VoiceIntent.regenerate:
        if (!_busy && _messages.isNotEmpty && _messages.last.role == 'assistant') {
          _regenerate();
        } else {
          note(t.voiceCommandNothingToRegenerate);
        }
      case VoiceIntent.stopSpeaking:
        widget.app.voice.stopSpeaking();
      case VoiceIntent.explainError:
        _explainErrorByVoice(note);
      case VoiceIntent.compareModels:
        if (!_busy) _compare();
      case VoiceIntent.openPromptLibrary:
        if (!_busy) _openPrompts();
      case VoiceIntent.usePrompt:
        _usePromptByVoice(command.promptName ?? '', note);
      case VoiceIntent.openCamera:
        if (!_busy) _scanCode();
      case VoiceIntent.openOrchestrator:
        if (!_busy) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => OrchestratorScreen(app: widget.app)),
          );
        }
      case VoiceIntent.startInterview:
        widget.onOpenTab?.call(1);
      case VoiceIntent.openDefenseLab:
        widget.onOpenTab?.call(3);
      case VoiceIntent.openGuide:
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => GuideScreen(app: widget.app)),
        );
      case VoiceIntent.explainCode:
        _explainCodeByVoice(note);
      case VoiceIntent.openMenu:
        widget.onOpenMenu?.call();
      case VoiceIntent.openFirecrawl:
        Navigator.push(context, MaterialPageRoute(
            builder: (_) => McpScreen(app: widget.app, initialPreset: 'Firecrawl')));
      case VoiceIntent.setupAi:
        Navigator.push(context, MaterialPageRoute(builder: (_) => ProviderSetupScreen(app: widget.app)));
    }
  }

  /// "Explica esse erro": explains the error already in the input box,
  /// or the last message when that is the pasted error. With neither,
  /// asks the user to paste one first instead of sending nothing.
  void _explainErrorByVoice(void Function(String) note) {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (_input.text.trim().isEmpty) {
      final last = _messages.isEmpty ? null : _messages.last;
      if (last != null && looksLikeError(last.text)) {
        _input.text = last.text;
      } else {
        note(t.voiceCommandExplainErrorNeedText);
        return;
      }
    }
    _explainError();
  }

  /// "Explica esse código": explains the code in the input box, or
  /// the last message when that is the pasted/dictated code.
  void _explainCodeByVoice(void Function(String) note) {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    if (_input.text.trim().isEmpty) {
      final last = _messages.isEmpty ? null : _messages.last;
      if (last != null && looksLikeCode(last.text)) {
        _input.text = last.text;
      } else {
        note(t.voiceCommandExplainCodeNeedText);
        return;
      }
    }
    _explainCode();
  }

  /// "Usa o prompt revisão de código": loads the named prompt into the
  /// input box, ready to complete and send, exactly like tapping it in
  /// the library. An unknown name is reported, never guessed.
  void _usePromptByVoice(String spoken, void Function(String) note) {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    final pt = Localizations.localeOf(context).languageCode == 'pt';
    final prompt = widget.app.prompts.findByName(spoken, pt: pt);
    if (prompt == null) {
      note(t.voiceCommandPromptNotFound(spoken));
      return;
    }
    setState(() => _input.text = prompt.text);
    note(t.voiceCommandPromptLoaded(prompt.name));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const JarvinhoWordmark(height: 38),
        actions: [
          IconButton(
            tooltip: t.guideTitle,
            icon: const Icon(Icons.help_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => GuideScreen(app: widget.app)),
            ),
          ),
          IconButton(
            tooltip: t.compareModels,
            icon: const Icon(Icons.compare_arrows),
            onPressed: _busy ? null : _compare,
          ),
          IconButton(
            tooltip: t.clearHistory,
            icon: const Icon(Icons.delete_outline),
            onPressed: _busy || _messages.isEmpty ? null : _clearHistory,
          ),
          IconButton(
            tooltip: t.promptLibrary,
            icon: const Icon(Icons.library_books_outlined),
            onPressed: _busy ? null : _openPrompts,
          ),
          IconButton(
            tooltip: t.cameraCode,
            icon: const Icon(Icons.photo_camera_outlined),
            onPressed: _busy ? null : _scanCode,
          ),
          IconButton(
            tooltip: t.orchestrator,
            icon: const Icon(Icons.smart_toy_outlined),
            onPressed: _busy
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => OrchestratorScreen(app: widget.app)),
                  ),
          ),
          IconButton(
            tooltip: t.securityCheck,
            icon: const Icon(Icons.shield_outlined),
            onPressed: _busy ? null : _securityCheck,
          ),
          MergeSemantics(
            child: Semantics(
              label: t.speakReplies,
              toggled: _speak,
              child: IconButton(
                tooltip: t.speakReplies,
                isSelected: _speak,
                icon: const Icon(Icons.volume_off_outlined),
                selectedIcon: const Icon(Icons.volume_up),
                onPressed: () {
                  setState(() => _speak = !_speak);
                  if (!_speak) widget.app.voice.stopSpeaking();
                },
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t.chatEmpty,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock_outline, size: 16, color: scheme.primary),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  t.privacyTagline,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: scheme.primary),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          FilledButton.tonalIcon(
                            onPressed: _securityCheck,
                            icon: const Icon(Icons.shield_outlined),
                            label: Text(t.securityCheck),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length + (_busy ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i == _messages.length) {
                        return Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(t.thinking, style: const TextStyle(fontStyle: FontStyle.italic)),
                        );
                      }
                      final m = _messages[i];
                      final mine = m.role == 'user';
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          constraints: const BoxConstraints(maxWidth: 520),
                          decoration: BoxDecoration(
                            color: mine
                                ? scheme.primaryContainer
                                : m.role == 'error'
                                ? scheme.errorContainer
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(m.text),
                              if (m.role == 'assistant')
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: t.copyAnswer,
                                      icon: const Icon(Icons.copy_outlined, size: 18),
                                      onPressed: () => _copyAnswer(m.text),
                                    ),
                                    if (i == _messages.length - 1)
                                      IconButton(
                                        tooltip: t.regenerateAnswer,
                                        icon: const Icon(Icons.refresh, size: 18),
                                        onPressed: _busy ? null : _regenerate,
                                      ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Offered only when the input looks like a pasted error.
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _input,
                  builder: (context, value, _) {
                    if (_busy || !looksLikeError(value.text)) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
                      child: Row(
                        children: [
                          Expanded(child: Text(t.explainErrorDetected)),
                          FilledButton.tonalIcon(
                            onPressed: _explainError,
                            icon: const Icon(Icons.bug_report_outlined),
                            label: Text(t.explainError),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                // Beginner mode: offer a plain-words explanation when
                // the input looks like code (errors keep priority).
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _input,
                  builder: (context, value, _) {
                    if (_busy ||
                        !widget.app.settings.beginnerMode ||
                        looksLikeError(value.text) ||
                        !looksLikeCode(value.text)) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
                      child: Row(
                        children: [
                          Expanded(child: Text(t.plainCodeDetected)),
                          FilledButton.tonalIcon(
                            onPressed: _explainCode,
                            icon: const Icon(Icons.translate_outlined),
                            label: Text(t.plainCodeExplain),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: _listening ? t.stopListening : t.listen,
                        icon: Icon(_listening ? Icons.stop : Icons.mic),
                        onPressed: _toggleMic,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _input,
                          // Room for a pasted stack trace; Enter still sends.
                          minLines: 1,
                          maxLines: 5,
                          textInputAction: TextInputAction.send,
                          decoration: InputDecoration(hintText: t.chatHint, border: const OutlineInputBorder()),
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: t.send,
                        icon: const Icon(Icons.send),
                        onPressed: _busy ? null : _send,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
