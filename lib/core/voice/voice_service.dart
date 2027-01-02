import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'sentence_splitter.dart';

/// Picks the best match for [lang] (like `pt_BR` or `de`) from the platform's
/// locale ids (like `pt-BR`, `pt_PT`, `de-DE`). Exact match first, then the
/// first one with the same language.
String? pickLocale(Iterable<String> available, String lang) {
  String norm(String s) => s.replaceAll('-', '_').toLowerCase();
  final want = norm(lang);
  final base = want.split('_').first;
  for (final a in available) {
    if (norm(a) == want) return a;
  }
  for (final a in available) {
    if (norm(a).split('_').first == base) return a;
  }
  return null;
}

/// Scores a device TTS voice for naturalness: neural/enhanced and
/// female pt-BR voices (like the ones people compare to cloud voices)
/// rank highest; robotic/compact ones lowest.
int voiceScore(String name, String locale, String lang) {
  final n = name.toLowerCase();
  var score = 0;
  if (locale.replaceAll('-', '_').toLowerCase() == lang.replaceAll('-', '_').toLowerCase()) { score += 50; }
  else if (locale.split(RegExp('[-_]')).first == lang.split('_').first) { score += 20; }
  for (final w in ['neural','enhanced','premium','natural','wavenet','studio']) {
    if (n.contains(w)) score += 30;
  }
  for (final w in ['female','feminina','maria','luciana','francisca','camila','vitoria','leticia','fernanda']) {
    if (n.contains(w)) score += 15;
  }
  for (final w in ['compact','robot','espeak','pico']) {
    if (n.contains(w)) score -= 40;
  }
  return score;
}

/// Best voice map ({name, locale}) for [lang], or null.
Map<String, String>? pickVoice(List<Map<String, String>> voices, String lang) {
  if (voices.isEmpty) return null;
  final sorted = [...voices]..sort((a, b) =>
      voiceScore(b['name'] ?? '', b['locale'] ?? '', lang)
          .compareTo(voiceScore(a['name'] ?? '', a['locale'] ?? '', lang)));
  return sorted.first;
}

/// Cleans markdown/code for speech: no fences, links or symbols read aloud.
String cleanForSpeech(String text) => text
    .replaceAll(RegExp(r'```[\s\S]*?```'), ' código omitido. ')
    .replaceAll(RegExp(r'`([^`]*)`'), r'$1')
    .replaceAll(RegExp(r'\[([^\]]+)\]\([^)]+\)'), r'$1')
    .replaceAll(RegExp(r'[*_#>]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Microphone (speech_to_text) and speech (flutter_tts), in the app's language.
class VoiceService {
  final _stt = SpeechToText();
  final _tts = FlutterTts();
  bool? _sttReady;

  Future<bool> _initStt() async {
    try {
      return _sttReady ??= await _stt.initialize();
    } catch (_) {
      return _sttReady = false;
    }
  }

  /// Returns false when voice input is not available.
  Future<bool> listen(String lang, void Function(String text, bool done) onResult) async {
    if (!await _initStt()) return false;
    final locales = await _stt.locales();
    final id = pickLocale(locales.map((l) => l.localeId), lang);
    await _stt.listen(
      listenOptions: SpeechListenOptions(localeId: id),
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
    );
    return true;
  }

  Future<void> stopListening() => _stt.stop();

  // Bumped by every speak/stop, so a superseded reply stops queueing.
  int _speech = 0;

  /// Reads [text] aloud sentence by sentence: the first sentence is queued
  /// at once and the rest follow it, instead of one utterance for the whole
  /// reply. A new reply interrupts the one still being read.
  Future<void> speak(String text, String lang, {double rate = 0.5}) async {
    final sentences = splitSentences(cleanForSpeech(text));
    if (sentences.isEmpty) return;
    final speech = ++_speech;
    try {
      final langs = (await _tts.getLanguages as List?)?.map((e) => '$e') ?? const [];
      final id = pickLocale(langs, lang);
      if (id != null) await _tts.setLanguage(id);
      await _tts.setSpeechRate(rate);
      await _tts.setPitch(1.05);
      try {
        final raw = await _tts.getVoices as List?;
        final voices = [
          for (final v in raw ?? const [])
            if (v is Map) {'name': '${v['name']}', 'locale': '${v['locale']}'},
        ];
        final best = pickVoice(voices, lang);
        if (best != null) await _tts.setVoice(best);
      } catch (_) {}
      if (speech != _speech) return; // stopped or replaced while setting up
      await _tts.stop();
      try {
        // Android only: queue each sentence after the previous one instead
        // of flushing it. Other platforms queue already and reject this.
        await _tts.setQueueMode(1);
      } catch (_) {}
      for (final sentence in sentences) {
        if (speech != _speech) return;
        await _tts.speak(sentence);
      }
    } catch (_) {
      // Speech is a nice-to-have; ignore platforms without TTS.
    }
  }

  Future<void> stopSpeaking() {
    _speech++;
    return _tts.stop();
  }
}
