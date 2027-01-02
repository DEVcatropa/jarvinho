import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/calculator/calculator.dart';
void main() {
  test('arithmetic', () {
    expect(calculate('2+3*4'), 14);
    expect(calculate('(2+3)*4'), 20);
    expect(calculate('50% de 200'.replaceAll(' de ', '*')), 100);
  });
}
