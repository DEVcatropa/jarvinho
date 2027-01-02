import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/languages/language_detector.dart';
void main() {
  test('detects cobol python java js sql jcl', () {
    expect(detectLanguage('IDENTIFICATION DIVISION. PROCEDURE DIVISION.'), 'COBOL');
    expect(detectLanguage('def f(x):\n return x'), 'Python');
    expect(detectLanguage('public static void main(String[] a){}'), 'Java');
    expect(detectLanguage('console.log(1)'), 'JavaScript/TypeScript');
    expect(detectLanguage('SELECT * FROM contas'), 'SQL');
    expect(detectLanguage('//JOB1 JOB CLASS=A'), 'JCL');
  });
}
