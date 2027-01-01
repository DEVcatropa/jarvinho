import 'dart:convert';

import 'package:http/http.dart' as http;

/// One message in a conversation. [role] is `user` or `assistant`.
class ChatMessage {
  const ChatMessage(this.role, this.text, {this.imageBase64});
  final String role;
  final String text;
  final String? imageBase64;
}

/// Every AI backend implements this. Add a new AI by adding a file here.
abstract class LlmProvider {
  /// Sends the conversation and returns the assistant's reply.
  Future<String> complete(List<ChatMessage> messages, {String? system});
}

/// An error safe to show to the user: it never contains the API key.
class LlmException implements Exception {
  LlmException(this.message);
  final String message;
  @override
  String toString() => message;
}

// Generous: local Ollama models on a laptop CPU can take a minute or more.
const requestTimeout = Duration(minutes: 3);

/// POSTs JSON and returns the decoded body, turning HTTP errors into [LlmException].
Future<Map<String, dynamic>> postJson(
  http.Client client,
  Uri url,
  Map<String, String> headers,
  Map<String, dynamic> body,
) async {
  final http.Response res;
  try {
    res = await client
        .post(url, headers: {'content-type': 'application/json', ...headers}, body: jsonEncode(body))
        .timeout(requestTimeout);
  } on http.ClientException catch (e) {
    // The allowlist client refuses unknown hosts; say so plainly.
    if (e.message.startsWith('Blocked')) throw LlmException(e.message);
    throw LlmException('Network error reaching ${url.host}');
  } catch (e) {
    // Only the host goes into the message, never headers.
    throw LlmException('Network error reaching ${url.host}');
  }
  Map<String, dynamic>? json;
  try {
    json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {}
  if (res.statusCode != 200 || json == null) {
    final err = json?['error'];
    final detail = err is Map ? err['message'] : err;
    throw LlmException('HTTP ${res.statusCode}${detail is String ? ': $detail' : ''}');
  }
  return json;
}
