import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/update/update_check.dart';
void main() => test('versions', () {
  expect(compareVersions('v0.5.0', '0.4.0'), greaterThan(0));
  expect(compareVersions('0.4.0', 'v0.4.0'), 0);
});
