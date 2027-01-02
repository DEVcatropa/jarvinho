import 'package:http/http.dart' as http;

import 'llm_provider.dart';
import 'openai_provider.dart';

/// DeepSeek through its OpenAI-compatible Chat Completions API.
/// Suggested first in the setup wizard: it is low-cost and new accounts
/// get free credits, so people can start without hunting for a key.
/// It still needs the user's own API key, like every cloud provider.
class DeepSeekProvider implements CancellableLlmProvider {
  DeepSeekProvider({required this.apiKey, this.model = defaultModel, http.Client? client})
    : _inner = OpenAiProvider(apiKey: apiKey, model: model, baseUrl: baseUrl, client: client);

  static const baseUrl = 'https://api.deepseek.com';
  static const signupUrl = 'https://platform.deepseek.com/api_keys';
  static const defaultModel = 'deepseek-chat';
  static const models = ['deepseek-chat', 'deepseek-reasoner'];

  final String apiKey;
  final String model;
  final OpenAiProvider _inner;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) =>
      _inner.complete(messages, system: system);

  @override
  Future<String> completeCancellable(
    List<ChatMessage> messages, {
    String? system,
    CancellationToken? token,
  }) => _inner.completeCancellable(messages, system: system, token: token);
}
