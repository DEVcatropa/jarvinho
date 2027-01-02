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

  @override
  String get guideTitle => 'Guia para iniciantes';

  @override
  String get guideWelcomeTitle => 'Bem-vindo ao Jarvinho';

  @override
  String get guideWelcomeBody =>
      'O Jarvinho é um ajudante simpático que conversa com a IA que você escolher, por texto ou voz. Este guia curto explica tudo em palavras simples. Você pode reabri-lo quando quiser pelo botão ?.';

  @override
  String get guideWhatTitle => 'O que este aplicativo faz';

  @override
  String get guideWhatBody =>
      'Faça perguntas, cole código ou um erro, tire foto de código, veja seus projetos no GitHub e treine entrevistas. As respostas podem ser lidas em voz alta. Suas chaves ficam no seu aparelho; não há servidor do Jarvinho.';

  @override
  String get guideTabsTitle => 'As abas na parte de baixo';

  @override
  String get guideTabsBody =>
      'Conversa: fale com a IA. Entrevista: treine entrevistas de emprego. GitHub: veja seus projetos, pull requests e builds. Laboratório de Defesa: treino seguro de segurança com dados sintéticos. Configurações: escolha sua IA, idioma e voz.';

  @override
  String get guideFeaturesTitle => 'Botões úteis na Conversa';

  @override
  String get guideFeaturesBody =>
      'Câmera: fotografe código e pergunte sobre ele. Biblioteca de prompts: perguntas prontas. Comparar: pergunte o mesmo a todas as IAs configuradas. Equipe de robôs: várias IAs planejam, fazem e conferem uma tarefa. Escudo: checagem de segurança do seu site ou aparelho. Alto-falante: ler respostas em voz alta ou não.';

  @override
  String get guideAiTitle => 'IA, provedor e chave de API';

  @override
  String get guideAiBody =>
      'IA é o programa inteligente que responde. Provedor é a empresa que o mantém (por exemplo Anthropic, OpenAI ou Google), ou seu próprio computador com Ollama. Chave de API é uma senha secreta que prova que a conta é sua. O modo demo não precisa de chave. Nunca compartilhe sua chave.';

  @override
  String get guidePlainTitle => 'Código em palavras simples';

  @override
  String get guidePlainBody =>
      'Cole código, fotografe ou dite e diga \"explica esse código\". O Jarvinho responde em palavras do dia a dia: o que faz, do que precisa, o que você pode fazer depois e as palavras difíceis explicadas. O modo iniciante nas Configurações mantém as respostas simples; ele já vem ligado.';

  @override
  String get guideVoiceTitle => 'Comandos de voz';

  @override
  String get guideVoiceBody =>
      'Toque no microfone e diga, em português ou inglês:\n• \"abre o guia\" / \"open guide\"\n• \"explica esse código\" / \"explain this code\"\n• \"explica esse erro\" / \"explain this error\"\n• \"abre as configurações\" / \"open settings\"\n• \"verifica os builds\" / \"check the builds\"\n• \"resume o PR 28\" / \"summarize PR 28\"\n• \"abre a câmera\" / \"open the camera\"\n• \"para de falar\" / \"stop speaking\"\nQualquer outra coisa é enviada como mensagem normal.';

  @override
  String get guideGlossaryTitle => 'Palavras que você pode ver';

  @override
  String get guideGlossaryPr =>
      'PR (pull request): uma mudança proposta para um projeto, esperando revisão antes de fazer parte dele.';

  @override
  String get guideGlossaryBuild =>
      'Build: transformar código em aplicativo ou programa que funciona, conferindo se compila sem erros.';

  @override
  String get guideGlossaryCi =>
      'CI (integração contínua): checagens automáticas a cada mudança, como testes e builds, para achar problemas cedo.';

  @override
  String get guideGlossaryToken =>
      'Token: uma chave secreta que um aplicativo usa para provar quem ele é, como o token do GitHub nas Configurações. Trate como senha.';

  @override
  String get guideGlossaryRepo =>
      'Repositório (repo): a pasta onde um projeto vive no GitHub, com código e histórico. Escrito como dono/nome.';

  @override
  String get guideStart => 'Começar a usar o Jarvinho';

  @override
  String get settingsBeginnerMode => 'Modo iniciante (linguagem simples)';

  @override
  String get settingsBeginnerModeHint =>
      'As respostas usam palavras do dia a dia e explicam termos técnicos. Já vem ligado.';

  @override
  String get plainCodeDetected => 'Isso parece código.';

  @override
  String get plainCodeExplain => 'Explicar em palavras simples';

  @override
  String plainCodeAsk(String code) {
    return 'Explique este código para um iniciante total, em palavras do dia a dia, exatamente com estas seções:\n1. O que ele faz\n2. O que ele pede ou precisa (entradas, arquivos, permissões, o que ele espera)\n3. O que você pode fazer / próximos passos\n4. Palavras explicadas (um glossário pequeno das palavras técnicas acima)\nNão repita segredos nem valores privados do código.\n\n$code';
  }

  @override
  String get plainCameraCodeAsk =>
      'Leia o código nesta foto e explique para um iniciante total em palavras do dia a dia, exatamente com estas seções: 1. O que ele faz 2. O que ele pede ou precisa 3. O que você pode fazer / próximos passos 4. Palavras explicadas (glossário pequeno). Não repita segredos nem valores privados.';

  @override
  String get voiceCommandExplainCodeNeedText =>
      'Cole ou dite o código primeiro e depois diga \"explica esse código\" de novo.';

  @override
  String get menuTitle => 'O que posso fazer por você?';

  @override
  String get menuSubtitle =>
      'Toque em uma coisa, ou diga \"abre o menu\" quando quiser.';

  @override
  String get setupTitle => 'Configurar uma IA';

  @override
  String get setupIntro =>
      'Eu faço a configuração para você. Escolha demo para começar agora, Ollama se ele roda no seu computador, ou cole uma chave da nuvem uma vez. Não consigo criar contas ou chaves por você.';

  @override
  String get setupDemo => 'Começar com demo (sem chave)';

  @override
  String get setupOllama => 'Usar Ollama no meu computador';

  @override
  String get setupCloud =>
      'IA na nuvem: crie uma chave gratuita no site do provedor e cole aqui uma vez.';

  @override
  String get setupPasteKey => 'Cole sua chave aqui';

  @override
  String get setupSaveTest => 'Salvar e testar para mim';

  @override
  String get setupDone => 'Pronto! Sua IA está configurada e testada.';

  @override
  String get setupFailed => 'Ainda não funcionou.';

  @override
  String get settingsNaturalVoice =>
      'Voz natural: a melhor voz do aparelho é escolhida automaticamente. Para uma voz em português melhor no Android, instale a voz pt-BR do Google.';

  @override
  String get settingsPersonality =>
      'Personalidade: sarcástico e natural por padrão';

  @override
  String get mcpTitle => 'Conectores MCP';

  @override
  String get mcpIntro =>
      'Adicione um servidor MCP (GitHub, Google, Gmail, WhatsApp, Android…) pelo endereço HTTP. Eu testo automaticamente e listo as ferramentas. Servidores que só rodam como programa local (stdio) não rodam no celular.';

  @override
  String get mcpName => 'Nome';

  @override
  String get mcpAddTest => 'Adicionar e testar automaticamente';

  @override
  String get mcpOk => 'Conectado! Ferramentas encontradas:';

  @override
  String get mcpFailed => 'Não consegui conectar.';

  @override
  String get firecrawlHelp =>
      'O Firecrawl lê sites para a IA: scrape transforma uma página em texto limpo, search encontra páginas a partir de uma pergunta e crawl lê várias páginas de um site. O endereço já está preenchido. Cole sua chave de API do Firecrawl abaixo (crie em firecrawl.dev/app/api-keys) ou teste sem chave: scrape e search funcionam grátis com limite, crawl precisa de chave. Depois toque em adicionar e testar — eu confiro a conexão automaticamente.';

  @override
  String get firecrawlApiKey =>
      'Chave de API do Firecrawl (opcional para testar)';

  @override
  String get firecrawlTryInput => 'Endereço da página ou pergunta para testar';

  @override
  String get firecrawlResearch => 'Pesquisar com fontes';

  @override
  String get firecrawlDomains =>
      'Domínios permitidos (opcional, ex.: github.com, docs.flutter.dev)';

  @override
  String get firecrawlLimitReached =>
      'Limite diário do Firecrawl neste aparelho atingido. Tente amanhã.';

  @override
  String get firecrawlSources => 'Fontes:';

  @override
  String get firecrawlSavedMemory => 'Salvo na memória deste aparelho.';

  @override
  String get selfTestTitle => 'Testar meu próprio sistema';

  @override
  String get selfTestIntro =>
      'Só verificações seguras, para sistema seu ou autorizado: cabeçalhos de segurança públicos, cookies e redirecionamentos, mais checklist OWASP. Sem ataques, sem payloads, nada contra terceiros.';

  @override
  String get selfTestDomain => 'Seu domínio (exemplo.com)';

  @override
  String get selfTestOwn =>
      'Este sistema é meu, ou tenho permissão por escrito para testar';

  @override
  String get selfTestRun => 'Rodar verificações seguras';

  @override
  String get selfTestGate =>
      'Digite seu domínio e confirme que é seu primeiro.';

  @override
  String get selfTestHeadersOk =>
      'Cabeçalhos públicos bons. Isso não prova que o sistema é seguro.';

  @override
  String get selfTestChecklist =>
      'Checklist OWASP para revisar com sua equipe: controle de acesso, autenticação+MFA, defesa contra injeção (consultas parametrizadas), codificação contra XSS, cookies seguros (HttpOnly/Secure/SameSite), CORS restrito, TLS/HSTS, limite de requisições, dependências atualizadas, logs/auditoria, backups testados. Corrija cada ✗ acima primeiro.';

  @override
  String get selfTestFailed => 'Verificação falhou.';

  @override
  String get setupDeepSeek =>
      'Recomendado para começar: o DeepSeek é barato e contas novas ganham créditos grátis. Crie sua chave gratuita no endereço abaixo e cole aqui uma vez. Não consigo criar a conta por você.';

  @override
  String get daybreakHelp =>
      'O Daybreak é o plugin de defesa cibernética da OpenAI para o Codex: varreduras de segurança, achados e correções no seu próprio repositório. Limite honesto: ele roda localmente num computador e não tem endereço público na internet, então não conecta direto do celular. Se você roda sua própria ponte HTTP para ele, cole o endereço da ponte e o token abaixo e toque em adicionar e testar.';

  @override
  String get malwarebytesHelp =>
      'O Malwarebytes confere se um link, e-mail, telefone ou domínio é conhecido por golpes ou phishing, usando a inteligência de ameaças do Malwarebytes. O endereço já está preenchido e não precisa de conta nem chave: é só tocar em adicionar e testar, e eu confiro a conexão automaticamente. Limite honesto: isso não escaneia nem limpa seu celular; só confere itens que você compartilhar.';

  @override
  String get privacyHawkHelp =>
      'O PrivacyHawk mostra quais empresas têm seus dados pessoais, seu Privacy Score, e pode pedir que empresas apaguem seus dados. O endereço já está preenchido, mas precisa de uma conta PrivacyHawk com login OAuth (Google ou Apple, o mesmo método usado para criar a conta). O Jarvinho ainda não tem janela de login: cole um token de acesso OAuth abaixo se tiver um, senão o teste automático vai responder que o login é necessário.';
}

/// The translations for Portuguese, as used in Brazil (`pt_BR`).
class AppLocalizationsPtBr extends AppLocalizationsPt {
  AppLocalizationsPtBr() : super('pt_BR');
}
