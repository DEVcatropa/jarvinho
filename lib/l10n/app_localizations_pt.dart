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
  String get copyAnswer => 'Copiar resposta';

  @override
  String get answerCopied => 'Copiado';

  @override
  String get copyAnswerFailed => 'Não foi possível copiar a resposta';

  @override
  String get clearHistory => 'Apagar histórico';

  @override
  String get clearHistoryConfirm =>
      'Apagar todas as mensagens salvas neste aparelho? Não dá para desfazer.';

  @override
  String get historyCleared => 'Histórico apagado.';

  @override
  String get regenerateAnswer => 'Gerar resposta novamente';

  @override
  String get explainError => 'Explicar erro';

  @override
  String get explainErrorDetected => 'Isso parece um erro.';

  @override
  String explainErrorAsk(String error) {
    return 'Explique este erro com palavras simples: o que causou, onde olhar primeiro e como corrigir, com um exemplo curto se ajudar. Não repita valores privados dele.\n\n$error';
  }

  @override
  String get settingsSpeechSpeed => 'Velocidade da voz';

  @override
  String get speechSpeedSlow => 'Lenta';

  @override
  String get speechSpeedNormal => 'Normal';

  @override
  String get speechSpeedFast => 'Rápida';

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

  @override
  String get securityCheck => 'Teste de segurança';

  @override
  String get checkSite => 'Site';

  @override
  String get checkSystem => 'Sistema ou aplicativo';

  @override
  String get checkComputer => 'Computador';

  @override
  String get checkPhone => 'Celular';

  @override
  String get checkSiteHint => 'exemplo.com.br';

  @override
  String get checkSiteInvalid =>
      'Digite o endereço de um site público, como exemplo.com.br.';

  @override
  String get checkPermission =>
      'É meu, ou tenho autorização por escrito para testar';

  @override
  String get checkSiteNote =>
      'O endereço vai para o HTTP Observatory, serviço gratuito da Mozilla, que lê só o que o site mostra a todos e não ataca nada.';

  @override
  String get checkDeviceNote =>
      'O Jarvinho não consegue varrer o aparelho sozinho. Ele faz perguntas e aponta os pontos fracos. Nunca digite senhas nem chaves.';

  @override
  String get checkStart => 'Começar';

  @override
  String checkSiteAsk(String host) {
    return 'Teste de segurança do site $host. Explique cada ponto fraco com palavras simples, do mais grave ao menos grave, e como corrigir.';
  }

  @override
  String checkDeviceAsk(String target) {
    return 'Teste de segurança: $target. É meu ou tenho autorização. Faça uma pergunta curta por vez, no máximo oito, nunca sobre senhas ou chaves. Depois liste os pontos fracos, do mais grave ao menos grave, e como corrigir cada um.';
  }

  @override
  String checkResult(String host, String grade, int passed, int total) {
    return '$host: nota $grade, $passed de $total verificações passaram.';
  }

  @override
  String get checkFailed =>
      'Não consegui verificar este site. Confira se o endereço está certo e se o site está no ar, e tente de novo em um minuto.';

  @override
  String get githubSummarizePr => 'Resumir este pull request';

  @override
  String githubPrSummaryTitle(String repo, int number) {
    return 'Resumo de $repo #$number';
  }

  @override
  String voiceCommandPullRequest(int number) {
    return 'Abrindo o GitHub: pull request #$number.';
  }

  @override
  String get buildFailedTitle => 'Build falhou';

  @override
  String buildFailedCount(int count) {
    return '$count repositório(s) acompanhado(s) com build falhando. Toque em um para ouvir o motivo.';
  }

  @override
  String get navInterview => 'Entrevista';

  @override
  String get interviewIntro =>
      'Treine para uma entrevista técnica: escolha um tema e um nível, responda a cada pergunta digitando ou falando e receba uma correção e uma nota.';

  @override
  String get interviewTopic => 'Tema';

  @override
  String get interviewTopicHint => 'Ou digite o seu próprio tema';

  @override
  String get interviewLevel => 'Nível';

  @override
  String get interviewLevelBeginner => 'Iniciante';

  @override
  String get interviewLevelIntermediate => 'Intermediário';

  @override
  String get interviewLevelAdvanced => 'Avançado';

  @override
  String get interviewTopicFlutter => 'Dart e Flutter';

  @override
  String get interviewTopicAlgorithms => 'Algoritmos';

  @override
  String get interviewTopicDatabases => 'Banco de dados';

  @override
  String get interviewTopicSystemDesign => 'Design de sistemas';

  @override
  String get interviewTopicWeb => 'Desenvolvimento web';

  @override
  String get interviewTopicMobile => 'Desenvolvimento mobile';

  @override
  String interviewQuestion(int count) {
    return 'Pergunta $count';
  }

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) {
    return '$files arquivos alterados, +$additions −$deletions linhas';
  }

  @override
  String get interviewAnswerHint => 'Digite a sua resposta…';

  @override
  String get interviewSubmitAnswer => 'Enviar resposta';

  @override
  String get interviewYourAnswer => 'Sua resposta';

  @override
  String get interviewFeedback => 'Correção';

  @override
  String interviewScore(int score) {
    return 'Nota: $score/10';
  }

  @override
  String get githubPrNeedsToken =>
      'Não consegui ler este pull request. Se o repositório for privado, adicione um token do GitHub nas Configurações.';

  @override
  String get githubPrRateLimited =>
      'O GitHub pediu para esperar um pouco. Aguarde um minuto e tente de novo.';

  @override
  String get githubPrSummaryFailed =>
      'Não consegui resumir este pull request. Confira sua conexão e tente de novo.';

  @override
  String get compareModels => 'Comparar modelos';

  @override
  String get compareHint =>
      'Cada IA recebe só esta pergunta, sem o histórico da conversa.';

  @override
  String get compareQuestion => 'Pergunta';

  @override
  String get compareAsk => 'Perguntar a todas';

  @override
  String get compareUseAnswer => 'Usar esta resposta';

  @override
  String get compareOnlyOne =>
      'Só uma IA está configurada. Adicione outra em Configurações para comparar as respostas.';

  @override
  String get compareFailed => 'Esta IA não respondeu.';

  @override
  String get promptLibrary => 'Biblioteca de prompts';

  @override
  String get promptLibraryDev => 'Desenvolvimento';

  @override
  String get promptLibrarySecurity => 'Segurança';

  @override
  String get promptLibraryMine => 'Meus prompts';

  @override
  String get promptAdd => 'Adicionar prompt';

  @override
  String get promptName => 'Nome';

  @override
  String get promptText => 'Texto do prompt';

  @override
  String get promptSave => 'Salvar';

  @override
  String get promptDelete => 'Excluir prompt';

  @override
  String get promptLibrarySecurityNote =>
      'Os prompts de segurança funcionam com a base de conhecimento de segurança offline do app.';

  @override
  String get buildExplain => 'Por que falhou?';

  @override
  String get buildAllPassing => 'Todos os builds acompanhados estão passando.';

  @override
  String get interviewNextQuestion => 'Próxima pergunta';

  @override
  String get interviewEnd => 'Encerrar e resumir';

  @override
  String get interviewSummary => 'Resumo';

  @override
  String interviewAverageScore(String score) {
    return 'Nota média: $score/10';
  }

  @override
  String interviewAnsweredCount(int count) {
    return 'Perguntas respondidas: $count';
  }

  @override
  String get interviewNewPractice => 'Novo treino';

  @override
  String get cameraCode => 'Fotografar código';

  @override
  String get cameraCodeAsk =>
      'Leia o código desta foto, transcreva, explique o que faz e aponte bugs ou melhorias.';

  @override
  String get orchestrator => 'Equipe de robôs';

  @override
  String get orchestratorHint =>
      'O coordenador planeja, o especialista executa, o verificador confere. A melhor IA para a tarefa é escolhida automaticamente.';

  @override
  String get orchestratorTask => 'Descreva a tarefa';

  @override
  String get orchestratorRun => 'Orquestrar';

  @override
  String get roleCoordinator => 'Coordenador';

  @override
  String get roleSpecialist => 'Especialista';

  @override
  String get roleVerifier => 'Verificador';

  @override
  String get voiceCommandBuilds => 'Abrindo o GitHub para verificar os builds.';

  @override
  String get voiceCommandNothingToRegenerate =>
      'Ainda não há resposta para gerar novamente.';

  @override
  String get voiceCommandExplainErrorNeedText =>
      'Cole o erro primeiro e depois diga \"explica esse erro\" de novo.';

  @override
  String voiceCommandPromptLoaded(String name) {
    return 'Prompt \"$name\" carregado. Complete e envie.';
  }

  @override
  String voiceCommandPromptNotFound(String name) {
    return 'Nenhum prompt chamado \"$name\" foi encontrado. Abra a biblioteca de prompts para ver os nomes.';
  }

  @override
  String get navLab => 'Laboratório de Defesa';

  @override
  String get labIntro =>
      'Um canto de treino defensivo: aprenda como padrões comuns de vulnerabilidade funcionam e como a correção os impede. Só uso autorizado, só dados sintéticos, e nada aqui executa payload.';

  @override
  String get labAupTitle => 'Uso aceitável';

  @override
  String get labAupBody =>
      'Usarei este laboratório só para aprender defesa, só com os dados sintéticos fornecidos, e nunca contra sistemas que não são meus ou que não tenho permissão escrita para testar. Entendo que as ações no laboratório são registradas na lista de auditoria abaixo.';

  @override
  String get labAupAccept => 'Eu aceito';

  @override
  String labAupAccepted(String date) {
    return 'Aceito em $date. Guardado neste aparelho.';
  }

  @override
  String get labLocked =>
      'Aceite a política de uso aceitável acima para desbloquear o laboratório.';

  @override
  String get labSyntheticTitle => 'Só dados sintéticos';

  @override
  String get labSyntheticBody =>
      'Cada registro abaixo foi inventado neste aparelho. Nunca digite dados pessoais reais, credenciais reais ou dados de produção no laboratório.';

  @override
  String get labRegenerate => 'Gerar novos dados sintéticos';

  @override
  String get labScenariosTitle => 'Simulação de padrões';

  @override
  String get labScenariosBody =>
      'Cada cenário descreve um padrão de vulnerabilidade em palavras e conta quantos registros sintéticos ele alcançaria, com a defesa ligada ou desligada. O padrão nunca é executado.';

  @override
  String get labPatternLabel => 'Padrão';

  @override
  String get labDefenseLabel => 'Defesa';

  @override
  String get labDefenseToggle => 'Defesa ligada';

  @override
  String get labSimulate => 'Simular';

  @override
  String labResultBlocked(int total) {
    return 'Bloqueado: 0 de $total registros sintéticos alcançados.';
  }

  @override
  String labResultExposed(int exposed, int total) {
    return 'Exposto: $exposed de $total registros sintéticos seriam alcançados. Ligue a defesa e simule de novo.';
  }

  @override
  String get labIsolationTitle => 'Checagem de isolamento';

  @override
  String get labIsolationBody =>
      'As mesmas proteções de um laboratório completo (docs/SECURITY_LAB.md), checadas aqui: política aceita, dados sintéticos, sem rede, sem payloads, auditoria ligada.';

  @override
  String get labIsolationCheck => 'Rodar checagem de isolamento';

  @override
  String get labCheckAup => 'Política de uso aceitável aceita';

  @override
  String get labCheckSynthetic => 'Só dados sintéticos';

  @override
  String get labCheckNoNetwork => 'Laboratório não usa rede';

  @override
  String get labCheckNoPayloads => 'Padrões descritos, nunca executados';

  @override
  String get labCheckAudit => 'Auditoria ligada';

  @override
  String get labAuditTitle => 'Eventos de auditoria';

  @override
  String get labAuditEmpty => 'Nenhum evento do laboratório ainda.';

  @override
  String get labEventAup => 'Política de uso aceitável aceita';

  @override
  String get labEventSimulation => 'Simulação rodada';

  @override
  String get labEventRegenerated => 'Dados sintéticos regenerados';

  @override
  String get labEventIsolation => 'Checagem de isolamento rodada';

  @override
  String get labDocsNote =>
      'Vai rodar um laboratório completo seu? O docs/SECURITY_LAB.md do projeto descreve a arquitetura: uma borda HTTPS (só portas 80/443), rede interna isolada sem saída para a internet, OAuth2/OIDC com MFA, aceite de uso, só dados sintéticos e auditoria persistente.';
}

/// The translations for Portuguese, as used in Brazil (`pt_BR`).
class AppLocalizationsPtBr extends AppLocalizationsPt {
  AppLocalizationsPtBr() : super('pt_BR');
}
