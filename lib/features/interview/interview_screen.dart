import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';

import '../../app_controller.dart';
import '../../core/llm/llm_provider.dart';
import '../../l10n/app_localizations.dart';
import 'interview_engine.dart';

enum _Phase { setup, active, summary }

/// Technical interview practice: pick a topic and a level, the AI asks one
/// question at a time (aloud when voice is on), the answer is typed or
/// dictated, and the AI corrects and scores it before the next question.
class InterviewScreen extends StatefulWidget {
  const InterviewScreen({super.key, required this.app});
  final AppController app;

  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> {
  final _customTopic = TextEditingController();
  final _answer = TextEditingController();
  final _scroll = ScrollController();
  _Phase _phase = _Phase.setup;
  int _topicIndex = 0;
  InterviewLevel _level = InterviewLevel.beginner;
  InterviewEngine? _engine;
  String? _summary;
  String? _error;
  bool _busy = false;
  bool _listening = false;
  bool _speak = true;

  @override
  void dispose() {
    _customTopic.dispose();
    _answer.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<String> _topics(AppLocalizations t) => [
    t.interviewTopicFlutter,
    t.interviewTopicAlgorithms,
    t.interviewTopicDatabases,
    t.interviewTopicSystemDesign,
    t.interviewTopicWeb,
    t.interviewTopicMobile,
  ];

  String _levelLabel(AppLocalizations t, InterviewLevel level) =>
      switch (level) {
        InterviewLevel.beginner => t.interviewLevelBeginner,
        InterviewLevel.intermediate => t.interviewLevelIntermediate,
        InterviewLevel.advanced => t.interviewLevelAdvanced,
      };

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _say(String text) {
    if (!_speak || text.isEmpty) return;
    final app = widget.app;
    unawaited(
      app.voice.speak(
        text,
        app.languageTag(context),
        rate: app.settings.speechSpeed.rate,
      ),
    );
  }

  /// Runs one step of the practice, showing provider errors in place so the
  /// same button can simply be tapped again.
  Future<void> _run(Future<void> Function() step) async {
    if (_busy) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } on LlmException catch (e) {
      if (mounted) setState(() => _error = t.errorMessage(e.message));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    _scrollToBottom();
  }

  Future<void> _start() async {
    final t = AppLocalizations.of(context);
    final app = widget.app;
    final custom = _customTopic.text.trim();
    final topic = custom.isEmpty ? _topics(t)[_topicIndex] : custom;
    final languageName = app.languageName(context);
    await _run(() async {
      final provider = await app.provider(demoReply: t.demoReply);
      if (provider == null) {
        if (mounted) setState(() => _error = t.noProviderConfigured);
        return;
      }
      final engine = InterviewEngine(
        provider: provider,
        topic: topic,
        level: _level,
        languageName: languageName,
      );
      final question = await engine.start();
      if (!mounted) return;
      setState(() {
        _engine = engine;
        _summary = null;
        _phase = _Phase.active;
      });
      _say(question);
    });
  }

  Future<void> _submitAnswer() async {
    final text = _answer.text.trim();
    final engine = _engine;
    if (text.isEmpty || engine == null) return;
    await _run(() async {
      final turn = await engine.answer(text);
      if (!mounted) return;
      setState(_answer.clear);
      _say(turn.feedback ?? '');
    });
  }

  Future<void> _nextQuestion() async {
    final engine = _engine;
    if (engine == null) return;
    await _run(() async {
      final question = await engine.nextQuestion();
      if (mounted) setState(() {});
      _say(question);
    });
  }

  Future<void> _end() async {
    final engine = _engine;
    if (engine == null) return;
    await _run(() async {
      final summary = await engine.summary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _phase = _Phase.summary;
      });
      _say(summary);
    });
  }

  void _newPractice() {
    setState(() {
      _engine = null;
      _summary = null;
      _error = null;
      _phase = _Phase.setup;
    });
  }

