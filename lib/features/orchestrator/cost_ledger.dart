import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Cost management (backlog #41): tokens, calls, latency and estimated
/// cost per task, with a budget that warns before it is exceeded and
/// blocks (or asks for authorization) instead of silently overspending.
///
/// Providers do not report usage through [LlmProvider.complete], so token
/// counts are a local estimate (~4 chars/token) and prices are
/// configurable defaults, NOT billing truth: the provider's own invoice
/// is authoritative. Demo and local Ollama cost nothing.

/// Rough token estimate used for budgeting and routing. Deliberately
/// simple and deterministic so reports are reproducible in tests.
int estimateTokens(String text) =>
    text.isEmpty ? 0 : (text.length / 4).ceil().clamp(1, 1 << 30);

/// Estimated price of one provider, USD per 1k tokens.
class ProviderPricing {
  const ProviderPricing(this.inputPer1kUsd, this.outputPer1kUsd);
  final double inputPer1kUsd;
  final double outputPer1kUsd;

  /// Blended price used only to rank providers against each other.
  double get blendedPer1kUsd => (inputPer1kUsd + outputPer1kUsd) / 2;

  double costUsd({required int promptTokens, required int completionTokens}) =>
      promptTokens / 1000 * inputPer1kUsd +
      completionTokens / 1000 * outputPer1kUsd;
}

/// Default estimates per provider kind name. Override per orchestrator
/// when the user's plan/model differs; unknown providers get a mid-range
/// estimate so they are never treated as free by accident.
const defaultProviderPricing = <String, ProviderPricing>{
  'demo': ProviderPricing(0, 0),
  'ollama': ProviderPricing(0, 0),
  'deepseek': ProviderPricing(0.00027, 0.0011),
  'gemini': ProviderPricing(0.0001, 0.0004),
  'openai': ProviderPricing(0.0005, 0.0015),
  'anthropic': ProviderPricing(0.003, 0.015),
  'compatible': ProviderPricing(0.001, 0.003),
};
const unknownProviderPricing = ProviderPricing(0.001, 0.003);

ProviderPricing pricingFor(
  String provider, [
  Map<String, ProviderPricing> overrides = const {},
]) =>
    overrides[provider] ??
    defaultProviderPricing[provider] ??
    unknownProviderPricing;

/// One provider call, successful or not. Failed calls still cost latency
/// (and sometimes tokens), so they are recorded too.
class CostEntry {
  const CostEntry({
    required this.provider,
    required this.role,
    required this.promptTokens,
    required this.completionTokens,
    required this.latencyMs,
    required this.ok,
    required this.estimatedUsd,
  });
  final String provider;

  /// coordinator / specialist / verifier / correction / chat ...
  final String role;
  final int promptTokens;
  final int completionTokens;
  final int latencyMs;
  final bool ok;
  final double estimatedUsd;
  int get totalTokens => promptTokens + completionTokens;
  Map<String, dynamic> toJson() => {
    'provider': provider,
    'role': role,
    'promptTokens': promptTokens,
    'completionTokens': completionTokens,
    'latencyMs': latencyMs,
    'ok': ok,
    'estimatedUsd': estimatedUsd,
  };
}

/// Aggregated cost of one task: the per-task report of backlog #41.
class CostReport {
  const CostReport([this.entries = const []]);
  final List<CostEntry> entries;
  int get calls => entries.length;
  int get failedCalls => entries.where((e) => !e.ok).length;
  int get promptTokens => entries.fold(0, (sum, e) => sum + e.promptTokens);
  int get completionTokens =>
      entries.fold(0, (sum, e) => sum + e.completionTokens);
  int get totalTokens => promptTokens + completionTokens;
  int get latencyMs => entries.fold(0, (sum, e) => sum + e.latencyMs);
  double get estimatedUsd =>
      entries.fold(0.0, (sum, e) => sum + e.estimatedUsd);

  Map<String, CostReport> get byProvider {
    final grouped = <String, List<CostEntry>>{};
    for (final e in entries) {
      grouped.putIfAbsent(e.provider, () => []).add(e);
    }
    return {for (final e in grouped.entries) e.key: CostReport(e.value)};
  }

  Map<String, dynamic> toJson() => {
    'calls': calls,
    'failedCalls': failedCalls,
    'promptTokens': promptTokens,
    'completionTokens': completionTokens,
    'totalTokens': totalTokens,
    'latencyMs': latencyMs,
    'estimatedUsd': estimatedUsd,
    'byProvider': {for (final e in byProvider.entries) e.key: e.value.toJson()},
  };

  /// One-line, language-neutral summary for cards and logs (no secrets:
  /// only counts). The USD figure is an estimate, marked with `~`.
  String get summaryLine =>
      '$calls calls · $totalTokens tokens · ${latencyMs}ms · '
      '~US\$ ${estimatedUsd.toStringAsFixed(4)}';
}

/// Per-task ledger. Owned by exactly one execution, like [CallBudget],
/// so concurrent tasks never mix costs.
class CostLedger {
  CostLedger({this.pricingOverrides = const {}});
  final Map<String, ProviderPricing> pricingOverrides;
  final _entries = <CostEntry>[];
  List<CostEntry> get entries => List.unmodifiable(_entries);
  CostReport get report => CostReport(List.unmodifiable(_entries));

  CostEntry record({
    required String provider,
    required String role,
    required String prompt,
    String reply = '',
    required int latencyMs,
    required bool ok,
  }) {
    final promptTokens = estimateTokens(prompt);
    final completionTokens = ok ? estimateTokens(reply) : 0;
    final entry = CostEntry(
      provider: provider,
      role: role,
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      latencyMs: latencyMs,
      ok: ok,
      estimatedUsd: pricingFor(
        provider,
        pricingOverrides,
      ).costUsd(promptTokens: promptTokens, completionTokens: completionTokens),
    );
    _entries.add(entry);
    return entry;
  }

  /// Estimated cost of a call that has not happened yet, assuming the
  /// reply is about as long as the prompt. Used to check the budget
  /// BEFORE spending, not after.
  double projectedUsd(String provider, String prompt) {
    final tokens = estimateTokens(prompt);
    return pricingFor(
      provider,
      pricingOverrides,
    ).costUsd(promptTokens: tokens, completionTokens: tokens);
  }

  int projectedTokens(String prompt) => estimateTokens(prompt) * 2;
}

enum BudgetLevel { ok, warning, exceeded }

/// Optional caps for one task. Any cap left null is not enforced.
class CostBudget {
  const CostBudget({
    this.maxUsd,
    this.maxTokens,
    this.maxCalls,
    this.warnFraction = 0.8,
  });
  final double? maxUsd;
  final int? maxTokens;
  final int? maxCalls;

  /// Fraction of a cap at which the level becomes [BudgetLevel.warning].
  final double warnFraction;

  BudgetLevel level(
    CostReport report, {
    double projectedUsd = 0,
    int projectedTokens = 0,
  }) {
    var result = BudgetLevel.ok;
    void check(num used, num? cap) {
      if (cap == null || cap <= 0) return;
      if (used > cap) {
        result = BudgetLevel.exceeded;
      } else if (used >= cap * warnFraction && result == BudgetLevel.ok) {
        result = BudgetLevel.warning;
      }
    }

    check(report.estimatedUsd + projectedUsd, maxUsd);
    check(report.totalTokens + projectedTokens, maxTokens);
    check(report.calls, maxCalls);
    return result;
  }

  bool wouldExceed(
    CostReport report, {
    double projectedUsd = 0,
    int projectedTokens = 0,
  }) =>
      level(
        report,
        projectedUsd: projectedUsd,
        projectedTokens: projectedTokens,
      ) ==
      BudgetLevel.exceeded;
}

/// Persisted per-task cost summaries (local only), so the user can see
/// what the robot team has been spending across tasks and days.
/// Corrupt records are skipped, never crash the report.
class CostHistoryStore {
  CostHistoryStore(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'costHistory';
  static const _maxRecords = 200;

  List<Map<String, dynamic>> _records() {
    final out = <Map<String, dynamic>>[];
    for (final r in _prefs.getStringList(_key) ?? []) {
      try {
        final decoded = jsonDecode(r);
        if (decoded is Map) out.add(decoded.cast<String, dynamic>());
      } catch (_) {}
    }
    return out;
  }

  Future<void> record(String feature, CostReport report, {int? atMs}) async {
    final all = [
      ..._records(),
      {
        'feature': feature.length > 64 ? feature.substring(0, 64) : feature,
        'atMs': atMs ?? DateTime.now().millisecondsSinceEpoch,
        'calls': report.calls,
        'totalTokens': report.totalTokens,
        'latencyMs': report.latencyMs,
        'estimatedUsd': report.estimatedUsd,
      },
    ];
    final kept = all.length > _maxRecords
        ? all.sublist(all.length - _maxRecords)
        : all;
    await _prefs.setStringList(_key, [for (final e in kept) jsonEncode(e)]);
  }

  double _sumUsd(bool Function(int atMs) include) => _records()
      .where((r) => include((r['atMs'] as num?)?.toInt() ?? 0))
      .fold(
        0.0,
        (sum, r) => sum + ((r['estimatedUsd'] as num?)?.toDouble() ?? 0),
      );

  double get totalUsd => _sumUsd((_) => true);
  int get taskCount => _records().length;

  double usdOnDay(DateTime day) => _sumUsd((atMs) {
    final d = DateTime.fromMillisecondsSinceEpoch(atMs);
    return d.year == day.year && d.month == day.month && d.day == day.day;
  });

  /// Budget alert for a daily cap: warning from 80%, exceeded past 100%.
  BudgetLevel dailyAlert(double dailyMaxUsd, {DateTime? now}) {
    if (dailyMaxUsd <= 0) return BudgetLevel.ok;
    final spent = usdOnDay(now ?? DateTime.now());
    if (spent > dailyMaxUsd) return BudgetLevel.exceeded;
    if (spent >= dailyMaxUsd * 0.8) return BudgetLevel.warning;
    return BudgetLevel.ok;
  }
}
