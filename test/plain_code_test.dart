import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/chat/plain_code.dart';

void main() {
  test('detects pasted code, not ordinary questions', () {
    expect(looksLikeCode('void main() {\n  print("hi");\n}'), isTrue);
    expect(looksLikeCode('def soma(a, b):\n    return a + b\n\nprint(soma(1, 2))'), isTrue);
    expect(looksLikeCode('What does this code do in my project?'), isFalse);
    expect(looksLikeCode('short'), isFalse);
  });

  test('prompt fences the code, even with backticks inside', () {
    final out = plainCodePrompt((c) => 'ASK\n$c', 'const s = ```x```;');
    expect(out, contains('````\nconst s = ```x```;\n````'));
  });
}
