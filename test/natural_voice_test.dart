import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/voice/voice_service.dart';
void main() {
  test('neural female pt-BR voice ranks first', () {
    final best = pickVoice([
      {'name': 'pt-BR compact robot', 'locale': 'pt-BR'},
      {'name': 'Luciana enhanced neural', 'locale': 'pt-BR'},
      {'name': 'Maria', 'locale': 'pt-PT'},
    ], 'pt_BR');
    expect(best!['name'], contains('Luciana'));
  });
  test('empty voices null', () => expect(pickVoice([], 'pt_BR'), isNull));
}
