import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/core/llm/anthropic_provider.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/llm/ollama_provider.dart';
import 'package:jarvinho/core/llm/gemini_provider.dart';
import 'package:jarvinho/core/llm/openai_provider.dart';
import 'package:jarvinho/core/llm/demo_provider.dart';
import 'package:jarvinho/core/llm/deepseek_provider.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/core/net/host_allowlist.dart';

const msgs = [ChatMessage('user', 'hi')];

void main() {
  group('AnthropicProvider', () {
    test('sends a Messages API request and joins text blocks', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({
            'content': [
              {'type': 'text', 'text': 'Hello'},
              {'type': 'text', 'text': ' there'},
            ],
          }),
          200,
        );
      });
      final p = AnthropicProvider(apiKey: 'sk-ant-secret', model: 'claude-sonnet-5-5', client: client);
      expect(await p.complete(msgs, system: 'be brief'), 'Hello there');
      expect(sent.url.toString(), 'https://api.anthropic.com/v1/messages');
      expect(sent.headers['x-api-key'], 'sk-ant-secret');
      expect(sent.headers['anthropic-version'], '2023-06-01');
      final body = jsonDecode(sent.body);
      expect(body['model'], 'claude-sonnet-5-5');
      expect(body['system'], 'be brief');
      expect(body['max_tokens'], isPositive);
      expect(body['messages'], [
        {'role': 'user', 'content': 'hi'},
      ]);
    });

    test('API errors never leak the key', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {'type': 'authentication_error', 'message': 'invalid x-api-key'},
          }),
          401,
        ),
      );
      final p = AnthropicProvider(apiKey: 'sk-ant-secret', model: 'm', client: client);
      await expectLater(
        p.complete(msgs),
        throwsA(
          isA<LlmException>()
              .having((e) => e.message, 'message', contains('401'))
              .having((e) => e.toString(), 'text', isNot(contains('sk-ant-secret'))),
        ),
      );
    });

    test('network failures become LlmException without the key', () async {
      final client = MockClient((_) async => throw http.ClientException('boom sk-ant-secret'));
      final p = AnthropicProvider(apiKey: 'sk-ant-secret', model: 'm', client: client);
      await expectLater(
        p.complete(msgs),
        throwsA(isA<LlmException>().having((e) => e.message, 'message', isNot(contains('secret')))),
      );
    });
  });

  group('OpenAiProvider', () {
    test('sends chat completions with system message first', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'role': 'assistant', 'content': 'Oi'},
              },
            ],
          }),
          200,
        );
      });
      final p = OpenAiProvider(apiKey: 'sk-secret', model: 'gpt-5-mini', client: client);
      expect(await p.complete(msgs, system: 'sys'), 'Oi');
      expect(sent.url.toString(), 'https://api.openai.com/v1/chat/completions');
      expect(sent.headers['authorization'], 'Bearer sk-secret');
      final body = jsonDecode(sent.body);
      expect(body['messages'][0], {'role': 'system', 'content': 'sys'});
      expect(body['messages'][1], {'role': 'user', 'content': 'hi'});
    });

    test('joins an answer split into text parts', () async {
      final client = MockClient(
        (_) async => http.Response(
          '{"choices": [{"message": {"content": [{"type": "text", "text": "Hel"}, {"type": "text", "text": "lo"}]}}]}',
          200,
        ),
      );
      final p = OpenAiProvider(apiKey: 'k', model: 'm', client: client);
      expect(await p.complete(msgs), 'Hello');
    });

    test('malformed response is an LlmException', () async {
      final client = MockClient((_) async => http.Response('{"choices": []}', 200));
      final p = OpenAiProvider(apiKey: 'k', model: 'm', client: client);
      await expectLater(p.complete(msgs), throwsA(isA<LlmException>()));
    });
  });

  group('GeminiProvider', () {
    test('sends generateContent with the key in a header and maps roles', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'role': 'model',
                  'parts': [
                    {'text': 'Hello'},
                    {'text': ' there'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });
      final p = GeminiProvider(apiKey: 'AIza-secret', model: 'gemini-3.8-flash', client: client);
      expect(
        await p.complete(const [ChatMessage('user', 'hi'), ChatMessage('assistant', 'ok')], system: 'be brief'),
        'Hello there',
      );
      expect(
        sent.url.toString(),
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent',
      );
      expect(sent.headers['x-goog-api-key'], 'AIza-secret');
      expect(sent.url.toString(), isNot(contains('AIza-secret')));
      final body = jsonDecode(sent.body);
      expect(body['systemInstruction'], {
        'parts': [
          {'text': 'be brief'},
        ],
      });
      expect(body['contents'], [
        {
          'role': 'user',
          'parts': [
            {'text': 'hi'},
          ],
        },
        {
          'role': 'model',
          'parts': [
            {'text': 'ok'},
          ],
        },
      ]);
    });

    test('API errors never leak the key', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'error': {'code': 400, 'message': 'API key not valid', 'status': 'INVALID_ARGUMENT'},
          }),
          400,
        ),
      );
      final p = GeminiProvider(apiKey: 'AIza-secret', model: 'm', client: client);
      await expectLater(
        p.complete(msgs),
        throwsA(
          isA<LlmException>()
              .having((e) => e.message, 'message', contains('400'))
              .having((e) => e.toString(), 'text', isNot(contains('AIza-secret'))),
        ),
      );
    });

    test('malformed response is an LlmException', () async {
      final client = MockClient((_) async => http.Response('{"candidates": []}', 200));
      final p = GeminiProvider(apiKey: 'k', model: 'm', client: client);
      await expectLater(p.complete(msgs), throwsA(isA<LlmException>()));
    });
  });

  group('OllamaProvider', () {
    test('posts to /api/chat without streaming', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({
            'message': {'role': 'assistant', 'content': 'local!'},
          }),
          200,
        );
      });
      final p = OllamaProvider(baseUrl: 'http://192.168.0.10:11434/', model: 'llama3.2', client: client);
      expect(await p.complete(msgs), 'local!');
      expect(sent.url.toString(), 'http://192.168.0.10:11434/api/chat');
      expect(jsonDecode(sent.body)['stream'], false);
    });
  });

  test('OpenAI-compatible server uses its own base URL, key optional', () async {
    late http.Request sent;
    final client = MockClient((req) async {
      sent = req;
      return http.Response(
        jsonEncode({
          'choices': [
            {
              'message': {'content': 'ok'},
            },
          ],
        }),
        200,
      );
    });
    final p = OpenAiProvider(
      apiKey: '',
      model: 'qwen',
      baseUrl: 'http://192.168.0.7:1234/v1/',
      client: client,
    );
    expect(await p.complete(msgs), 'ok');
    expect(sent.url.toString(), 'http://192.168.0.7:1234/v1/chat/completions');
    expect(sent.headers.containsKey('authorization'), isFalse);
  });

  test('demo mode answers without any key or network', () async {
    expect(await DemoProvider('canned').complete(msgs), 'canned');
  });

  group('host allowlist', () {
    test('user URLs: HTTPS anywhere, HTTP only on LAN with the opt-in', () {
      for (final ok in ['https://openrouter.ai/api/v1', 'https://ollama.example.com']) {
        expect(isAllowedUserUrl(ok, allowLanHttp: false), isTrue, reason: ok);
      }
      for (final lan in [
        'http://localhost:11434',
        'http://127.0.0.1:11434',
        'http://10.0.0.5:11434',
        'http://172.20.1.1:11434',
        'http://192.168.1.50:11434',
      ]) {
        expect(isAllowedUserUrl(lan, allowLanHttp: true), isTrue, reason: lan);
        expect(isAllowedUserUrl(lan, allowLanHttp: false), isFalse, reason: '$lan without opt-in');
      }
      for (final bad in [
        'http://8.8.8.8:11434',
        'http://172.32.0.1',
        'http://example.com',
        'http://192.168.1.50.evil.com',
        'http://mypc.local:11434',
        'ftp://192.168.0.1',
        'https://user:pass@host.com',
        'not a url',
        '',
      ]) {
        expect(isAllowedUserUrl(bad, allowLanHttp: true), isFalse, reason: bad);
      }
    });

    test('requests: fixed hosts over HTTPS, or exactly the user server', () {
      bool ok(String url, [List<String> user = const []]) =>
          isAllowedRequest(Uri.parse(url), user, allowLanHttp: true);
      expect(ok('https://api.anthropic.com/v1/messages'), isTrue);
      expect(ok('https://api.github.com/repos/a/b/pulls'), isTrue);
      expect(
        ok('https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent'),
        isTrue,
      );
      expect(ok('http://api.anthropic.com/v1/messages'), isFalse); // no plain HTTP
      expect(ok('https://evil.example/steal'), isFalse);
      expect(ok('https://api.anthropic.com.evil.example/'), isFalse);
      const ollama = ['http://192.168.0.10:11434'];
      expect(ok('http://192.168.0.10:11434/api/chat', ollama), isTrue);
      expect(ok('http://192.168.0.10:22/', ollama), isFalse); // other port
      expect(ok('http://192.168.0.11:11434/', ollama), isFalse); // other host
      expect(isAllowedRequest(Uri.parse('http://192.168.0.10:11434/'), ollama, allowLanHttp: false), isFalse);
    });

    test('AllowlistClient blocks before anything is sent', () async {
      var sent = 0;
      final inner = MockClient((_) async {
        sent++;
        return http.Response('{}', 200);
      });
      final c = AllowlistClient(() => ['https://openrouter.ai/api/v1'], () => false, inner);
      await expectLater(c.get(Uri.parse('https://evil.example/')), throwsA(isA<http.ClientException>()));
      expect(sent, 0);
      await c.get(Uri.parse('https://openrouter.ai/api/v1/models'));
      expect(sent, 1);
      // Through a provider, the block becomes a readable LlmException.
      final p = OpenAiProvider(apiKey: 'k', model: 'm', baseUrl: 'https://evil.example/v1', client: c);
      await expectLater(
        p.complete(msgs),
        throwsA(isA<LlmException>().having((e) => e.message, 'message', contains('not an allowed host'))),
      );
    });
  });

  group('DeepSeekProvider', () {
    test('posts to api.deepseek.com with deepseek-chat by default', () async {
      late http.Request sent;
      final client = MockClient((req) async {
        sent = req;
        return http.Response(jsonEncode({'choices': [{'message': {'content': 'Ola'}}]}), 200);
      });
      final p = DeepSeekProvider(apiKey: 'sk-ds', client: client);
      expect(await p.complete(msgs), 'Ola');
      expect(sent.url.toString(), 'https://api.deepseek.com/chat/completions');
      expect(sent.headers['authorization'], 'Bearer sk-ds');
      expect(jsonDecode(sent.body)['model'], 'deepseek-chat');
      expect(DeepSeekProvider.defaultModel, 'deepseek-chat');
      expect(AppSettings.defaultModelFor(ProviderKind.deepseek), 'deepseek-chat');
      expect(AppSettings.modelsFor(ProviderKind.deepseek), contains('deepseek-chat'));
      expect(fixedHosts, contains('api.deepseek.com'));
    });
  });
}
