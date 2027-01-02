import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../net/host_allowlist.dart';

/// A downloaded translation. Data only: plain strings, never code.
class LanguagePack {
  const LanguagePack(this.locale, this.name, this.strings);
  final String locale;
  final String name;
  final Map<String, String> strings;
}

class LanguagePackException implements Exception {
  LanguagePackException(this.reason);
  final String reason;
  @override
  String toString() => 'Invalid language pack: $reason';
}

final localePattern = RegExp(r'^[a-z]{2,3}(_[A-Z]{2})?$');
final _placeholder = RegExp(r'\{([A-Za-z][A-Za-z0-9_]*)\}');
// Bidi overrides/isolates can make text display differently from what it is
// ("Trojan Source"); C0/C1 controls other than newline have no business here.
final _forbiddenChars = RegExp('[\u0000-\u0009\u000B-\u001F\u007F-\u009F\u202A-\u202E\u2066-\u2069]');
const maxPackBytes = 256 * 1024;
const maxValueLength = 500;
const maxNameLength = 40;

Set<String> placeholdersOf(String s) => _placeholder.allMatches(s).map((m) => m.group(1)!).toSet();

/// Reads the English ARB template: key -> English text, `@` metadata skipped.
Map<String, String> parseArbTemplate(String arb) {
  final json = jsonDecode(arb) as Map<String, dynamic>;
  return {
    for (final e in json.entries)
      if (!e.key.startsWith('@')) e.key: e.value as String,
  };
}

/// Strict validation. Anything unexpected rejects the whole pack.
LanguagePack validateLanguagePack(String raw, String expectedLocale, Map<String, String> template) {
  if (utf8.encode(raw).length > maxPackBytes) throw LanguagePackException('file too large');
  final Object? json;
  try {
    json = jsonDecode(raw);
  } on FormatException {
    throw LanguagePackException('not JSON');
  }
  if (json is! Map<String, dynamic>) throw LanguagePackException('root must be an object');
  const allowed = {'schema', 'locale', 'name', 'strings'};
  final extra = json.keys.toSet().difference(allowed);
  if (extra.isNotEmpty) throw LanguagePackException('unknown fields: ${extra.join(', ')}');
  if (json['schema'] != 1) throw LanguagePackException('unsupported schema');
  if (json['locale'] != expectedLocale || !localePattern.hasMatch(expectedLocale)) {
    throw LanguagePackException('locale mismatch');
  }
  final name = json['name'];
  if (name is! String || name.trim().isEmpty || name.length > maxNameLength) {
    throw LanguagePackException('bad name');
  }
  _checkPlainText('name', name);
  final strings = json['strings'];
  if (strings is! Map<String, dynamic>) throw LanguagePackException('strings must be an object');

  final out = <String, String>{};
  for (final e in strings.entries) {
    final english = template[e.key];
    if (english == null) throw LanguagePackException('unknown key ${e.key}');
    final v = e.value;
    if (v is! String) throw LanguagePackException('${e.key} must be a string');
    if (v.isEmpty || v.length > maxValueLength) throw LanguagePackException('${e.key} has bad length');
    _checkPlainText(e.key, v);
    final braces = v.replaceAll(_placeholder, '');
    if (braces.contains('{') || braces.contains('}')) {
      throw LanguagePackException('${e.key} has stray braces');
    }
    final want = placeholdersOf(english);
    final got = placeholdersOf(v);
    if (want.length != got.length || !want.containsAll(got)) {
      throw LanguagePackException('${e.key} placeholders must be ${want.join(', ')}');
    }
    out[e.key] = v;
  }
  return LanguagePack(expectedLocale, name, out);
}

void _checkPlainText(String key, String v) {
  if (_forbiddenChars.hasMatch(v)) throw LanguagePackException('$key has control characters');
  if (v.contains('<') || v.contains('>')) throw LanguagePackException('$key contains markup');
  if (RegExp(r'\b(javascript|data|file):', caseSensitive: false).hasMatch(v)) {
    throw LanguagePackException('$key contains a URL scheme');
  }
}

/// Downloads packs from the project's repository, validates and caches them.
class LanguagePackService {
  LanguagePackService(this._prefs, {http.Client? client, this.template}) : _client = client ?? AllowlistClient(() => const [], () => false);

  static const baseUrl = 'https://raw.githubusercontent.com/DEVcatropa/jarvinho/main/l10n_packs';

  final SharedPreferences _prefs;
  final http.Client _client;
  Map<String, String>? template;

  Future<Map<String, String>> _template() async =>
      template ??= parseArbTemplate(await rootBundle.loadString('lib/l10n/app_en.arb'));

  static String _cacheKey(String locale) => 'langpack.$locale';

  /// The cached pack, re-validated, or null.
  Future<LanguagePack?> cached(String locale) async {
    final raw = _prefs.getString(_cacheKey(locale));
    if (raw == null) return null;
    try {
      return validateLanguagePack(raw, locale, await _template());
    } on LanguagePackException {
      await _prefs.remove(_cacheKey(locale));
      return null;
    }
  }

  /// Downloads, validates and caches. Throws on any failure; callers fall back to English.
  Future<LanguagePack> download(String locale) async {
    if (!localePattern.hasMatch(locale)) throw LanguagePackException('bad locale');
    final res = await _client.get(Uri.parse('$baseUrl/$locale.json')).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw LanguagePackException('HTTP ${res.statusCode}');
    if (res.bodyBytes.length > maxPackBytes) throw LanguagePackException('file too large');
    final raw = utf8.decode(res.bodyBytes);
    final pack = validateLanguagePack(raw, locale, await _template());
    await _prefs.setString(_cacheKey(locale), raw);
    return pack;
  }
}
