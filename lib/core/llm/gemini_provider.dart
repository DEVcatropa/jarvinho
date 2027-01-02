import 'package:http/http.dart' as http;

import '../net/host_allowlist.dart';
import 'llm_provider.dart';

/// Google Gemini through the Generative Language API (`generateContent`).
///
/// The key goes in the `x-goog-api-key` header, so it never lands in a URL.
class GeminiProvider implements CancellableLlmProvider {
  GeminiProvider({
    required this.apiKey,
    required this.model,
    this.baseUrl = geminiBaseUrl,
    http.Client? client,
  }) : _client = client ?? AllowlistClient(() => [baseUrl], () => false);

  static const geminiBaseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  static const defaultModel = 'gemini-3.8-flash';
  static const models = ['gemini-3.8-flash', 'gemini-3.5-flash-lite'];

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
      Uri.parse(
        '${baseUrl.trim().replaceAll(RegExp(r'/+$'), '')}/models/${Uri.encodeComponent(model)}:generateContent',
      ),
      {if (apiKey.isNotEmpty) 'x-goog-api-key': apiKey},
      {
        if (system != null) 'systemInstruction': {'parts': [{'text': system}]},
        'contents': [
          for (final m in messages)
            {'role': m.role == 'assistant' ? 'model' : 'user', 'parts': [
                {'text': m.text},
                if (m.imageBase64 != null) {'inlineData': {'mimeType': 'image/jpeg', 'data': m.imageBase64}},
              ]},
        ],
      },
      token: token,
    );
    final candidates = json['candidates'];
    final first = candidates is List && candidates.isNotEmpty ? candidates.first : null;
    final content = first is Map ? first['content'] : null;
    final parts = content is Map ? content['parts'] : null;
    final text = parts is List
        ? parts
            .whereType<Map>()
            .where((p) => p['thought'] != true && p['text'] is String)
            .map((p) => p['text'] as String)
            .join()
        : null;
    if (text == null || text.isEmpty) throw LlmException('Unexpected response from ${Uri.parse(baseUrl).host}');
    return text;
  }
}
