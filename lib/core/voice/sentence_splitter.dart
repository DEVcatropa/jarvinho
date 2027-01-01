/// Splits assistant replies into sentences, so speech is queued sentence by
/// sentence and starts with the first one instead of handing the TTS engine
/// the whole reply as a single utterance (which some engines truncate).
///
/// Providers return the full reply at once today. [SentenceSplitter] also
/// accepts text in pieces and holds a trailing partial sentence until its
/// end is known, so a streaming provider can feed it as text arrives.
List<String> splitSentences(String text) {
  final splitter = SentenceSplitter();
  return [...splitter.add(text), ...splitter.flush()];
}

class SentenceSplitter {
  String _pending = '';

  /// Adds a piece of text and returns the sentences it completes.
  List<String> add(String chunk) {
    _pending += chunk;
    return _drain(endOfText: false);
  }

  /// Returns whatever is left, as the last sentence.
  List<String> flush() => _drain(endOfText: true);

  List<String> _drain({required bool endOfText}) {
    final sentences = <String>[];
    var start = 0;
    var i = 0;
    while (i < _pending.length) {
      final end = _sentenceEnd(i, endOfText: endOfText);
      if (end == null) {
        i++;
        continue;
      }
      _emit(sentences, _pending.substring(start, end));
      start = i = end;
    }
    _pending = _pending.substring(start);
    if (endOfText) {
      _emit(sentences, _pending);
      _pending = '';
    } else {
      // A run-on with no sentence end must not grow into one huge utterance:
      // hand over everything up to the last space before the limit.
      while (_pending.length > _maxChunk) {
        final cut = _pending.lastIndexOf(_space, _maxChunk);
        if (cut <= 0) break;
        _emit(sentences, _pending.substring(0, cut));
        _pending = _pending.substring(cut + 1);
      }
    }
    return sentences;
  }

  /// If a sentence ends at [i] in [_pending], returns the index just past
  /// it (including closing quotes or brackets), else null. A terminator at
  /// the very end of the pending text only counts at [endOfText]: the next
  /// piece might turn `3.` into `3.14`, or add the closing quote.
  int? _sentenceEnd(int i, {required bool endOfText}) {
    final char = _pending[i];
    if (char == '\n' || char == '\r') return i + 1; // lists and paragraphs
    final isCjk = _immediateTerminators.contains(char);
    if (!isCjk && !_terminators.contains(char)) return null;

    // Group runs like `?!`, `...` or `…!` into one ending.
    var end = i + 1;
    while (end < _pending.length &&
        (_terminators.contains(_pending[end]) || _immediateTerminators.contains(_pending[end]))) {
      end++;
    }
    final group = _pending.substring(i, end);
    while (end < _pending.length && _closers.contains(_pending[end])) {
      end++;
    }
    if (end >= _pending.length) return endOfText && _isEnding(i, group, end) ? end : null;
    // Scripts that write no space after a full stop end the sentence here.
    if (isCjk) return end;
    // `example.com`, `main.dart`, `word.Next`: no space, no new sentence.
    if (!_space.hasMatch(_pending[end])) return null;
    return _isEnding(i, group, end) ? end : null;
  }

  /// Whether the terminator [group] starting at [i] really ends a sentence,
  /// rather than being a decimal point, an abbreviation or a list number.
  /// [end] is just past the group and any closing quotes or brackets.
  bool _isEnding(int i, String group, int end) {
    if (group != '.') return true; // ! ? … and runs of them always end one
    final before = i > 0 ? _pending[i - 1] : '';
    final after = end < _pending.length ? _nextMeaningful(end) : '';
    if (_digit.hasMatch(before) && _digit.hasMatch(after)) return false; // 3.14

    final word = _wordBefore(i);
    if (word.isEmpty) {
      // `1. First` is a list number, `...scored 5. Then` ends a sentence.
      return !_digit.hasMatch(before) || !_isListNumber(i);
    }
    final lower = word.toLowerCase();
    if (word.length == 1) return false; // initials: J. R. R. Tolkien, U.S.A.
    if (_titles.contains(lower)) return false; // Dr. Silva, Prof. Lee
    if (_abbreviations.contains(lower)) {
      // `etc. Then` ends a sentence, `etc. and so on` and `Fig. 3` do not.
      return after.isEmpty || _uppercase.hasMatch(after);
    }
    return true;
  }

