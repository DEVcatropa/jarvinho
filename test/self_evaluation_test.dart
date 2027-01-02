import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jarvinho/features/evaluation/self_evaluation.dart';
void main() {
  test('metrics aggregate verified rate, attempts, rating', () async {
    SharedPreferences.setMockInitialValues({});
    final eval = SelfEvaluation(await SharedPreferences.getInstance());
    await eval.record(const EvaluationRecord(feature: 'orchestrator', verified: true, attempts: 2, userRating: 1));
    await eval.record(const EvaluationRecord(feature: 'orchestrator', verified: false, userRating: 0));
    final m = eval.metrics('orchestrator');
    expect(m.runs, 2); expect(m.verifiedRate, 0.5); expect(m.avgRating, 0.5);
  });
  test('regression detected when recent verified rate collapses', () async {
    SharedPreferences.setMockInitialValues({});
    final eval = SelfEvaluation(await SharedPreferences.getInstance());
    for (var i = 0; i < 10; i++) {
      await eval.record(const EvaluationRecord(feature: 'chat', verified: true));
    }
    expect(eval.hasRegression('chat'), isFalse);
    for (var i = 0; i < 10; i++) {
      await eval.record(const EvaluationRecord(feature: 'chat', verified: false));
    }
    expect(eval.hasRegression('chat'), isTrue);
    expect(eval.regressions(), ['chat']);
  });
}
