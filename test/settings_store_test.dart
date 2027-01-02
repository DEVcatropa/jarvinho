import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/core/voice/voice_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('defaults to demo mode, so the app works without a key', () async {
    final s = SettingsStore(await SharedPreferences.getInstance()).load();
    expect(s.provider, ProviderKind.demo);
    expect(s.allowLanHttp, isFalse);
    expect(AppSettings.defaultModelFor(ProviderKind.anthropic), 'claude-sonnet-5-5');
    expect(AppSettings.defaultModelFor(ProviderKind.gemini), 'gemini-3.8-flash');
    expect(s.localeCode, isNull);
  });

  test('round-trips settings', () async {
    final store = SettingsStore(await SharedPreferences.getInstance());
    await store.save(
      const AppSettings(
        provider: ProviderKind.ollama,
        model: 'qwen2.5-coder',
        ollamaUrl: 'http://192.168.0.2:11434',
        compatibleUrl: 'https://api.groq.com/openai/v1',
        allowLanHttp: true,
        localeCode: 'ja',
        repos: ['DEVcatropa/jarvinho'],
      ),
    );
    final s = store.load();
    expect(s.provider, ProviderKind.ollama);
    expect(s.model, 'qwen2.5-coder');
    expect(s.ollamaUrl, 'http://192.168.0.2:11434');
    expect(s.compatibleUrl, 'https://api.groq.com/openai/v1');
    expect(s.allowLanHttp, isTrue);
    expect(userServerAllowed(s), isTrue);
    expect(userServerAllowed(s.copyWith(allowLanHttp: false)), isFalse);
    expect(s.localeCode, 'ja');
    expect(s.repos, ['DEVcatropa/jarvinho']);
    await store.save(s.copyWith(localeCode: () => null));
    expect(store.load().localeCode, isNull);
  });

  test('keys go only to secure storage, never to preferences', () async {
    final prefs = await SharedPreferences.getInstance();
    final store = SettingsStore(prefs);
    await store.save(const AppSettings());
    await store.writeSecret(Secret.anthropicKey, 'sk-ant-secret');
    expect(await store.readSecret(Secret.anthropicKey), 'sk-ant-secret');
    for (final k in prefs.getKeys()) {
      expect('${prefs.get(k)}', isNot(contains('sk-ant-secret')));
    }
    await store.writeSecret(Secret.anthropicKey, '');
    expect(await store.readSecret(Secret.anthropicKey), isNull);
  });

  test('ignores tampered repo entries', () async {
    SharedPreferences.setMockInitialValues({
      'repos': ['ok/repo', '../../etc', 'a/b/c'],
      'provider': 'nonsense',
    });
    final s = SettingsStore(await SharedPreferences.getInstance()).load();
    expect(s.repos, ['ok/repo']);
    expect(s.provider, ProviderKind.demo);
  });

  test('speech speed defaults to normal and round-trips', () async {
    final store = SettingsStore(await SharedPreferences.getInstance());
    expect(store.load().speechSpeed, SpeechSpeed.normal);
    expect(SpeechSpeed.normal.rate, 0.5);
    expect(SpeechSpeed.slow.rate, lessThan(SpeechSpeed.normal.rate));
    expect(SpeechSpeed.fast.rate, greaterThan(SpeechSpeed.normal.rate));
    await store.save(const AppSettings(speechSpeed: SpeechSpeed.fast));
    // A fresh store over the same preferences, as after a restart.
    final reopened = SettingsStore(await SharedPreferences.getInstance());
    expect(reopened.load().speechSpeed, SpeechSpeed.fast);
    await store.save(store.load().copyWith(speechSpeed: SpeechSpeed.slow));
    expect(store.load().speechSpeed, SpeechSpeed.slow);
  });

  test('ignores a tampered speech speed', () async {
    SharedPreferences.setMockInitialValues({'speechSpeed': 'turbo'});
    final s = SettingsStore(await SharedPreferences.getInstance()).load();
    expect(s.speechSpeed, SpeechSpeed.normal);
  });

  test('voice locale matching', () {
    const available = ['en-US', 'pt-PT', 'pt-BR', 'ja-JP', 'zh-CN'];
    expect(pickLocale(available, 'pt_BR'), 'pt-BR');
    expect(pickLocale(available, 'ja'), 'ja-JP');
    expect(pickLocale(available, 'zh'), 'zh-CN');
    expect(pickLocale(['pt_PT'], 'pt_BR'), 'pt_PT');
    expect(pickLocale(available, 'de'), isNull);
  });
}