  /// Whether the number before the dot at [i] starts a list item, as in
  /// `Steps: 1. Do it`, rather than ending a sentence.
  bool _isListNumber(int i) {
    var start = i;
    while (start > 0 && _digit.hasMatch(_pending[start - 1])) {
      start--;
    }
    var spaced = false;
    while (start > 0 && (_pending[start - 1] == ' ' || _pending[start - 1] == '\t')) {
      spaced = true;
      start--;
    }
    if (start == 0) return true;
    final before = _pending[start - 1];
    // `...Do it. 2. Done` is a list; the `14.` in `3.14.` is not.
    return '\n:;(['.contains(before) || (spaced && '.!?'.contains(before));
  }

  /// The letters immediately before index [i], e.g. `Dr` in `Dr. Silva`.
  String _wordBefore(int i) {
    var start = i;
    while (start > 0 && _letter.hasMatch(_pending[start - 1])) {
      start--;
    }
    return _pending.substring(start, i);
  }

  /// First character at or after [i] that is not space or an opening quote.
  String _nextMeaningful(int i) {
    while (i < _pending.length && (_space.hasMatch(_pending[i]) || _openers.contains(_pending[i]))) {
      i++;
    }
    return i < _pending.length ? _pending[i] : '';
  }

  void _emit(List<String> sentences, String raw) {
    // Markdown list and heading markers are not read aloud.
    final text = raw.trim().replaceFirst(_markdownMarker, '');
    if (_letterOrDigit.hasMatch(text)) sentences.add(text);
  }

  static const _maxChunk = 600;
  static final _space = RegExp(r'\s');
  static final _digit = RegExp(r'\p{N}', unicode: true);
  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _uppercase = RegExp(r'\p{Lu}', unicode: true);
  static final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
  static final _markdownMarker = RegExp(r'^(?:#{1,6}\s+|>\s+|[-*•]\s+)+');

  static const _terminators = '.!?…';
  // Full stops of scripts that do not put a space after them: CJK, Arabic,
  // Urdu, Devanagari, Armenian, Ethiopic, Myanmar and Khmer.
  static const _immediateTerminators = '。！？．｡؟۔।॥։።။។';
  static const _closers = '"\'”’»›)]}」』】〉》';
  static const _openers = '"\'“‘«‹([{「『【〈《';

  /// Titles, which are always followed by a name: never a sentence end.
  static const _titles = {
    'mr', 'mrs', 'ms', 'miss', 'dr', 'dra', 'drs', 'prof', 'profa', 'sr', 'sra', 'srta', 'srs',
    'st', 'sto', 'sta', 'pe', 'mme', 'mlle', 'mm', 'hon', 'rev', 'gen', 'sen', 'gov', 'sgt',
    'capt', 'lt', 'col', 'maj', 'eng', 'arq',
  };

  /// Abbreviations that end a sentence only before a capital letter.
  static const _abbreviations = {
    'etc', 'vs', 'approx', 'appt', 'dept', 'est', 'fig', 'figs', 'inc', 'ltd', 'corp', 'co',
    'al', 'ca', 'cf', 'ed', 'eds', 'vol', 'vols', 'pp', 'no', 'nos', 'min', 'max', 'sec',
    'secs', 'hr', 'hrs', 'jan', 'feb', 'mar', 'apr', 'jun', 'jul', 'aug', 'sep', 'sept',
    'oct', 'nov', 'dec', 'ex', 'obs', 'av', 'ave', 'blvd', 'rd', 'mt', 'ft', 'oz', 'lb',
    'lbs', 'univ', 'assn', 'bros', 'dist', 'pág', 'bzw', 'nr',
  };
}
