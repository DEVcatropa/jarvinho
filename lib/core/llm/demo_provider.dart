import 'llm_provider.dart';

/// Works without any key: answers with a fixed, localized message so people
/// can try the app before choosing an AI.
class DemoProvider implements CancellableLlmProvider {
  DemoProvider(this.reply);
  final String reply;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) =>
      completeCancellable(messages, system: system);

  @override
  Future<String> completeCancellable(
    List<ChatMessage> messages, {
    String? system,
    CancellationToken? token,
  }) async {
    await withCancellation(
      Future<void>.delayed(const Duration(milliseconds: 400)),
      token,
    );
    return reply;
  }
}
