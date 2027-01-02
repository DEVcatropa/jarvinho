import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../cancellation.dart';

export '../cancellation.dart' show CancellationToken, CancelledException;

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

/// Providers that honour cancellation. Cancelling stops waiting and
/// discards the reply; the HTTP request itself may still finish on the
/// server (package:http has no abort), but nothing downstream runs.
abstract interface class CancellableLlmProvider implements LlmProvider {
  Future<String> completeCancellable(
    List<ChatMessage> messages, {
    String? system,
    CancellationToken? token,
  });
}

/// Races [future] against [token]; throws [CancelledException] on cancel.
Future<T> withCancellation<T>(Future<T> future, CancellationToken? token) {
  if (token == null) return future;
  if (token.isCancelled) return Future.error(const CancelledException());
  final completer = Completer<T>();
  final unregister = token.onCancel(() {
    if (!completer.isCompleted) {
      completer.completeError(const CancelledException());
    }
  });
  future.then((v) {
    unregister();
    if (!completer.isCompleted) completer.complete(v);
  }, onError: (Object e, StackTrace st) {
    unregister();
    if (!completer.isCompleted) completer.completeError(e, st);
  });
  return completer.future;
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
  Map<String, dynamic> body, {
  CancellationToken? token,
}) async {
  if (token?.isCancelled ?? false) throw const CancelledException();
  final http.Response res;
  try {
    res = await withCancellation(
      client
          .post(url, headers: {'content-type': 'application/json', ...headers}, body: jsonEncode(body))
          .timeout(requestTimeout),
      token,
    );
  } on CancelledException {
    rethrow;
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
