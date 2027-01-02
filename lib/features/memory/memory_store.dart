import 'package:shared_preferences/shared_preferences.dart';
/// Persistent personal memory, local only. User can view/edit/delete.
class MemoryStore {
  MemoryStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'personalMemory';
  List<String> all() => _prefs.getStringList(_key) ?? [];
  Future<void> add(String note) async {
    final notes = all();
    if (note.trim().isEmpty || notes.contains(note.trim())) return;
    await _prefs.setStringList(_key, [...notes, note.trim()]);
  }
  Future<void> remove(String note) async =>
      _prefs.setStringList(_key, all().where((n) => n != note).toList());
  List<String> search(String q) =>
      all().where((n) => n.toLowerCase().contains(q.toLowerCase())).toList();
  String context() => all().isEmpty ? '' : '\nRemember about the user: ${all().join('; ')}';
}
