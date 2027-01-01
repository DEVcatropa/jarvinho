import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../llm/llm_provider.dart';

/// The conversation, kept only on this device so it survives a restart.
///
/// Plain preferences, like the non-secret settings: keys and tokens never
/// live here. Reloaded messages are sent to the configured AI as context,
/// exactly as they were within the session they were written in. Error
/// bubbles are kept so the screen looks the same after a restart, but the
/// chat screen never sends them to the AI.
class ChatHistoryStore {
  ChatHistoryStore(this._prefs);

  final SharedPreferences _prefs;

  static const _key = 'chatHistory';

  /// Bounds the preferences size and the context sent with each request.
  /// Only the most recent messages are kept.
  static const maxMessages = 200;

  static const _roles = {'user', 'assistant', 'error'};

  List<ChatMessage> load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      // Entries that do not look like a message are dropped, not trusted.
      final messages = <ChatMessage>[
        for (final m in decoded)
          if (m is Map && _roles.contains(m['role']) && m['text'] is String)
            ChatMessage(m['role'] as String, m['text'] as String),
      ];
      return _recent(messages);
    } catch (_) {
      return []; // Tampered or unreadable: start with an empty chat.
    }
  }

  Future<void> save(List<ChatMessage> messages) async {
    final kept = _recent(messages);
    if (kept.isEmpty) {
      await _prefs.remove(_key);
      return;
    }
    await _prefs.setString(
      _key,
      jsonEncode([
        for (final m in kept) {'role': m.role, 'text': m.text},
      ]),
    );
  }

  Future<void> clear() async {
    await _prefs.remove(_key);
  }

  static List<ChatMessage> _recent(List<ChatMessage> messages) =>
      messages.length <= maxMessages
      ? messages
      : messages.sublist(messages.length - maxMessages);
}
