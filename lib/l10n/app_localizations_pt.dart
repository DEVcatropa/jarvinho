// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Jarvinho';

  @override
  String get navChat => 'Conversa';

  @override
  String get navGithub => 'GitHub';

  @override
  String get navSettings => 'Configurações';

  @override
  String get chatHint => 'Digite uma mensagem…';

  @override
  String get chatEmpty =>
      'Pergunte sobre o seu código, os seus builds ou os seus pull requests.';

  @override
  String get send => 'Enviar';

  @override
  String get listen => 'Falar';

  @override
  String get stopListening => 'Parar de ouvir';

  @override
  String get speakReplies => 'Ler as respostas em voz alta';

  @override
  String get voiceUnavailable =>
      'A entrada por voz não está disponível neste aparelho.';

  @override
  String get thinking => 'Pensando…';

  @override
  String errorMessage(String message) {
    return 'Erro: $message';
  }

  @override
  String get noProviderConfigured =>
      'Configure um provedor de IA nas Configurações primeiro.';

  @override
  String get settingsProvider => 'Provedor de IA';

  @override
  String get settingsModel => 'Modelo';

  @override
  String get settingsApiKey => 'Chave de API';

  @override
  String get settingsApiKeyHint => 'Fica só neste aparelho';

  @override
  String get settingsOllamaUrl => 'Endereço do Ollama';

  @override
  String get settingsOllamaUrlHint => 'Por exemplo http://192.168.0.10:11434';

  @override
  String get settingsGithubToken => 'Token do GitHub (somente leitura)';

  @override
  String get settingsRepos => 'Repositórios';

  @override
  String get settingsReposHint => 'dono/repo, separados por vírgula';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSystem => 'Padrão do sistema';

  @override
  String get settingsMoreLanguages => 'Mais idiomas…';

  @override
  String get settingsSave => 'Salvar';

  @override
  String get settingsSaved => 'Configurações salvas.';

  @override
  String get invalidUrl =>
      'Use HTTPS. HTTP simples só funciona para um endereço da rede local, com a opção de Wi-Fi ligada.';

  @override
  String invalidRepo(String repo) {
    return 'Repositório inválido: $repo';
  }

  @override
  String get langPackDownloading => 'Baixando o pacote de idioma…';

  @override
  String langPackFailed(String locale) {
    return 'Não foi possível carregar o pacote de idioma $locale. Usando inglês.';
  }

  @override
  String langPackInstalled(String name) {
    return 'Pacote de idioma instalado: $name';
  }

  @override
  String get langPackPrompt => 'Escolha um idioma para baixar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get githubNoRepos =>
      'Adicione repositórios nas Configurações para vê-los aqui.';

  @override
  String get githubRefresh => 'Atualizar';

  @override
  String githubOpenPrs(int count) {
    return 'Pull requests abertos: $count';
  }

  @override
  String get githubNoPrs => 'Nenhum pull request aberto.';

  @override
  String githubLastRun(String status) {
    return 'Último build: $status';
  }

  @override
  String get githubNoRuns => 'Nenhum build ainda.';

  @override
  String get githubSummarize => 'Resumir com IA';

  @override
  String get runSuccess => 'passou';

  @override
  String get runFailure => 'falhou';

  @override
  String get runInProgress => 'rodando';

  @override
  String get runCancelled => 'cancelado';

  @override
  String get privacyTagline =>
      'Somente leitura. Suas chaves ficam no seu aparelho. Sem servidor.';

  @override
  String get demoReply =>
      'Modo demonstração: esta é uma resposta de exemplo. Abra as Configurações e escolha uma IA (Claude, OpenAI, um servidor compatível ou Ollama) para receber respostas de verdade.';

  @override
  String get providerDemo => 'Demonstração (sem chave)';

  @override
  String get providerCompatible =>
      'Compatível com OpenAI (OpenRouter, LM Studio, Groq…)';

  @override
  String get settingsBaseUrl => 'Endereço do servidor (URL base)';

  @override
  String get settingsBaseUrlHint => 'Por exemplo https://openrouter.ai/api/v1';

  @override
  String get settingsAllowLanHttp =>
      'Permitir conexão sem criptografia na minha rede Wi-Fi';

  @override
  String get settingsAllowLanHttpHint =>
      'Só para endereços locais como 192.168.x.x ou 10.x.x.x';

  @override
  String get settingsTestConnection => 'Testar conexão';

  @override
  String get connectionOk => 'A conexão funciona.';
}

/// The translations for Portuguese, as used in Brazil (`pt_BR`).
class AppLocalizationsPtBr extends AppLocalizationsPt {
  AppLocalizationsPtBr() : super('pt_BR');
}
