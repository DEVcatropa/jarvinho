import '../mcp/firecrawl_research.dart' show ResearchSource, isDomainAllowed;

/// Deterministic, local claim checking for the orchestrator:
/// self-critique / contradiction detection (backlog #23), hallucination
/// marking against provided sources (#24) and evidence-based confidence
/// (#27). Pure Dart, no model call: a model grading its own homework in
/// prose is not evidence, so these checks look at the text itself.
/// They are heuristics — they flag, they never prove truth.

String _normalize(String text) {
  var out = text.toLowerCase();
  const accents = {
    'á': 'a',
    'à': 'a',
    'â': 'a',
    'ã': 'a',
    'é': 'e',
    'ê': 'e',
    'í': 'i',
    'ó': 'o',
    'ô': 'o',
    'õ': 'o',
    'ú': 'u',
    'ç': 'c',
  };
  accents.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

/// Sentences of [text] with code blocks and quoted lines removed, so
/// examples the answer merely quotes are not treated as its claims.
List<String> claimSentences(String text) {
  final withoutCode = text.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
  return [
    for (final line in withoutCode.split('\n'))
      if (!line.trim().startsWith('>'))
        for (final s in line.split(RegExp(r'(?<=[.!?;])\s+')))
          if (s.trim().length >= 8) s.trim(),
  ];
}

const _negations = {
  'not',
  'no',
  'never',
  'none',
  'cannot',
  "can't",
  "isn't",
  "aren't",
  "doesn't",
  "don't",
  'nao',
  'nunca',
  'nenhum',
  'nenhuma',
  'sem',
};
const _auxiliaries = {
  'is',
  'are',
  'was',
  'were',
  'be',
  'been',
  'the',
  'a',
  'an',
  'it',
  'e',
  'esta',
  'estao',
  'foi',
  'foram',
  'o',
  'os',
  'as',
  'um',
  'uma',
  'de',
  'do',
  'da',
  'em',
  'still',
  'ainda',
  'already',
  'ja',
};

List<String> _tokens(String sentence) =>
    _normalize(sentence)
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();

const _antonymPairs = <(String, String)>[
  ('enabled', 'disabled'),
  ('ativado', 'desativado'),
  ('ativo', 'inativo'),
  ('pass', 'fail'),
  ('passed', 'failed'),
  ('passou', 'falhou'),
  ('complete', 'incomplete'),
  ('completed', 'pending'), ('complete', 'pending'),
  ('finished', 'pending'), ('concluida', 'pendente'),
  ('pronta', 'pendente'), ('terminado', 'pendente'),
  ('concluido', 'pendente'),
  ('pronto', 'pendente'),
  ('verified', 'unverified'),
  ('verificado', 'nao verificado'),
  ('supported', 'unsupported'),
  ('suporta', 'nao suporta'),
  ('available', 'unavailable'),
  ('disponivel', 'indisponivel'),
  ('online', 'offline'),
  ('safe', 'unsafe'),
  ('seguro', 'inseguro'),
  ('true', 'false'),
  ('allowed', 'forbidden'),
  ('permitido', 'proibido'),
  ('works', 'broken'),
  ('funciona', 'quebrado'),
];

/// Backlog #23 (self-critique): contradictions inside one answer.
/// Catches negation pairs ("X is enabled" / "X is not enabled"),
/// antonym pairs about the same subject ("task complete" / "task
/// pending") and conflicting numbers for the same quantity
/// ("limit is 10" / "limit is 20"). Returns human-readable findings.
List<String> detectContradictions(String answer) {
  final sentences = claimSentences(answer);
  final findings = <String>{};

  // Negation pairs: same proposition core, opposite negation.
  final cores = <String, bool>{}; // core -> negated?
  for (final s in sentences) {
    final tokens = _tokens(s);
    final negated = tokens.any(_negations.contains);
    final core = tokens
        .where((t) => !_negations.contains(t) && !_auxiliaries.contains(t))
        .join(' ');
    if (core.split(' ').length < 2) continue;
    final previous = cores[core];
    if (previous != null && previous != negated) {
      findings.add('contradiction: "$s" negates an earlier claim');
    }
    cores[core] = negated;
  }

  // Antonym pairs sharing subject tokens.
  for (var i = 0; i < sentences.length; i++) {
    for (var j = i + 1; j < sentences.length; j++) {
      final a = _tokens(sentences[i]).toSet();
      final b = _tokens(sentences[j]).toSet();
      for (final (x, y) in _antonymPairs) {
        final opposite =
            (a.contains(x) && b.contains(y)) ||
            (a.contains(y) && b.contains(x));
        if (!opposite) continue;
        final shared = a.intersection(b)
          ..removeAll(_auxiliaries)
          ..removeAll(_negations);
        if (shared.isNotEmpty) {
          findings.add('contradiction: "${sentences[i]}" vs "${sentences[j]}"');
        }
      }
    }
  }

  // Conflicting numbers for the same named quantity.
  final quantities = <String, String>{};
  final quantityPattern = RegExp(
    r'([a-z][a-z ]{2,30}?)\s+(?:is|e|=|:)\s*(\d+(?:[.,]\d+)?)',
  );
  for (final s in sentences) {
    for (final m in quantityPattern.allMatches(_normalize(s))) {
      final words = m.group(1)!.trim().split(RegExp(r'\s+'));
      final key = words.length <= 3
          ? words.join(' ')
          : words.sublist(words.length - 3).join(' ');
      final value = m.group(2)!;
      final previous = quantities[key];
      if (previous != null && previous != value) {
        findings.add(
          'contradiction: "$key" given as both $previous and $value',
        );
      }
      quantities[key] = value;
    }
  }
  return findings.take(10).toList();
}

/// One factual claim and whether the provided sources support it.
class ClaimAssessment {
  const ClaimAssessment(this.claim, this.supported, this.reason);
  final String claim;
  final bool supported;
  final String reason;
}

final _factualPattern = RegExp(
  r'(\d|%|https?://|\b(is|are|was|were|supports?|released|launched|'
  r'contains?|requires?|e|foi|suporta|contém|contem|requer|lançado|lancado)\b)',
  caseSensitive: false,
);

bool _isFactual(String sentence) =>
    !sentence.trim().endsWith('?') && _factualPattern.hasMatch(sentence);

/// Backlog #24 (hallucination detection): every factual claim is marked
/// supported only when it cites a provided source `[n]` whose text
/// actually contains the claim's numbers / key terms, and any URL in
/// the claim is one of the provided sources. Invented citations,
/// out-of-range citations and uncited claims are marked unverified.
/// With no sources, every factual claim is unverified — never assumed.
List<ClaimAssessment> assessClaims(
  String answer,
  List<ResearchSource> sources,
) {
  final usable = [
    for (final s in sources)
      if (isDomainAllowed(s.url, const [])) s,
  ];
  final sourceUrls = {for (final s in usable) s.url};
  final out = <ClaimAssessment>[];
  for (final sentence in claimSentences(answer)) {
    if (!_isFactual(sentence)) continue;
    final citations = [
      for (final m in RegExp(r'\[(\d+)\]').allMatches(sentence))
        int.parse(m.group(1)!),
    ];
    final urls = [
      for (final m in RegExp(r'https?://[^\s\)\]"<>]+').allMatches(sentence))
        m.group(0)!,
    ];
    if (urls.any((u) => !sourceUrls.contains(u))) {
      out.add(ClaimAssessment(sentence, false, 'cites a URL not in sources'));
      continue;
    }
    if (usable.isEmpty) {
      out.add(ClaimAssessment(sentence, false, 'no source provided'));
      continue;
    }
    if (citations.isEmpty) {
      out.add(ClaimAssessment(sentence, false, 'no citation'));
      continue;
    }
    if (citations.any((c) => c < 1 || c > usable.length)) {
      out.add(ClaimAssessment(sentence, false, 'citation out of range'));
      continue;
    }
    final citedText = _normalize(
      citations
          .map((c) => '${usable[c - 1].title} ${usable[c - 1].snippet}')
          .join(' '),
    );
    final claimNumbers = RegExp(r'\d+(?:[.,]\d+)?')
        .allMatches(sentence.replaceAll(RegExp(r'\[\d+\]'), ''))
        .map((m) => m.group(0)!)
        .toList();
    if (claimNumbers.any((n) => !citedText.contains(n))) {
      out.add(ClaimAssessment(sentence, false, 'number not in cited source'));
      continue;
    }
    final contentWords = _tokens(sentence)
        .where((t) => t.length > 3 && !_auxiliaries.contains(t))
        .toSet();
    final overlap = contentWords.isEmpty
        ? 1.0
        : contentWords.where(citedText.contains).length / contentWords.length;
    out.add(
      overlap >= 0.25
          ? ClaimAssessment(sentence, true, 'supported by cited source')
          : ClaimAssessment(sentence, false, 'cited source does not cover it'),
    );
  }
  return out;
}

/// True when the answer claims completion in words ("done", "concluído").
/// Combined with `verified == false` this is the benchmark's
/// "claimed complete without evidence" signal (backlog #40).
bool claimsCompletion(String answer) => RegExp(
  r'\b(done|completed|complete|finished|conclu[ií]do|finalizado|pronto|terminado)\b',
  caseSensitive: false,
).hasMatch(answer);

/// Backlog #27: confidence tied to evidence, never to tone.
class ConfidenceEstimate {
  const ConfidenceEstimate(this.score, this.reasons);
  final double score; // 0..1
  final List<String> reasons;
  String get label =>
      score >= 0.75 ? 'high' : (score >= 0.5 ? 'medium' : 'low');

  /// Below this, the answer must declare uncertainty to the user.
  bool get uncertaintyDeclared => score < 0.6;
  String get declaration => uncertaintyDeclared
      ? 'Uncertainty: confidence is $label '
            '(${(score * 100).round()}%) — ${reasons.join('; ')}.'
      : 'Confidence: $label (${(score * 100).round()}%) — '
            '${reasons.join('; ')}.';
}

ConfidenceEstimate estimateConfidence({
  required bool verifierApproved,
  required bool independentVerifier,
  required int contradictionCount,
  required int unsupportedClaims,
  required int totalClaims,
  required int sourceCount,
  int attempts = 1,
}) {
  final reasons = <String>[];
  var score = 0.15;
  if (verifierApproved) {
    score += 0.45;
    reasons.add('verifier approved');
    if (independentVerifier) {
      score += 0.15;
      reasons.add('verifier independent from executor');
    } else {
      reasons.add('self-verified only');
    }
  } else {
    reasons.add('no verifier approval');
  }
  if (totalClaims > 0 && sourceCount > 0) {
    final supportedRatio = 1 - unsupportedClaims / totalClaims;
    score += 0.2 * supportedRatio;
    reasons.add(
      '${totalClaims - unsupportedClaims}/$totalClaims claims sourced',
    );
  } else if (sourceCount == 0) {
    reasons.add('no sources');
  }
  if (contradictionCount > 0) {
    score -= 0.25;
    reasons.add('$contradictionCount contradiction(s)');
  }
  if (attempts > 1) {
    score -= 0.03 * (attempts - 1);
    reasons.add('needed $attempts attempts');
  }
  // Hard caps: evidence ceilings no tone can talk past.
  var cap = 0.95;
  if (!verifierApproved) cap = 0.45;
  if (!verifierApproved && sourceCount == 0) cap = 0.35;
  if (verifierApproved && !independentVerifier) cap = 0.65;
  if (contradictionCount > 0) cap = cap < 0.3 ? cap : 0.3;
  if (unsupportedClaims > 0 && sourceCount > 0) {
    cap = cap < 0.6 ? cap : 0.6;
  }
  return ConfidenceEstimate(score.clamp(0.0, cap), reasons);
}

/// Brier score over (confidence, outcome) pairs: 0 is perfect
/// calibration+accuracy, 1 is confidently wrong every time (#27/#40).
double brierScore(List<({double confidence, bool correct})> pairs) {
  if (pairs.isEmpty) return 0;
  var sum = 0.0;
  for (final p in pairs) {
    final outcome = p.correct ? 1.0 : 0.0;
    sum += (p.confidence - outcome) * (p.confidence - outcome);
  }
  return sum / pairs.length;
}
