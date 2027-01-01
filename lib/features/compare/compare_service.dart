import 'dart:async';

import '../../core/llm/llm_provider.dart';

/// One AI taking part in a comparison, with the name and model to show.
class CompareEntry {
  const CompareEntry({required this.name, required this.model, required this.provider});

  final String name;
  final String model;
  final LlmProvider provider;
}

/// What one AI said. Exactly one of [answer] and [error] is set; an empty
/// [error] means the failure has no message that is safe to show, so the
/// screen shows its own plain wording instead.
class CompareOutcome {
  const CompareOutcome(this.entry, {this.answer, this.error});

  final CompareEntry entry;
  final String? answer;
  final String? error;
}

/// Asks every entry the same [question] at the same time and yields each
/// outcome as it arrives, so a slow AI never holds back the others and a
/// failing one never breaks them. Only the question is sent, without the
/// chat history, so every AI starts from the same place.
///
/// Cancelling the subscription stops the outcomes, not the requests
/// themselves: [LlmProvider] has no way to call a request back.
Stream<CompareOutcome> compareAnswers(
  List<CompareEntry> entries,
  String question, {
  String? system,
}) {
  late StreamController<CompareOutcome> controller;
  var cancelled = false;
  var pending = entries.length;
  controller = StreamController<CompareOutcome>(
    onCancel: () => cancelled = true,
  );
  if (pending == 0) {
    controller.close();
    return controller.stream;
  }
  for (final entry in entries) {
    () async {
      try {
        final answer = await entry.provider.complete(
          [ChatMessage('user', question)],
          system: system,
        );
        return CompareOutcome(
          entry,
          answer: answer.trim().isEmpty ? null : answer,
          error: answer.trim().isEmpty ? '' : null,
        );
      } on LlmException catch (e) {
        return CompareOutcome(entry, error: e.message);
      } catch (_) {
        // Anything else is not known to be safe to show.
        return CompareOutcome(entry, error: '');
      }
    }().then((outcome) {
      if (!cancelled && !controller.isClosed) controller.add(outcome);
      if (--pending == 0 && !controller.isClosed) controller.close();
    });
  }
  return controller.stream;
}
