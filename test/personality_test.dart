import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/core/voice/voice_service.dart';
void main() {
  test('default personality sarcastic', () =>
      expect(const AppSettings().personality, Personality.sarcastic));
  test('speech cleanup strips markdown and code', () {
    expect(cleanForSpeech('**Oi** `x` ```dart code``` [link](http://a)'),
        isNot(contains('*')));
    expect(cleanForSpeech('```code```'), contains('omitido'));
  });
}
