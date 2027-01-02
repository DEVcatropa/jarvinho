import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One measured outcome of a Jarvinho run. Verifiable metrics only:
/// verified or not, attempts, tool calls, latency, user rating if given.
class EvaluationRecord {
  const EvaluationRecord({
    required this.feature,
    required this.verified,
    this.attempts = 1,
    this.toolCalls = 0,
    this.latencyMs = 0,
    this.userRating,
    this.atMs = 0,
    this.confidence,
  });
  final String feature;
  final bool verified;
  final int attempts;
  final int toolCalls;
  final int latencyMs;
  final double? userRating; // 0..1
  final int atMs;

  /// Confidence declared before the outcome was known (#27), 0..1.
  /// Null for records written before confidence tracking existed.
  final double? confidence;
  Map<String, dynamic> toJson() => {
    'feature': feature,
    'verified': verified,
    'attempts': attempts,
    'toolCalls': toolCalls,
    'latencyMs': latencyMs,
    'userRating': userRating,
    'atMs': atMs,
    'confidence': confidence,
  };
  static EvaluationRecord fromJson(Map<String, dynamic> j) => EvaluationRecord(
    feature: '${j['feature'] ?? 'unknown'}'.substring(
      0,
      '${j['feature'] ?? 'unknown'}'.length > 64
          ? 64
          : '${j['feature'] ?? 'unknown'}'.length,
    ),
    verified: j['verified'] == true,
    attempts: ((j['attempts'] as num?)?.toInt() ?? 1).clamp(0, 1000),
    toolCalls: (j['toolCalls'] as num?)?.toInt() ?? 0,
    latencyMs: ((j['latencyMs'] as num?)?.toInt() ?? 0).clamp(0, 86400000),
    userRating: (j['userRating'] as num?)?.toDouble().clamp(0, 1),
    atMs: (j['atMs'] as num?)?.toInt() ?? 0,
    confidence: (j['confidence'] as num?)?.toDouble().clamp(0, 1),
  );
}

class FeatureMetrics {
  const FeatureMetrics(
    this.feature,
    this.runs,
    this.verifiedRate,
    this.avgAttempts,
    this.avgLatencyMs,
    this.avgRating,
  );
  final String feature;
  final int runs;
  final double verifiedRate;
  final double avgAttempts;
  final double avgLatencyMs;
  final double? avgRating;
}

/// Local self-evaluation: records outcomes, aggregates per feature, and
/// flags regressions when the recent verified rate drops versus baseline.
class SelfEvaluation {
  SelfEvaluation(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'selfEvaluation';
  static const _maxRecords = 500;

  List<EvaluationRecord> records() {
    // Corrupted records are skipped, never crash metrics (audit).
    final out = <EvaluationRecord>[];
    for (final r in _prefs.getStringList(_key) ?? []) {
      try {
        out.add(
          EvaluationRecord.fromJson(
            (jsonDecode(r) as Map).cast<String, dynamic>(),
          ),
        );
      } catch (_) {}
    }
    return out;
  }

  Future<void> record(EvaluationRecord r) async {
    final all = [...records(), r];
    final kept = all.length > _maxRecords
        ? all.sublist(all.length - _maxRecords)
        : all;
    await _prefs.setStringList(_key, [
      for (final e in kept) jsonEncode(e.toJson()),
    ]);
  }

  FeatureMetrics metrics(String feature) {
    final rs = records().where((r) => r.feature == feature).toList();
    if (rs.isEmpty) return FeatureMetrics(feature, 0, 0, 0, 0, null);
    final ratings = [
      for (final r in rs)
        if (r.userRating != null) r.userRating!,
    ];
    return FeatureMetrics(
      feature,
      rs.length,
      rs.where((r) => r.verified).length / rs.length,
      rs.map((r) => r.attempts).reduce((a, b) => a + b) / rs.length,
      rs.map((r) => r.latencyMs).reduce((a, b) => a + b) / rs.length,
      ratings.isEmpty ? null : ratings.reduce((a, b) => a + b) / ratings.length,
    );
  }

  /// Regression: last [window] runs verified rate at least [drop] below the
  /// earlier baseline, with enough samples on both sides.
  bool hasRegression(String feature, {int window = 10, double drop = 0.25}) {
    final rs = records().where((r) => r.feature == feature).toList();
    if (rs.length < window * 2) return false;
    final recent = rs.sublist(rs.length - window);
    final baseline = rs.sublist(0, rs.length - window);
    double rate(List<EvaluationRecord> l) =>
        l.where((r) => r.verified).length / l.length;
    return rate(baseline) - rate(recent) >= drop;
  }

  List<String> regressions() =>
      {for (final r in records()) r.feature}.where(hasRegression).toList();

  /// Confidence calibration (#27): mean squared error (Brier score)
  /// between declared confidence and the verified outcome, over records
  /// that declared one. 0 is perfect, 0.25 is coin-flip level; null when
  /// there is not enough data to judge — never a made-up number.
  double? calibrationError(String feature, {int minSamples = 5}) {
    final rs = records()
        .where((r) => r.feature == feature && r.confidence != null)
        .toList();
    if (rs.length < minSamples) return null;
    var sum = 0.0;
    for (final r in rs) {
      final outcome = r.verified ? 1.0 : 0.0;
      sum += (r.confidence! - outcome) * (r.confidence! - outcome);
    }
    return sum / rs.length;
  }
}
