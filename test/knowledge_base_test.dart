import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/knowledge/knowledge_base.dart';

void main() {
  final raw = File('assets/knowledge/security.json').readAsStringSync();
  List<KnowledgeSection> ask(String q) => searchKnowledge((raw, searchTerms(q)));

  // Question -> what one of the excerpts must come from.
  const expected = {
    'Como guardar a senha dos usuários no banco?': 'Password Storage',
    'Como guardar a senha dos usuários?': 'Password Storage',
    'Quando preciso avisar a ANPD de um incidente?': 'LGPD',
    'How do I prevent SQL injection?': 'SQL Injection',
    'O que a LGPD manda fazer quando há vazamento de dados?': 'LGPD',
    'Fui invadido, o que eu faço?': '800-61r3',
    'Como configurar um firewall?': '800-41r1',
    'Como fazer uma análise de risco?': '800-30r1',
    'Como funciona a perícia digital?': '800-86',
    'Como fazer um teste de invasão?': '800-115',
    'O que é zero trust?': '800-207',
    'Como apagar dados de um HD antes do descarte?': '800-88r2',
    'Como proteger meu Wi-Fi?': '800-153',
    '¿Cómo guardar una contraseña?': 'Password',
    'Como me defender de um cavalo de Troia?': '800-83r1',
    'O que é spyware?': '800-114r1',
    'O que é um keylogger?': 'Keylogging',
    'Como evitar ataque de força bruta?': 'Weak Lock Out Mechanism',
    'Recebi um link falso do banco no WhatsApp': 'Phishing',
    'Clonaram meu WhatsApp, o que faço?': 'Multifactor Authentication',
    'Como me proteger de ransomware?': '800-83r1',
    'Como ser um hacker ético?': 'Hacker ético',
    'Quais são os pontos fracos do meu sistema?': 'Hacker ético',
    'How do I test my API for broken authorization security?': 'API',
  };
  expected.forEach((question, source) {
    test(question, () {
      final found = ask(question);
      expect(found.map((s) => '${s.source} ${s.title}').join(' | '), contains(source));
    });
  });

  test('reads the base bundled with the app', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await securityKnowledgeFor('Como configurar um firewall?'), contains('800-41r1'));
    expect(await securityKnowledgeFor('Did my build pass?'), '');
  });

  test('other questions get nothing', () {
    for (final q in ['Did my build pass?', 'Que horas são?', 'Como centralizar uma div?', 'Resuma o último PR']) {
      expect(searchTerms(q), isEmpty, reason: q);
    }
    expect(knowledgePrompt(const []), '');
  });

  test('the prompt carries the excerpts and where they come from', () {
    final found = ask('O que diz o artigo 48 da LGPD sobre incidente?');
    final prompt = knowledgePrompt(found);
    expect(found, hasLength(4));
    expect(prompt, contains('Lei 13.709/2018'));
    expect(prompt, contains('https://www.planalto.gov.br/'));
    expect(prompt.length, lessThan(12000));
  });
}
