import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/core/voice/sentence_splitter.dart';
import 'package:jarvinho/core/voice/voice_service.dart';

void main() {
  group('splitSentences', () {
    test('splits on full stops, questions and exclamations', () {
      expect(splitSentences('Hello world. How are you? Great!'), [
        'Hello world.',
        'How are you?',
        'Great!',
      ]);
      expect(
        splitSentences('O elevador chegou ao térreo. Agora falta o acabamento! Você viu?'),
        ['O elevador chegou ao térreo.', 'Agora falta o acabamento!', 'Você viu?'],
      );
    });

    test('keeps text without a terminator, drops empty and punctuation-only text', () {
      expect(splitSentences('Sem ponto final'), ['Sem ponto final']);
      expect(splitSentences(''), isEmpty);
      expect(splitSentences('  \n '), isEmpty);
      expect(splitSentences('...'), isEmpty);
      expect(splitSentences('---'), isEmpty);
    });

    test('does not split decimals, versions or thousands separators', () {
      expect(splitSentences('Pi is 3.14. Really.'), ['Pi is 3.14.', 'Really.']);
      expect(splitSentences('Version 0.4.0 is out. Nice.'), ['Version 0.4.0 is out.', 'Nice.']);
      expect(splitSentences('Custou 1.000 reais. Depois pagou.'), [
        'Custou 1.000 reais.',
        'Depois pagou.',
      ]);
    });

    test('does not split after titles or initials', () {
      expect(splitSentences('Dr. Silva e a Dra. Lee chegaram. Depois saíram.'), [
        'Dr. Silva e a Dra. Lee chegaram.',
        'Depois saíram.',
      ]);
      expect(splitSentences('Mr. Smith met Prof. Lee. They talked.'), [
        'Mr. Smith met Prof. Lee.',
        'They talked.',
      ]);
      expect(splitSentences('J. R. R. Tolkien wrote books. Many read them.'), [
        'J. R. R. Tolkien wrote books.',
        'Many read them.',
      ]);
    });

    test('abbreviations end a sentence only before a capital', () {
      expect(splitSentences('Use tools, etc. and so on. Done.'), [
        'Use tools, etc. and so on.',
        'Done.',
      ]);
      expect(splitSentences('Bring pens, paper, etc. Then start.'), [
        'Bring pens, paper, etc.',
        'Then start.',
      ]);
      expect(splitSentences('See Fig. 3 for details. It helps.'), [
        'See Fig. 3 for details.',
        'It helps.',
      ]);
      expect(splitSentences('Use a fruit, e.g. an apple. Or i.e. food.'), [
        'Use a fruit, e.g. an apple.',
        'Or i.e. food.',
      ]);
    });

    test('ellipsis and grouped terminators are one ending', () {
      expect(splitSentences('Wait... what happened? Nothing!'), [
        'Wait...',
        'what happened?',
        'Nothing!',
      ]);
      expect(splitSentences('Hmm… let me think. OK.'), ['Hmm…', 'let me think.', 'OK.']);
      expect(splitSentences('Really?! Yes!!'), ['Really?!', 'Yes!!']);
    });

    test('closing quotes and brackets stay with their sentence', () {
      expect(splitSentences('He said "Stop." Then he left.'), [
        'He said "Stop."',
        'Then he left.',
      ]);
      expect(splitSentences('(It works.) Next step.'), ['(It works.)', 'Next step.']);
    });

    test('does not split inside file names or domains', () {
      expect(splitSentences('Open main.dart and example.com today. Then run it.'), [
        'Open main.dart and example.com today.',
        'Then run it.',
      ]);
    });

    test('list numbers, bullet lines and headings', () {
      expect(splitSentences('Steps: 1. Do it. 2. Done.'), ['Steps: 1. Do it.', '2. Done.']);
      expect(splitSentences('- first item\n- second item\nDone.'), [
        'first item',
        'second item',
        'Done.',
      ]);
      expect(splitSentences('## Title\nBody text. More.'), ['Title', 'Body text.', 'More.']);
    });

    test('scripts without spaces after a full stop', () {
      expect(splitSentences('こんにちは。元気ですか？はい、元気です！'), [
        'こんにちは。',
        '元気ですか？',
        'はい、元気です！',
      ]);
      expect(splitSentences('你好。今天很好！明天见？'), ['你好。', '今天很好！', '明天见？']);
    });

    test('Spanish and French punctuation', () {
      expect(splitSentences('¿Cómo estás? Muy bien. ¡Gracias!'), [
        '¿Cómo estás?',
        'Muy bien.',
        '¡Gracias!',
      ]);
      expect(splitSentences('Bonjour ! Comment ça va ? Très bien.'), [
        'Bonjour !',
        'Comment ça va ?',
        'Très bien.',
      ]);
    });

    test('a long run-on is cut at a word boundary, losing nothing', () {
      final text = List.filled(200, 'word').join(' ');
      final chunks = splitSentences(text);
      expect(chunks.length, greaterThan(1));
      expect(chunks.every((c) => c.length <= 600), isTrue);
      expect(chunks.join(' '), text);
    });
  });

  group('SentenceSplitter', () {
    test('emits each sentence as soon as its end is known', () {
      final splitter = SentenceSplitter();
      expect(splitter.add('Hello wor'), isEmpty);
      expect(splitter.add('ld. How are'), ['Hello world.']);
      expect(splitter.add(' you? Gre'), ['How are you?']);
      expect(splitter.flush(), ['Gre']);
    });

    test('holds a trailing dot until the next piece decides it', () {
      final splitter = SentenceSplitter();
      expect(splitter.add('Pi is 3.'), isEmpty);
      expect(splitter.add('14 exactly. Done'), ['Pi is 3.14 exactly.']);
      expect(splitter.flush(), ['Done']);

      final titles = SentenceSplitter();
      expect(titles.add('Dr.'), isEmpty);
      expect(titles.add(' Silva chegou. Depois'), ['Dr. Silva chegou.']);
      expect(titles.flush(), ['Depois']);

      final ellipsis = SentenceSplitter();
      expect(ellipsis.add('Wait..'), isEmpty);
      expect(ellipsis.add('. What?'), ['Wait...']);
      expect(ellipsis.flush(), ['What?']);
    });
  });

  group('VoiceService.speak', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('flutter_tts');
    final calls = <MethodCall>[];

    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (call) async {
          calls.add(call);
          return call.method == 'getLanguages' ? ['en-US', 'pt-BR'] : 1;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });

    test('queues the reply sentence by sentence at the chosen speed', () async {
      await VoiceService().speak(
        'First sentence. Second one! Third?',
        'pt_BR',
        rate: SpeechSpeed.fast.rate,
      );
      final spoken = [for (final c in calls) if (c.method == 'speak') c.arguments];
      expect(spoken, ['First sentence.', 'Second one!', 'Third?']);
      expect(
        calls.singleWhere((c) => c.method == 'setSpeechRate').arguments,
        SpeechSpeed.fast.rate,
      );
      expect(calls.singleWhere((c) => c.method == 'setLanguage').arguments, 'pt-BR');
      // Queue mode on, and whatever was playing stopped before queueing.
      expect(calls.singleWhere((c) => c.method == 'setQueueMode').arguments, 1);
      final methods = [for (final c in calls) c.method];
      expect(methods.indexOf('stop'), lessThan(methods.indexOf('speak')));
    });

    test('says nothing for empty text, and stopSpeaking stops the queue', () async {
      final voice = VoiceService();
      await voice.speak('   ', 'en');
      expect(calls, isEmpty);
      await voice.stopSpeaking();
      expect([for (final c in calls) c.method], ['stop']);
    });
  });
}
