import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jarvinho/features/memory/memory_store.dart';
void main() {
  test('memory persists, searches, deletes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = MemoryStore(await SharedPreferences.getInstance());
    await store.add('Gosta de COBOL');
    expect(store.search('cobol'), hasLength(1));
    await store.remove('Gosta de COBOL');
    expect(store.all(), isEmpty);
  });
}
