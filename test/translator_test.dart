import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/features/translator/translator.dart';
void main() => test('prompt', () => expect(translatePrompt('oi', 'pt', 'en'), contains('oi')));
