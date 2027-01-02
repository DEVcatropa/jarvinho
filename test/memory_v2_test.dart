import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jarvinho/features/memory/memory_store.dart';
void main() {
  test('relevance retrieval ranks overlap and confidence', () async {
    SharedPreferences.setMockInitialValues({});
    final store = MemoryStore(await SharedPreferences.getInstance());
    await store.add('Projeto jarvinho usa Flutter', category: MemoryCategory.project);
    await store.add('Gosta de café', category: MemoryCategory.preference);
    await store.add('Flutter testes com mock', category: MemoryCategory.technical, confidence: 0.5);
    final rel = store.relevant('Flutter no jarvinho');
    expect(rel.first.text, contains('jarvinho'));
    expect(store.relevant('café', category: MemoryCategory.project), isEmpty);
    expect(store.contextFor('café'), contains('café'));
  });
  test('contradiction on same subject replaces old, temporary auto-forgets', () async {
    SharedPreferences.setMockInitialValues({});
    final store = MemoryStore(await SharedPreferences.getInstance());
    await store.add('Cidade: São Paulo');
    expect(await store.addEntry(const MemoryEntry('Cidade: Campinas')), isTrue);
    expect(store.all(), ['Cidade: Campinas']);
    await store.add('lembrete rápido', ttl: const Duration(milliseconds: -1));
    expect(store.all(), isNot(contains('lembrete rápido')));
  });
  test('old plain notes migrate', () async {
    SharedPreferences.setMockInitialValues({'personalMemory': ['nota antiga']});
    final store = MemoryStore(await SharedPreferences.getInstance());
    expect(store.all(), ['nota antiga']);
    await store.add('nova');
    expect(store.all(), containsAll(['nota antiga', 'nova']));
  });
}
