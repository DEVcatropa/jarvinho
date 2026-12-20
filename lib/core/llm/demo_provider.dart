import 'llm_provider.dart';

/// Works without any key: answers with a fixed, localized message so people
/// can try the app before choosing an AI.
class DemoProvider implements LlmProvider {
  DemoProvider(this.reply);
  final String reply;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return reply;
  }
}
