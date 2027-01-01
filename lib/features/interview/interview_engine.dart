import '../../core/llm/llm_provider.dart';

/// How hard the interview questions should be.
enum InterviewLevel { beginner, intermediate, advanced }

/// One question, the answer given to it and the correction of that answer.
/// [answer] and [feedback] stay null until each step has happened.
class InterviewTurn {
  InterviewTurn(this.question);

  final String question;
  String? answer;
  String? feedback;

  /// 0 to 10, when the correction carried one.
  int? score;
}

/// Runs one practice interview through the configured [LlmProvider]:
/// it asks a question, corrects and scores the answer, asks the next
/// question, and summarizes at the end. It holds no UI state, so the
/// screen only renders [turns] and forwards taps.
class InterviewEngine {
  InterviewEngine({
    required this.provider,
    required this.topic,
    required this.level,
    required this.languageName,
  });

  final LlmProvider provider;
  final String topic;
  final InterviewLevel level;

  /// Language the interviewer speaks, as a name the model understands.
  final String languageName;

  final turns = <InterviewTurn>[];
  final _history = <ChatMessage>[];

  String get _system =>
      'You are a friendly technical interviewer. The topic is "$topic" and the '
      'level is ${level.name}. Speak in $languageName. Ask one question at a '
      'time and wait for the answer. Keep each question short and clear, easy '
      'to listen to, and do not reveal the expected answer in the question. '
      'Vary the questions: concepts, practical examples and trade-offs.';

  /// Turns that got an answer and a correction.
  int get answeredCount => turns.where((t) => t.feedback != null).length;

  /// Mean of the scores given so far, or null when none was scored.
  double? get averageScore {
    final scores = [for (final t in turns) ?t.score];
    if (scores.isEmpty) return null;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  bool get _awaitingAnswer => turns.isNotEmpty && turns.last.feedback == null;

  /// Asks the first question and returns it.
  Future<String> start() async {
    if (turns.isNotEmpty) throw StateError('Interview already started');
    return _ask(
      'Ask the first interview question now. Reply with the question only.',
    );
  }

  /// Corrects and scores [text] as the answer to the current question.
  /// On failure the turn is left unanswered, so the answer can be resent.
  Future<InterviewTurn> answer(String text) async {
    if (!_awaitingAnswer) {
      throw StateError('No question is waiting for an answer');
    }
    final turn = turns.last;
    final prompt = ChatMessage(
      'user',
      'My answer: $text\n\n'
          'Correct my answer: say what was right, what was wrong or missing, and '
          'give the ideal answer in a few short sentences. End your reply with a '
          'final line in exactly this format: SCORE: n/10, where n is a whole '
          'number from 0 to 10 for my answer.',
    );
    final reply = await provider.complete([
      ..._history,
      prompt,
    ], system: _system);
    final (feedback, score) = parseScore(reply);
    _history
      ..add(prompt)
      ..add(ChatMessage('assistant', reply));
    turn
      ..answer = text
      ..feedback = feedback
      ..score = score;
    return turn;
  }

  /// Asks the next question, after the current one was corrected.
  Future<String> nextQuestion() async {
    if (turns.isEmpty || _awaitingAnswer) {
      throw StateError('Answer the current question first');
    }
    return _ask(
      'Ask the next interview question now, on a different point of the topic '
      'than the previous questions. Reply with the question only.',
    );
  }

  /// Ends the practice with strengths, points to improve and what to study next.
  Future<String> summary() async {
    final scores = [
      for (final t in turns)
        if (t.score != null) t.score,
    ].join(', ');
    final prompt = ChatMessage(
      'user',
      'End the interview now. ${scores.isEmpty ? '' : 'My scores were: $scores. '}'
          'Summarize how I did: my strengths, the points I should improve, and '
          'what to study next. Keep it short and encouraging.',
    );
    final reply = await provider.complete([
      ..._history,
      prompt,
    ], system: _system);
    _history
      ..add(prompt)
      ..add(ChatMessage('assistant', reply));
    return reply.trim();
  }

  Future<String> _ask(String instruction) async {
    final prompt = ChatMessage('user', instruction);
    final reply = (await provider.complete([
      ..._history,
      prompt,
    ], system: _system)).trim();
    _history
      ..add(prompt)
      ..add(ChatMessage('assistant', reply));
    turns.add(InterviewTurn(reply));
    return reply;
  }
}

/// Splits a correction into its text and its trailing `SCORE: n/10` line.
/// The score is clamped to 0..10 and is null when the reply carries none.
(String, int?) parseScore(String reply) {
  final matches = RegExp(
    r'SCORE:\s*(\d{1,2})\s*/\s*10',
    caseSensitive: false,
  ).allMatches(reply);
  if (matches.isEmpty) return (reply.trim(), null);
  final match = matches.last;
  final score = int.parse(match.group(1)!).clamp(0, 10);
  final feedback =
      (reply.substring(0, match.start) + reply.substring(match.end)).trim();
  return (feedback, score);
}