  /// Dictation fills the answer field for review; it never sends by itself,
  /// so a misheard word can be fixed before the answer is scored.
  Future<void> _toggleMic() async {
    final app = widget.app;
    if (_listening) {
      await app.voice.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await app.voice.listen(app.languageTag(context), (text, done) {
      if (!mounted) return;
      setState(() {
        _answer.text = text;
        if (done) _listening = false;
      });
    });
    if (!mounted) return;
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(t.voiceUnavailable)));
    } else {
      setState(() => _listening = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.navInterview),
        actions: [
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
      body: switch (_phase) {
        _Phase.setup => _setup(t),
        _Phase.active => _active(t),
        _Phase.summary => _summaryView(t),
      },
    );
  }

  Widget _errorCard() {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: SelectableText(_error!),
    );
  }

  Widget _setup(AppLocalizations t) {
    final topics = _topics(t);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(t.interviewIntro, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: 24),
        Text(t.interviewTopic, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < topics.length; i++)
              ChoiceChip(
                label: Text(topics[i]),
                selected: _topicIndex == i && _customTopic.text.trim().isEmpty,
                onSelected: _busy
                    ? null
                    : (_) => setState(() {
                        _topicIndex = i;
                        _customTopic.clear();
                      }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _customTopic,
          decoration: InputDecoration(
            hintText: t.interviewTopicHint,
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _start(),
        ),
        const SizedBox(height: 24),
        Text(t.interviewLevel, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        SegmentedButton<InterviewLevel>(
          segments: [
            for (final level in InterviewLevel.values)
              ButtonSegment(value: level, label: Text(_levelLabel(t, level))),
          ],
          selected: {_level},
          onSelectionChanged: _busy
              ? null
              : (s) => setState(() => _level = s.first),
        ),
        if (_error != null) _errorCard(),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : _start,
          icon: const Icon(Icons.play_arrow),
          label: Text(_busy ? t.thinking : t.checkStart),
        ),
      ],
    );
  }

  Widget _card({
    required String title,
    required String text,
    Color? color,
    Widget? trailing,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(text),
        ],
      ),
    );
  }

  Widget _active(AppLocalizations t) {
    final engine = _engine!;
    final scheme = Theme.of(context).colorScheme;
    final awaiting =
        engine.turns.isNotEmpty && engine.turns.last.feedback == null;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.all(12),
            children: [
              for (var i = 0; i < engine.turns.length; i++) ...[
                _card(
                  title: t.interviewQuestion(i + 1),
                  text: engine.turns[i].question,
                ),
                if (engine.turns[i].answer != null)
                  _card(
                    title: t.interviewYourAnswer,
                    text: engine.turns[i].answer!,
                    color: scheme.primaryContainer,
                  ),
                if (engine.turns[i].feedback != null)
                  _card(
                    title: t.interviewFeedback,
                    text: engine.turns[i].feedback!,
                    trailing: engine.turns[i].score == null
                        ? null
                        : Chip(
                            label: Text(
                              t.interviewScore(engine.turns[i].score!),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                  ),
              ],
              if (_busy)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    t.thinking,
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                ),
              if (_error != null) _errorCard(),
            ],
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: awaiting
                ? Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: _listening ? t.stopListening : t.listen,
                        icon: Icon(_listening ? Icons.stop : Icons.mic),
                        onPressed: _busy ? null : _toggleMic,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _answer,
                          minLines: 1,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: t.interviewAnswerHint,
                            border: const OutlineInputBorder(),
                          ),
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _submitAnswer(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: t.interviewSubmitAnswer,
                        icon: const Icon(Icons.send),
                        onPressed: _busy || _answer.text.trim().isEmpty
                            ? null
                            : _submitAnswer,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _end,
                          icon: const Icon(Icons.flag_outlined),
                          label: Text(t.interviewEnd),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _nextQuestion,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text(t.interviewNextQuestion),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        // Ending early is possible while a question is still open.
        if (awaiting)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _busy ? null : _end,
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(t.interviewEnd),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _summaryView(AppLocalizations t) {
    final engine = _engine!;
    final average = engine.averageScore;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(title: t.interviewSummary, text: _summary ?? ''),
        const SizedBox(height: 12),
        Text(t.interviewAnsweredCount(engine.answeredCount)),
        if (average != null) ...[
          const SizedBox(height: 4),
          Text(t.interviewAverageScore(average.toStringAsFixed(1))),
        ],
        if (_error != null) _errorCard(),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _busy ? null : _newPractice,
          icon: const Icon(Icons.refresh),
          label: Text(t.interviewNewPractice),
        ),
      ],
    );
  }
}
