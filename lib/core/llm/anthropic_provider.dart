import 'package:http/http.dart' as http;

import '../net/host_allowlist.dart';
import 'llm_provider.dart';

/// Claude, through the Anthropic Messages API.
class AnthropicProvider implements CancellableLlmProvider {
  AnthropicProvider({required this.apiKey, required this.model, http.Client? client})
    : _client = client ?? AllowlistClient(() => const [], () => false);

  static const defaultModel = 'claude-sonnet-5-5';
  static const models = ['claude-sonnet-5-5', 'claude-opus-5-5', 'claude-haiku-5-5', 'claude-fable-5-2'];

  final String apiKey;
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
    final json = await postJson(
      _client,
      Uri.https('api.anthropic.com', '/v1/messages'),
      {'x-api-key': apiKey, 'anthropic-version': '2023-06-01'},
      {
        'model': model,
        'max_tokens': 4096,
        'system': ?system,
        'messages': [
          for (final m in messages)
            {
              'role': m.role,
              'content': m.imageBase64 == null
                  ? m.text
                  : [
                      {'type': 'image', 'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': m.imageBase64}},
                      {'type': 'text', 'text': m.text},
                    ],
            },
        ],
      },
      token: token,
    );
    final content = json['content'];
    if (content is! List) throw LlmException('Unexpected response from Anthropic');
    return content.whereType<Map>().where((b) => b['type'] == 'text').map((b) => b['text'] as String).join();
  }
}
