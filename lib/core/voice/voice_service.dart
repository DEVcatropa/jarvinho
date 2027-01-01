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
    final sentences = splitSentences(text);
    if (sentences.isEmpty) return;
    final speech = ++_speech;
    try {
      final langs = (await _tts.getLanguages as List?)?.map((e) => '$e') ?? const [];
      final id = pickLocale(langs, lang);
      if (id != null) await _tts.setLanguage(id);
      await _tts.setSpeechRate(rate);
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
