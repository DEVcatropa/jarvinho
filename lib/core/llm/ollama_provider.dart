import 'package:http/http.dart' as http;

import '../net/host_allowlist.dart';
import 'llm_provider.dart';

/// A local model served by Ollama on the user's own computer.
class OllamaProvider implements CancellableLlmProvider {
  /// The address is checked by the allowlist client (the app's, or
  /// a scoped one for exactly this address by default).
  OllamaProvider({required this.baseUrl, required this.model, http.Client? client})
    : _client = client ?? AllowlistClient(() => [baseUrl], () => true);

  static const defaultModel = 'llama3.2';
  static const models = ['llama3.2', 'qwen2.5-coder', 'gemma3'];

  final String baseUrl;
  final String model;
  final http.Client _client;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) =>
      completeCancellable(messages, system: system);

  @override
  Future<String> completeCancellable(
    List<ChatMessage> messages, {
    String? system,
    CancellationToken? token,
  }) async {
    final base = Uri.parse(baseUrl);
    final json = await postJson(
      _client,
      base.replace(path: '${base.path.replaceAll(RegExp(r'/$'), '')}/api/chat'),
      const {},
      {
        'model': model,
        'stream': false,
        'messages': [
          if (system != null) {'role': 'system', 'content': system},
          for (final m in messages) {'role': m.role, 'content': m.text},
        ],
      },
      token: token,
    );
    final text = json['message']?['content'];
    if (text is! String) throw LlmException('Unexpected response from Ollama');
    return text;
  }
}
