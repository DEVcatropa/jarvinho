// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Jarvinho';

  @override
  String get navChat => 'Discussion';

  @override
  String get navGithub => 'GitHub';

  @override
  String get navSettings => 'Réglages';

  @override
  String get chatHint => 'Écrivez un message…';

  @override
  String get chatEmpty =>
      'Posez-moi une question sur votre code, vos builds ou vos pull requests.';

  @override
  String get send => 'Envoyer';

  @override
  String get listen => 'Parler';

  @override
  String get stopListening => 'Arrêter l’écoute';

  @override
  String get speakReplies => 'Lire les réponses à voix haute';

  @override
  String get copyAnswer => 'Copier la réponse';

  @override
  String get answerCopied => 'Copié';

  @override
  String get copyAnswerFailed => 'Impossible de copier la réponse';

  @override
  String get clearHistory => 'Effacer l\'historique';

  @override
  String get clearHistoryConfirm =>
      'Supprimer tous les messages enregistrés sur cet appareil ? Cette action est irréversible.';

  @override
  String get historyCleared => 'Historique effacé.';

  @override
  String get regenerateAnswer => 'Régénérer la réponse';

  @override
  String get explainError => 'Expliquer l\'erreur';

  @override
  String get explainErrorDetected => 'Cela ressemble à une erreur.';

  @override
  String explainErrorAsk(String error) {
    return 'Explique cette erreur avec des mots simples : ce qui l\'a causée, où regarder d\'abord et comment la corriger, avec un exemple court si cela aide. Ne répète pas les valeurs privées qu\'elle contient.\n\n$error';
  }

  @override
  String get settingsSpeechSpeed => 'Vitesse de la voix';

  @override
  String get speechSpeedSlow => 'Lente';

  @override
  String get speechSpeedNormal => 'Normale';

  @override
  String get speechSpeedFast => 'Rapide';

  @override
  String get voiceUnavailable =>
      'La saisie vocale n’est pas disponible sur cet appareil.';

  @override
  String get thinking => 'Réflexion…';

  @override
  String errorMessage(String message) {
    return 'Erreur : $message';
  }

  @override
  String get noProviderConfigured =>
      'Configurez d’abord un fournisseur d’IA dans les Réglages.';

  @override
  String get settingsProvider => 'Fournisseur d’IA';

  @override
  String get settingsModel => 'Modèle';

  @override
  String get settingsApiKey => 'Clé d’API';

  @override
  String get settingsApiKeyHint => 'Enregistrée uniquement sur cet appareil';

  @override
  String get settingsOllamaUrl => 'Adresse d’Ollama';

  @override
  String get settingsOllamaUrlHint => 'Par exemple http://192.168.0.10:11434';

  @override
  String get settingsGithubToken => 'Jeton GitHub (lecture seule)';

  @override
  String get settingsRepos => 'Dépôts';

  @override
  String get settingsReposHint =>
      'propriétaire/dépôt, séparés par des virgules';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get settingsLanguageSystem => 'Langue du système';

  @override
  String get settingsMoreLanguages => 'Autres langues…';

  @override
  String get settingsSave => 'Enregistrer';

  @override
  String get settingsSaved => 'Réglages enregistrés.';

  @override
  String get invalidUrl =>
      'Utilisez HTTPS. Le HTTP simple ne fonctionne que pour une adresse du réseau local, avec l’option Wi-Fi activée.';

  @override
  String invalidRepo(String repo) {
    return 'Dépôt non valide : $repo';
  }

  @override
  String get langPackDownloading => 'Téléchargement du pack de langue…';

  @override
  String langPackFailed(String locale) {
    return 'Impossible de charger le pack de langue $locale. L’anglais sera utilisé.';
  }

  @override
  String langPackInstalled(String name) {
    return 'Pack de langue installé : $name';
  }

  @override
  String get langPackPrompt => 'Choisissez une langue à télécharger';

  @override
  String get cancel => 'Annuler';

  @override
  String get githubNoRepos =>
      'Ajoutez des dépôts dans les Réglages pour les voir ici.';

  @override
  String get githubRefresh => 'Actualiser';

  @override
  String githubOpenPrs(int count) {
    return 'Pull requests ouvertes : $count';
  }

  @override
  String get githubNoPrs => 'Aucune pull request ouverte.';

  @override
  String githubLastRun(String status) {
    return 'Dernier build : $status';
  }

  @override
  String get githubNoRuns => 'Aucun build pour l’instant.';

  @override
  String get githubSummarize => 'Résumer avec l’IA';

  @override
  String get runSuccess => 'réussi';

  @override
  String get runFailure => 'échoué';

  @override
  String get runInProgress => 'en cours';

  @override
  String get runCancelled => 'annulé';

  @override
  String get privacyTagline =>
      'Lecture seule. Vos clés restent sur votre appareil. Aucun serveur.';

  @override
  String get demoReply =>
      'Mode démo : ceci est une réponse d’exemple. Ouvrez les Réglages et choisissez une IA (Claude, OpenAI, un serveur compatible ou Ollama) pour obtenir de vraies réponses.';

  @override
  String get providerDemo => 'Démo (sans clé)';

  @override
  String get providerCompatible =>
      'Compatible OpenAI (OpenRouter, LM Studio, Groq…)';

  @override
  String get settingsBaseUrl => 'Adresse du serveur (URL de base)';

  @override
  String get settingsBaseUrlHint => 'Par exemple https://openrouter.ai/api/v1';

  @override
  String get settingsAllowLanHttp =>
      'Autoriser les connexions non chiffrées sur mon réseau Wi-Fi';

  @override
  String get settingsAllowLanHttpHint =>
      'Uniquement pour des adresses locales comme 192.168.x.x ou 10.x.x.x';

  @override
  String get settingsTestConnection => 'Tester la connexion';

  @override
  String get connectionOk => 'La connexion fonctionne.';

  @override
  String get securityCheck => 'Test de sécurité';

  @override
  String get checkSite => 'Site web';

  @override
  String get checkSystem => 'Système ou application';

  @override
  String get checkComputer => 'Ordinateur';

  @override
  String get checkPhone => 'Téléphone';

  @override
  String get checkSiteHint => 'exemple.fr';

  @override
  String get checkSiteInvalid =>
      'Saisissez l’adresse d’un site public, comme exemple.fr.';

  @override
  String get checkPermission =>
      'Il est à moi, ou j’ai une autorisation écrite pour le tester';

  @override
  String get checkSiteNote =>
      'L’adresse est envoyée à HTTP Observatory, service gratuit de Mozilla, qui lit seulement ce que le site montre à tous et n’attaque rien.';

  @override
  String get checkDeviceNote =>
      'Jarvinho ne peut pas analyser l’appareil tout seul. Il pose des questions et signale les points faibles. Ne saisissez jamais de mots de passe ni de clés.';

  @override
  String get checkStart => 'Commencer';

  @override
  String checkSiteAsk(String host) {
    return 'Test de sécurité du site $host. Explique chaque point faible avec des mots simples, du plus grave au moins grave, et comment le corriger.';
  }

  @override
  String checkDeviceAsk(String target) {
    return 'Test de sécurité : $target. Il est à moi ou j’ai une autorisation. Pose une question courte à la fois, huit au maximum, jamais sur les mots de passe ou les clés. Ensuite, liste les points faibles, du plus grave au moins grave, et comment corriger chacun.';
  }

  @override
  String checkResult(String host, String grade, int passed, int total) {
    return '$host : note $grade, $passed vérifications réussies sur $total.';
  }

  @override
  String get checkFailed =>
      'Impossible de vérifier ce site. Vérifiez l’adresse et que le site est en ligne, puis réessayez dans une minute.';

  @override
  String get githubSummarizePr => 'Résumer cette pull request';

  @override
  String githubPrSummaryTitle(String repo, int number) {
    return 'Résumé de $repo #$number';
  }

  @override
  String voiceCommandPullRequest(int number) {
    return 'Ouverture de GitHub : pull request #$number.';
  }

  @override
  String get buildFailedTitle => 'Build en échec';

  @override
  String buildFailedCount(int count) {
    return '$count dépôt(s) avec un build en échec. Touchez-en un pour entendre pourquoi.';
  }

  @override
  String get navInterview => 'Entretien';

  @override
  String get interviewIntro =>
      'Entraînez-vous à un entretien technique : choisissez un sujet et un niveau, répondez à chaque question en écrivant ou en parlant, et recevez une correction et une note.';

  @override
  String get interviewTopic => 'Sujet';

  @override
  String get interviewTopicHint => 'Ou écrivez votre propre sujet';

  @override
  String get interviewLevel => 'Niveau';

  @override
  String get interviewLevelBeginner => 'Débutant';

  @override
  String get interviewLevelIntermediate => 'Intermédiaire';

  @override
  String get interviewLevelAdvanced => 'Avancé';

  @override
  String get interviewTopicFlutter => 'Dart et Flutter';

  @override
  String get interviewTopicAlgorithms => 'Algorithmes';

  @override
  String get interviewTopicDatabases => 'Bases de données';

  @override
  String get interviewTopicSystemDesign => 'Conception de systèmes';

  @override
  String get interviewTopicWeb => 'Développement web';

  @override
  String get interviewTopicMobile => 'Développement mobile';

  @override
  String interviewQuestion(int count) {
    return 'Question $count';
  }

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) {
    return '$files fichiers modifiés, +$additions −$deletions lignes';
  }

  @override
  String get interviewAnswerHint => 'Écrivez votre réponse…';

  @override
  String get interviewSubmitAnswer => 'Envoyer la réponse';

  @override
  String get interviewYourAnswer => 'Votre réponse';

  @override
  String get interviewFeedback => 'Correction';

  @override
  String interviewScore(int score) {
    return 'Note : $score/10';
  }

  @override
  String get githubPrNeedsToken =>
      'Impossible de lire cette pull request. Si le dépôt est privé, ajoutez un jeton GitHub dans les Réglages.';

  @override
  String get githubPrRateLimited =>
      'GitHub demande d’attendre un peu. Patientez une minute, puis réessayez.';

  @override
  String get githubPrSummaryFailed =>
      'Impossible de résumer cette pull request. Vérifiez votre connexion, puis réessayez.';

  @override
  String get compareModels => 'Comparer les modèles';

  @override
  String get compareHint =>
      'Chaque IA ne reçoit que cette question, sans l\'historique du chat.';

  @override
  String get compareQuestion => 'Question';

  @override
  String get compareAsk => 'Demander à toutes';

  @override
  String get compareUseAnswer => 'Utiliser cette réponse';

  @override
  String get compareOnlyOne =>
      'Une seule IA est configurée. Ajoutez-en une autre dans Réglages pour comparer les réponses.';

  @override
  String get compareFailed => 'Cette IA n\'a pas répondu.';

  @override
  String get promptLibrary => 'Bibliothèque de prompts';

  @override
  String get promptLibraryDev => 'Développement';

  @override
  String get promptLibrarySecurity => 'Sécurité';

  @override
  String get promptLibraryMine => 'Mes prompts';

  @override
  String get promptAdd => 'Ajouter un prompt';

  @override
  String get promptName => 'Nom';

  @override
  String get promptText => 'Texte du prompt';

  @override
  String get promptSave => 'Enregistrer';

  @override
  String get promptDelete => 'Supprimer le prompt';

  @override
  String get promptLibrarySecurityNote =>
      'Les prompts de sécurité fonctionnent avec la base de connaissances de sécurité hors ligne de l\'app.';

  @override
  String get buildExplain => 'Pourquoi a-t-il échoué ?';

  @override
  String get buildAllPassing => 'Tous les builds passent.';

  @override
  String get interviewNextQuestion => 'Question suivante';

  @override
  String get interviewEnd => 'Terminer et résumer';

  @override
  String get interviewSummary => 'Résumé';

  @override
  String interviewAverageScore(String score) {
    return 'Note moyenne : $score/10';
  }

  @override
  String interviewAnsweredCount(int count) {
    return 'Questions répondues : $count';
  }

  @override
  String get interviewNewPractice => 'Nouvel entraînement';

  @override
  String get cameraCode => 'Scanner le code';

  @override
  String get cameraCodeAsk =>
      'Lis le code sur cette photo, transcris-le, explique ce qu’il fait et signale les bugs ou améliorations.';

  @override
  String get orchestrator => 'Équipe de robots';

  @override
  String get orchestratorHint =>
      'Le coordinateur planifie, le spécialiste exécute, le vérificateur contrôle.';

  @override
  String get orchestratorTask => 'Décrivez la tâche';

  @override
  String get orchestratorRun => 'Orchestrer';

  @override
  String get roleCoordinator => 'Coordinateur';

  @override
  String get roleSpecialist => 'Spécialiste';

  @override
  String get roleVerifier => 'Vérificateur';

  @override
  String get voiceCommandBuilds =>
      'Ouverture de GitHub pour vérifier les builds.';

  @override
  String get voiceCommandNothingToRegenerate =>
      'Il n\'y a pas encore de réponse à régénérer.';

  @override
  String get voiceCommandExplainErrorNeedText =>
      'Collez d\'abord l\'erreur, puis dites à nouveau « explique cette erreur ».';

  @override
  String voiceCommandPromptLoaded(String name) {
    return 'Prompt « $name » chargé. Complétez-le et envoyez-le.';
  }

  @override
  String voiceCommandPromptNotFound(String name) {
    return 'Aucun prompt nommé « $name » trouvé. Ouvrez la bibliothèque de prompts pour voir les noms.';
  }

  @override
  String get navLab => 'Labo de Défense';

  @override
  String get labIntro =>
      'Un coin d\'entraînement défensif : apprenez comment fonctionnent les schémas de vulnérabilité courants et comment le correctif les arrête. Usage autorisé uniquement, données synthétiques uniquement, et rien ici n\'exécute de payload.';

  @override
  String get labAupTitle => 'Utilisation acceptable';

  @override
  String get labAupBody =>
      'J\'utiliserai ce labo uniquement pour apprendre la défense, uniquement avec les données synthétiques fournies, et jamais contre des systèmes que je ne possède pas ou sans autorisation écrite. Je comprends que les actions sont enregistrées dans le journal d\'audit.';

  @override
  String get labAupAccept => 'J\'accepte';

  @override
  String labAupAccepted(String date) {
    return 'Accepté le $date. Enregistré sur cet appareil.';
  }

  @override
  String get labLocked =>
      'Acceptez la politique d\'utilisation ci-dessus pour débloquer le labo.';

  @override
  String get labSyntheticTitle => 'Données synthétiques uniquement';

  @override
  String get labSyntheticBody =>
      'Chaque enregistrement ci-dessous a été inventé sur cet appareil. Ne saisissez jamais de vraies données personnelles, de vrais identifiants ou des données de production dans le labo.';

  @override
  String get labRegenerate => 'Régénérer les données synthétiques';

  @override
  String get labScenariosTitle => 'Simulation de schémas';

  @override
  String get labScenariosBody =>
      'Chaque scénario décrit un schéma de vulnérabilité en mots et compte combien d\'enregistrements synthétiques il atteindrait, avec ou sans la défense. Le schéma n\'est jamais exécuté.';

  @override
  String get labPatternLabel => 'Schéma';

  @override
  String get labDefenseLabel => 'Défense';

  @override
  String get labDefenseToggle => 'Défense activée';

  @override
  String get labSimulate => 'Simuler';

  @override
  String labResultBlocked(int total) {
    return 'Bloqué : 0 enregistrement synthétique atteint sur $total.';
  }

  @override
  String labResultExposed(int exposed, int total) {
    return 'Exposé : $exposed enregistrements synthétiques sur $total seraient atteints. Activez la défense et simulez à nouveau.';
  }

  @override
  String get labIsolationTitle => 'Contrôle d\'isolation';

  @override
  String get labIsolationBody =>
      'Les mêmes garde-fous qu\'un labo complet (docs/SECURITY_LAB.md), vérifiés ici : politique acceptée, données synthétiques, pas de réseau, pas de payloads, audit activé.';

  @override
  String get labIsolationCheck => 'Lancer le contrôle d\'isolation';

  @override
  String get labCheckAup => 'Politique d\'utilisation acceptée';

  @override
  String get labCheckSynthetic => 'Données synthétiques uniquement';

  @override
  String get labCheckNoNetwork => 'Le labo n\'utilise pas le réseau';

  @override
  String get labCheckNoPayloads => 'Schémas décrits, jamais exécutés';

  @override
  String get labCheckAudit => 'Audit activé';

  @override
  String get labAuditTitle => 'Événements d\'audit';

  @override
  String get labAuditEmpty => 'Aucun événement de labo pour l\'instant.';

  @override
  String get labEventAup => 'Politique d\'utilisation acceptée';

  @override
  String get labEventSimulation => 'Simulation lancée';

  @override
  String get labEventRegenerated => 'Données synthétiques régénérées';

  @override
  String get labEventIsolation => 'Contrôle d\'isolation lancé';

  @override
  String get labDocsNote =>
      'Vous lancez votre propre labo complet ? docs/SECURITY_LAB.md du projet décrit l\'architecture : une bordure HTTPS (ports 80/443 uniquement), un réseau interne isolé sans sortie, OAuth2/OIDC avec MFA, acceptation d\'utilisation, données synthétiques uniquement et audit persistant.';

  @override
  String get guideTitle => 'Guide du débutant';

  @override
  String get guideWelcomeTitle => 'Bienvenue dans Jarvinho';

  @override
  String get guideWelcomeBody =>
      'Jarvinho est un assistant sympathique qui parle avec l\'IA que vous choisissez, par texte ou par voix. Ce petit guide explique tout en mots simples. Vous pouvez le rouvrir à tout moment avec le bouton ?.';

  @override
  String get guideWhatTitle => 'Ce que fait cette application';

  @override
  String get guideWhatBody =>
      'Posez des questions, collez du code ou une erreur, photographiez du code, consultez vos projets GitHub et entraînez-vous aux entretiens. Les réponses peuvent être lues à voix haute. Vos clés restent sur votre appareil ; il n\'y a pas de serveur Jarvinho.';

  @override
  String get guideTabsTitle => 'Les onglets en bas';

  @override
  String get guideTabsBody =>
      'Chat : parlez avec l\'IA. Entretien : entraînez-vous aux entretiens d\'embauche. GitHub : voyez vos projets, pull requests et builds. Labo de Défense : entraînement de sécurité sûr avec des données synthétiques. Réglages : choisissez votre IA, la langue et la voix.';

  @override
  String get guideFeaturesTitle => 'Boutons utiles dans le Chat';

  @override
  String get guideFeaturesBody =>
      'Caméra : photographiez du code et posez des questions. Bibliothèque de prompts : questions prêtes. Comparer : posez la même question à toutes les IA configurées. Équipe de robots : plusieurs IA planifient, font et vérifient une tâche. Bouclier : contrôle de sécurité. Haut-parleur : lire les réponses ou non.';

  @override
  String get guideAiTitle => 'IA, fournisseur et clé d\'API';

  @override
  String get guideAiBody =>
      'L\'IA est le programme intelligent qui répond. Un fournisseur est l\'entreprise qui l\'exploite (par exemple Anthropic, OpenAI ou Google), ou votre ordinateur avec Ollama. Une clé d\'API est un mot de passe secret qui prouve que le compte est le vôtre. Le mode démo n\'en a pas besoin. Ne partagez jamais votre clé.';

  @override
  String get guidePlainTitle => 'Le code en mots simples';

  @override
  String get guidePlainBody =>
      'Collez du code, photographiez-le ou dictez-le et dites « explique ce code ». Jarvinho répond en mots de tous les jours : ce qu\'il fait, ce qu\'il lui faut, ce que vous pouvez faire ensuite et les mots difficiles expliqués. Le mode débutant dans les Réglages garde des réponses simples ; il est activé par défaut.';

  @override
  String get guideVoiceTitle => 'Commandes vocales';

  @override
  String get guideVoiceBody =>
      'Touchez le microphone et dites, en portugais ou en anglais :\n• « abre o guia » / « open guide »\n• « explica esse código » / « explain this code »\n• « explica esse erro » / « explain this error »\n• « abre as configurações » / « open settings »\n• « verifica os builds » / « check the builds »\n• « resume o PR 28 » / « summarize PR 28 »\n• « abre a câmera » / « open the camera »\n• « para de falar » / « stop speaking »\nTout le reste est envoyé comme message normal.';

  @override
  String get guideGlossaryTitle => 'Mots que vous pouvez voir';

  @override
  String get guideGlossaryPr =>
      'PR (pull request) : un changement proposé pour un projet, en attente de relecture avant d\'en faire partie.';

  @override
  String get guideGlossaryBuild =>
      'Build : transformer le code en application ou programme qui fonctionne, en vérifiant qu\'il compile sans erreur.';

  @override
  String get guideGlossaryCi =>
      'CI (intégration continue) : vérifications automatiques à chaque changement, comme les tests et les builds, pour trouver les problèmes tôt.';

  @override
  String get guideGlossaryToken =>
      'Token : une clé secrète qu\'une application utilise pour prouver qui elle est, comme le token GitHub dans les Réglages. Traitez-la comme un mot de passe.';

  @override
  String get guideGlossaryRepo =>
      'Dépôt (repo) : le dossier où vit un projet sur GitHub, avec son code et son historique. Écrit propriétaire/nom.';

  @override
  String get guideStart => 'Commencer à utiliser Jarvinho';

  @override
  String get settingsBeginnerMode => 'Mode débutant (langage simple)';

  @override
  String get settingsBeginnerModeHint =>
      'Les réponses utilisent des mots de tous les jours et expliquent les termes techniques. Activé par défaut.';

  @override
  String get plainCodeDetected => 'Cela ressemble à du code.';

  @override
  String get plainCodeExplain => 'Expliquer en mots simples';

  @override
  String plainCodeAsk(String code) {
    return 'Expliquez ce code à un débutant complet, en mots de tous les jours, avec exactement ces sections :\n1. Ce qu\'il fait\n2. Ce qu\'il demande ou lui faut (entrées, fichiers, autorisations, ce qu\'il attend)\n3. Ce que vous pouvez faire / prochaines étapes\n4. Mots expliqués (un petit glossaire des mots techniques)\nNe répétez aucun secret ni valeur privée du code.\n\n$code';
  }

  @override
  String get plainCameraCodeAsk =>
      'Lisez le code sur cette photo et expliquez-le à un débutant complet en mots de tous les jours, avec exactement ces sections : 1. Ce qu\'il fait 2. Ce qu\'il demande ou lui faut 3. Ce que vous pouvez faire / prochaines étapes 4. Mots expliqués (petit glossaire). Ne répétez aucun secret ni valeur privée.';

  @override
  String get voiceCommandExplainCodeNeedText =>
      'Collez ou dictez d\'abord le code, puis dites à nouveau « explique ce code ».';

  @override
  String get menuTitle => 'Que puis-je faire pour vous ?';

  @override
  String get menuSubtitle => 'Touchez une chose, ou dites « ouvre le menu ».';

  @override
  String get setupTitle => 'Configurer une IA';

  @override
  String get setupIntro =>
      'Je fais la configuration. Choisissez démo, Ollama ou collez une clé une fois. Je ne peux pas créer de comptes ni de clés.';

  @override
  String get setupDemo => 'Commencer en démo';

  @override
  String get setupOllama => 'Utiliser Ollama sur mon ordinateur';

  @override
  String get setupCloud =>
      'IA cloud : créez une clé gratuite puis collez-la ici une fois.';

  @override
  String get setupPasteKey => 'Collez votre clé ici';

  @override
  String get setupSaveTest => 'Enregistrer et tester';

  @override
  String get setupDone => 'C\'est prêt ! Votre IA est configurée et testée.';

  @override
  String get setupFailed => 'Cela n\'a pas encore fonctionné.';

  @override
  String get settingsNaturalVoice => 'Voix naturelle automatique.';

  @override
  String get settingsPersonality => 'Personnalité sarcastique';

  @override
  String get mcpTitle => 'Connecteurs MCP';

  @override
  String get mcpIntro =>
      'Ajoutez un serveur MCP HTTP ; je le teste automatiquement.';

  @override
  String get mcpName => 'Nom';

  @override
  String get mcpAddTest => 'Ajouter et tester';

  @override
  String get mcpOk => 'Connecté ! Outils :';

  @override
  String get mcpFailed => 'Connexion impossible.';

  @override
  String get firecrawlHelp =>
      'Firecrawl lit des sites web pour l\'IA : scrape transforme une page en texte propre, search trouve des pages depuis une question et crawl lit plusieurs pages d\'un site. L\'adresse est déjà remplie. Collez votre clé API Firecrawl (à créer sur firecrawl.dev/app/api-keys) ou testez sans clé : scrape et search sont gratuits avec limites, crawl exige une clé.';

  @override
  String get firecrawlApiKey => 'Clé API Firecrawl (optionnelle pour tester)';

  @override
  String get firecrawlTryInput => 'Adresse de la page ou question';

  @override
  String get firecrawlResearch => 'Rechercher avec sources';

  @override
  String get firecrawlDomains => 'Domaines autorisés (optionnel)';

  @override
  String get firecrawlLimitReached => 'Limite quotidienne Firecrawl atteinte.';

  @override
  String get firecrawlSources => 'Sources :';

  @override
  String get firecrawlSavedMemory =>
      'Enregistré dans la mémoire de cet appareil.';

  @override
  String get selfTestTitle => 'Tester mon système';

  @override
  String get selfTestIntro => 'Contrôles sûrs de votre système uniquement.';

  @override
  String get selfTestDomain => 'Votre domaine';

  @override
  String get selfTestOwn => 'C\'est mon système ou j\'ai une permission';

  @override
  String get selfTestRun => 'Lancer les contrôles';

  @override
  String get selfTestGate => 'Domaine et confirmation requis.';

  @override
  String get selfTestHeadersOk => 'En-têtes publics corrects.';

  @override
  String get selfTestChecklist => 'Checklist OWASP à revoir.';

  @override
  String get selfTestFailed => 'Échec du contrôle.';

  @override
  String get setupDeepSeek =>
      'Recommandé pour commencer : DeepSeek est peu coûteux et les nouveaux comptes reçoivent des crédits gratuits. Créez votre clé gratuite à l\'adresse ci-dessous, puis collez-la ici une fois. Je ne peux pas créer le compte pour vous.';

  @override
  String get daybreakHelp =>
      'Daybreak est le plugin de cyberdéfense d\'OpenAI pour Codex. Limite honnête : il tourne localement sur un ordinateur, sans adresse publique sur internet, donc pas de connexion directe depuis le téléphone. Si vous avez votre propre pont HTTP, collez son adresse et son jeton, puis touchez ajouter et tester.';

  @override
  String get malwarebytesHelp =>
      'Malwarebytes vérifie si un lien, un e-mail, un téléphone ou un domaine est connu pour des arnaques ou du phishing. L\'adresse est déjà remplie, sans compte ni clé : touchez ajouter et tester. Limite honnête : cela ne scanne ni ne nettoie votre téléphone ; cela vérifie seulement ce que vous partagez.';

  @override
  String get privacyHawkHelp =>
      'PrivacyHawk montre quelles entreprises détiennent vos données personnelles et peut leur demander de les supprimer. L\'adresse est déjà remplie, mais il faut un compte PrivacyHawk avec connexion OAuth (Google ou Apple). Jarvinho n\'a pas encore de fenêtre de connexion : collez un jeton d\'accès OAuth si vous en avez un, sinon le test automatique dira que la connexion est requise.';
}
