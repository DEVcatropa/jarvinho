import 'package:http/http.dart' as http;

import '../net/host_allowlist.dart';
import 'llm_provider.dart';

/// OpenAI, or any OpenAI-compatible server (OpenRouter, LM Studio, Groq…),
/// through the Chat Completions API.
class OpenAiProvider implements CancellableLlmProvider {
  OpenAiProvider({
    required this.apiKey,
    required this.model,
    this.baseUrl = openAiBaseUrl,
    http.Client? client,
  }) : _client = client ?? AllowlistClient(() => [baseUrl], () => true);

  static const openAiBaseUrl = 'https://api.openai.com/v1';

  static const defaultModel = 'gpt-5-mini';
  static const models = ['gpt-5-mini', 'gpt-5'];

  final String apiKey;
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
    final json = await postJson(
      _client,
      Uri.parse('${baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/chat/completions'),
      {if (apiKey.isNotEmpty) 'authorization': 'Bearer $apiKey'},
      {
        'model': model,
        'messages': [
          if (system != null) {'role': 'system', 'content': system},
          for (final m in messages)
            {
              'role': m.role,
              'content': m.imageBase64 == null
                  ? m.text
                  : [
                      {'type': 'text', 'text': m.text},
                      {'type': 'image_url', 'image_url': {'url': 'data:image/jpeg;base64,${m.imageBase64}'}},
                    ],
            },
        ],
      },
      token: token,
    );
    final choices = json['choices'];
    final first = choices is List && choices.isNotEmpty ? choices.first : null;
    final msg = first is Map ? first['message'] : null;
    final content = msg is Map ? msg['content'] : null;
    // Some gateways (OmniRoute) send the answer as a list of text parts.
    final text = content is List
        ? content.whereType<Map>().map((p) => p['text']).whereType<String>().join()
        : content;
    if (text is! String || text.isEmpty) throw LlmException('Unexpected response from ${Uri.parse(baseUrl).host}');
    return text;
  }
}
