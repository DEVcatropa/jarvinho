// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Jarvinho';

  @override
  String get navChat => 'Chat';

  @override
  String get navGithub => 'GitHub';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get chatHint => 'Escribe un mensaje…';

  @override
  String get chatEmpty =>
      'Pregúntame por tu código, tus builds o tus pull requests.';

  @override
  String get send => 'Enviar';

  @override
  String get listen => 'Hablar';

  @override
  String get stopListening => 'Dejar de escuchar';

  @override
  String get speakReplies => 'Leer las respuestas en voz alta';

  @override
  String get copyAnswer => 'Copiar respuesta';

  @override
  String get answerCopied => 'Copiado';

  @override
  String get copyAnswerFailed => 'No se pudo copiar la respuesta';

  @override
  String get clearHistory => 'Borrar historial';

  @override
  String get clearHistoryConfirm =>
      '¿Borrar todos los mensajes guardados en este dispositivo? No se puede deshacer.';

  @override
  String get historyCleared => 'Historial borrado.';

  @override
  String get regenerateAnswer => 'Regenerar respuesta';

  @override
  String get explainError => 'Explicar error';

  @override
  String get explainErrorDetected => 'Eso parece un error.';

  @override
  String explainErrorAsk(String error) {
    return 'Explica este error con palabras simples: qué lo causó, dónde mirar primero y cómo corregirlo, con un ejemplo corto si ayuda. No repitas valores privados de él.\n\n$error';
  }

  @override
  String get settingsSpeechSpeed => 'Velocidad de la voz';

  @override
  String get speechSpeedSlow => 'Lenta';

  @override
  String get speechSpeedNormal => 'Normal';

  @override
  String get speechSpeedFast => 'Rápida';

  @override
  String get voiceUnavailable =>
      'La entrada de voz no está disponible en este dispositivo.';

  @override
  String get thinking => 'Pensando…';

  @override
  String errorMessage(String message) {
    return 'Error: $message';
  }

  @override
  String get noProviderConfigured =>
      'Primero configura un proveedor de IA en Ajustes.';

  @override
  String get settingsProvider => 'Proveedor de IA';

  @override
  String get settingsModel => 'Modelo';

  @override
  String get settingsApiKey => 'Clave de API';

  @override
  String get settingsApiKeyHint => 'Se guarda solo en este dispositivo';

  @override
  String get settingsOllamaUrl => 'Dirección de Ollama';

  @override
  String get settingsOllamaUrlHint => 'Por ejemplo http://192.168.0.10:11434';

  @override
  String get settingsGithubToken => 'Token de GitHub (solo lectura)';

  @override
  String get settingsRepos => 'Repositorios';

  @override
  String get settingsReposHint => 'dueño/repo, separados por comas';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get settingsLanguageSystem => 'Predeterminado del sistema';

  @override
  String get settingsMoreLanguages => 'Más idiomas…';

  @override
  String get settingsSave => 'Guardar';

  @override
  String get settingsSaved => 'Ajustes guardados.';

  @override
  String get invalidUrl =>
      'Usa HTTPS. HTTP simple solo funciona con una dirección de la red local y la opción de Wi-Fi activada.';

  @override
  String invalidRepo(String repo) {
    return 'Repositorio no válido: $repo';
  }

  @override
  String get langPackDownloading => 'Descargando el paquete de idioma…';

  @override
  String langPackFailed(String locale) {
    return 'No se pudo cargar el paquete de idioma $locale. Se usará inglés.';
  }

  @override
  String langPackInstalled(String name) {
    return 'Paquete de idioma instalado: $name';
  }

  @override
  String get langPackPrompt => 'Elige un idioma para descargar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get githubNoRepos => 'Añade repositorios en Ajustes para verlos aquí.';

  @override
  String get githubRefresh => 'Actualizar';

  @override
  String githubOpenPrs(int count) {
    return 'Pull requests abiertos: $count';
  }

  @override
  String get githubNoPrs => 'No hay pull requests abiertos.';

  @override
  String githubLastRun(String status) {
    return 'Último build: $status';
  }

  @override
  String get githubNoRuns => 'Aún no hay builds.';

  @override
  String get githubSummarize => 'Resumir con IA';

  @override
  String get runSuccess => 'correcto';

  @override
  String get runFailure => 'fallido';

  @override
  String get runInProgress => 'en curso';

  @override
  String get runCancelled => 'cancelado';

  @override
  String get privacyTagline =>
      'Solo lectura. Tus claves se quedan en tu dispositivo. Sin servidor.';

  @override
  String get demoReply =>
      'Modo demostración: esta es una respuesta de ejemplo. Abre Ajustes y elige una IA (Claude, OpenAI, un servidor compatible u Ollama) para recibir respuestas reales.';

  @override
  String get providerDemo => 'Demostración (sin clave)';

  @override
  String get providerCompatible =>
      'Compatible con OpenAI (OpenRouter, LM Studio, Groq…)';

  @override
  String get settingsBaseUrl => 'Dirección del servidor (URL base)';

  @override
  String get settingsBaseUrlHint => 'Por ejemplo https://openrouter.ai/api/v1';

  @override
  String get settingsAllowLanHttp =>
      'Permitir conexiones sin cifrar en mi red Wi-Fi';

  @override
  String get settingsAllowLanHttpHint =>
      'Solo para direcciones locales como 192.168.x.x o 10.x.x.x';

  @override
  String get settingsTestConnection => 'Probar conexión';

  @override
  String get connectionOk => 'La conexión funciona.';

  @override
  String get securityCheck => 'Prueba de seguridad';

  @override
  String get checkSite => 'Sitio web';

  @override
  String get checkSystem => 'Sistema o aplicación';

  @override
  String get checkComputer => 'Computadora';

  @override
  String get checkPhone => 'Teléfono';

  @override
  String get checkSiteHint => 'ejemplo.com';

  @override
  String get checkSiteInvalid =>
      'Escribe la dirección de un sitio público, como ejemplo.com.';

  @override
  String get checkPermission =>
      'Es mío, o tengo permiso por escrito para probarlo';

  @override
  String get checkSiteNote =>
      'La dirección va a HTTP Observatory, servicio gratuito de Mozilla, que solo lee lo que el sitio muestra a todos y no ataca nada.';

  @override
  String get checkDeviceNote =>
      'Jarvinho no puede analizar el dispositivo por sí solo. Hace preguntas y señala los puntos débiles. Nunca escribas contraseñas ni claves.';

  @override
  String get checkStart => 'Empezar';

  @override
  String checkSiteAsk(String host) {
    return 'Prueba de seguridad del sitio $host. Explica cada punto débil con palabras sencillas, del más grave al menos grave, y cómo corregirlo.';
  }

  @override
  String checkDeviceAsk(String target) {
    return 'Prueba de seguridad: $target. Es mío o tengo permiso. Haz una pregunta corta a la vez, ocho como máximo, nunca sobre contraseñas o claves. Después enumera los puntos débiles, del más grave al menos grave, y cómo corregir cada uno.';
  }

  @override
  String checkResult(String host, String grade, int passed, int total) {
    return '$host: nota $grade, $passed de $total comprobaciones superadas.';
  }

  @override
  String get checkFailed =>
      'No se pudo comprobar este sitio. Revisa la dirección y que el sitio esté en línea, e inténtalo de nuevo en un minuto.';

  @override
  String get githubSummarizePr => 'Resumir este pull request';

  @override
  String githubPrSummaryTitle(String repo, int number) {
    return 'Resumen de $repo #$number';
  }

  @override
  String voiceCommandPullRequest(int number) {
    return 'Abriendo GitHub: pull request #$number.';
  }

  @override
  String get buildFailedTitle => 'Build falló';

  @override
  String buildFailedCount(int count) {
    return '$count repo(s) con build fallando. Toca uno para oír el motivo.';
  }

  @override
  String get navInterview => 'Entrevista';

  @override
  String get interviewIntro =>
      'Practica una entrevista técnica: elige un tema y un nivel, responde cada pregunta escribiendo o hablando y recibe una corrección y una nota.';

  @override
  String get interviewTopic => 'Tema';

  @override
  String get interviewTopicHint => 'O escribe tu propio tema';

  @override
  String get interviewLevel => 'Nivel';

  @override
  String get interviewLevelBeginner => 'Principiante';

  @override
  String get interviewLevelIntermediate => 'Intermedio';

  @override
  String get interviewLevelAdvanced => 'Avanzado';

  @override
  String get interviewTopicFlutter => 'Dart y Flutter';

  @override
  String get interviewTopicAlgorithms => 'Algoritmos';

  @override
  String get interviewTopicDatabases => 'Bases de datos';

  @override
  String get interviewTopicSystemDesign => 'Diseño de sistemas';

  @override
  String get interviewTopicWeb => 'Desarrollo web';

  @override
  String get interviewTopicMobile => 'Desarrollo móvil';

  @override
  String interviewQuestion(int count) {
    return 'Pregunta $count';
  }

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) {
    return '$files archivos cambiados, +$additions −$deletions líneas';
  }

  @override
  String get interviewAnswerHint => 'Escribe tu respuesta…';

  @override
  String get interviewSubmitAnswer => 'Enviar respuesta';

  @override
  String get interviewYourAnswer => 'Tu respuesta';

  @override
  String get interviewFeedback => 'Corrección';

  @override
  String interviewScore(int score) {
    return 'Nota: $score/10';
  }

  @override
  String get githubPrNeedsToken =>
      'No pude leer este pull request. Si el repositorio es privado, añade un token de GitHub en Ajustes.';

  @override
  String get githubPrRateLimited =>
      'GitHub pidió esperar un poco. Espera un minuto e inténtalo de nuevo.';

  @override
  String get githubPrSummaryFailed =>
      'No pude resumir este pull request. Revisa tu conexión e inténtalo de nuevo.';

  @override
  String get compareModels => 'Comparar modelos';

  @override
  String get compareHint =>
      'Cada IA recibe solo esta pregunta, sin el historial del chat.';

  @override
  String get compareQuestion => 'Pregunta';

  @override
  String get compareAsk => 'Preguntar a todas';

  @override
  String get compareUseAnswer => 'Usar esta respuesta';

  @override
  String get compareOnlyOne =>
      'Solo hay una IA configurada. Añade otra en Ajustes para comparar respuestas.';

  @override
  String get compareFailed => 'Esta IA no respondió.';

  @override
  String get promptLibrary => 'Biblioteca de prompts';

  @override
  String get promptLibraryDev => 'Desarrollo';

  @override
  String get promptLibrarySecurity => 'Seguridad';

  @override
  String get promptLibraryMine => 'Mis prompts';

  @override
  String get promptAdd => 'Añadir prompt';

  @override
  String get promptName => 'Nombre';

  @override
  String get promptText => 'Texto del prompt';

  @override
  String get promptSave => 'Guardar';

  @override
  String get promptDelete => 'Eliminar prompt';

  @override
  String get promptLibrarySecurityNote =>
      'Los prompts de seguridad funcionan con la base de conocimiento de seguridad sin conexión de la app.';

  @override
  String get buildExplain => '¿Por qué falló?';

  @override
  String get buildAllPassing => 'Todos los builds están pasando.';

  @override
  String get interviewNextQuestion => 'Siguiente pregunta';

  @override
  String get interviewEnd => 'Terminar y resumir';

  @override
  String get interviewSummary => 'Resumen';

  @override
  String interviewAverageScore(String score) {
    return 'Nota media: $score/10';
  }

  @override
  String interviewAnsweredCount(int count) {
    return 'Preguntas respondidas: $count';
  }

  @override
  String get interviewNewPractice => 'Nueva práctica';

  @override
  String get cameraCode => 'Escanear código';

  @override
  String get cameraCodeAsk =>
      'Lee el código de esta foto, transcríbelo, explica qué hace y señala errores o mejoras.';

  @override
  String get orchestrator => 'Equipo de robots';

  @override
  String get orchestratorHint =>
      'El coordinador planifica, el especialista ejecuta, el verificador comprueba.';

  @override
  String get orchestratorTask => 'Describe la tarea';

  @override
  String get orchestratorRun => 'Orquestar';

  @override
  String get roleCoordinator => 'Coordinador';

  @override
  String get roleSpecialist => 'Especialista';

  @override
  String get roleVerifier => 'Verificador';

  @override
  String get voiceCommandBuilds => 'Abriendo GitHub para revisar los builds.';

  @override
  String get voiceCommandNothingToRegenerate =>
      'Aún no hay una respuesta para regenerar.';

  @override
  String get voiceCommandExplainErrorNeedText =>
      'Pega primero el error y luego di \"explica este error\" otra vez.';

  @override
  String voiceCommandPromptLoaded(String name) {
    return 'Prompt \"$name\" cargado. Complétalo y envíalo.';
  }

  @override
  String voiceCommandPromptNotFound(String name) {
    return 'No se encontró ningún prompt llamado \"$name\". Abre la biblioteca de prompts para ver los nombres.';
  }

  @override
  String get navLab => 'Laboratorio de Defensa';

  @override
  String get labIntro =>
      'Un rincón de entrenamiento defensivo: aprende cómo funcionan los patrones comunes de vulnerabilidad y cómo la corrección los detiene. Solo uso autorizado, solo datos sintéticos, y nada aquí ejecuta un payload.';

  @override
  String get labAupTitle => 'Uso aceptable';

  @override
  String get labAupBody =>
      'Usaré este laboratorio solo para aprender defensa, solo con los datos sintéticos proporcionados, y nunca contra sistemas que no son míos o que no tengo permiso escrito para probar. Entiendo que las acciones se registran en la lista de auditoría.';

  @override
  String get labAupAccept => 'Acepto';

  @override
  String labAupAccepted(String date) {
    return 'Aceptado el $date. Guardado en este dispositivo.';
  }

  @override
  String get labLocked =>
      'Acepta la política de uso aceptable para desbloquear el laboratorio.';

  @override
  String get labSyntheticTitle => 'Solo datos sintéticos';

  @override
  String get labSyntheticBody =>
      'Cada registro siguiente fue inventado en este dispositivo. Nunca escribas datos personales reales, credenciales reales ni datos de producción en el laboratorio.';

  @override
  String get labRegenerate => 'Regenerar datos sintéticos';

  @override
  String get labScenariosTitle => 'Simulación de patrones';

  @override
  String get labScenariosBody =>
      'Cada escenario describe un patrón de vulnerabilidad en palabras y cuenta cuántos registros sintéticos alcanzaría, con la defensa activada o no. El patrón nunca se ejecuta.';

  @override
  String get labPatternLabel => 'Patrón';

  @override
  String get labDefenseLabel => 'Defensa';

  @override
  String get labDefenseToggle => 'Defensa activada';

  @override
  String get labSimulate => 'Simular';

  @override
  String labResultBlocked(int total) {
    return 'Bloqueado: 0 de $total registros sintéticos alcanzados.';
  }

  @override
  String labResultExposed(int exposed, int total) {
    return 'Expuesto: se alcanzarían $exposed de $total registros sintéticos. Activa la defensa y simula otra vez.';
  }

  @override
  String get labIsolationTitle => 'Comprobación de aislamiento';

  @override
  String get labIsolationBody =>
      'Las mismas protecciones que un laboratorio completo (docs/SECURITY_LAB.md), comprobadas aquí: política aceptada, datos sintéticos, sin red, sin payloads, auditoría activada.';

  @override
  String get labIsolationCheck => 'Ejecutar comprobación de aislamiento';

  @override
  String get labCheckAup => 'Política de uso aceptable aceptada';

  @override
  String get labCheckSynthetic => 'Solo datos sintéticos';

  @override
  String get labCheckNoNetwork => 'El laboratorio no usa la red';

  @override
  String get labCheckNoPayloads => 'Patrones descritos, nunca ejecutados';

  @override
  String get labCheckAudit => 'Auditoría activada';

  @override
  String get labAuditTitle => 'Eventos de auditoría';

  @override
  String get labAuditEmpty => 'Aún no hay eventos del laboratorio.';

  @override
  String get labEventAup => 'Política de uso aceptable aceptada';

  @override
  String get labEventSimulation => 'Simulación ejecutada';

  @override
  String get labEventRegenerated => 'Datos sintéticos regenerados';

  @override
  String get labEventIsolation => 'Comprobación de aislamiento ejecutada';

  @override
  String get labDocsNote =>
      '¿Vas a ejecutar tu propio laboratorio completo? docs/SECURITY_LAB.md del proyecto describe la arquitectura: un borde HTTPS (solo puertos 80/443), red interna aislada sin salida, OAuth2/OIDC con MFA, aceptación de uso, solo datos sintéticos y auditoría persistente.';

  @override
  String get guideTitle => 'Guía para principiantes';

  @override
  String get guideWelcomeTitle => 'Bienvenido a Jarvinho';

  @override
  String get guideWelcomeBody =>
      'Jarvinho es un ayudante amable que habla con la IA que elijas, por texto o voz. Esta guía corta lo explica todo en palabras simples. Puedes reabrirla cuando quieras con el botón ?.';

  @override
  String get guideWhatTitle => 'Qué hace esta aplicación';

  @override
  String get guideWhatBody =>
      'Haz preguntas, pega código o un error, fotografía código, revisa tus proyectos de GitHub y practica entrevistas. Las respuestas pueden leerse en voz alta. Tus claves quedan en tu dispositivo; no hay servidor de Jarvinho.';

  @override
  String get guideTabsTitle => 'Las pestañas de abajo';

  @override
  String get guideTabsBody =>
      'Chat: habla con la IA. Entrevista: practica entrevistas de trabajo. GitHub: ve tus proyectos, pull requests y builds. Laboratorio de Defensa: entrenamiento de seguridad seguro con datos sintéticos. Ajustes: elige tu IA, idioma y voz.';

  @override
  String get guideFeaturesTitle => 'Botones útiles en el Chat';

  @override
  String get guideFeaturesBody =>
      'Cámara: fotografía código y pregunta. Biblioteca de prompts: preguntas listas. Comparar: pregunta lo mismo a todas las IA configuradas. Equipo de robots: varias IA planifican, hacen y revisan una tarea. Escudo: revisión de seguridad. Altavoz: leer respuestas en voz alta o no.';

  @override
  String get guideAiTitle => 'IA, proveedor y clave API';

  @override
  String get guideAiBody =>
      'La IA es el programa inteligente que responde. Un proveedor es la empresa que lo ejecuta (por ejemplo Anthropic, OpenAI o Google), o tu computadora con Ollama. Una clave API es una contraseña secreta que prueba que la cuenta es tuya. El modo demo no necesita clave. Nunca compartas tu clave.';

  @override
  String get guidePlainTitle => 'Código en palabras simples';

  @override
  String get guidePlainBody =>
      'Pega código, fotografíalo o díctalo y di \"explica este código\". Jarvinho responde en palabras cotidianas: qué hace, qué necesita, qué puedes hacer después y las palabras difíciles explicadas. El modo principiante en Ajustes mantiene respuestas simples; viene activado.';

  @override
  String get guideVoiceTitle => 'Comandos de voz';

  @override
  String get guideVoiceBody =>
      'Toca el micrófono y di, en portugués o inglés:\n• \"abre o guia\" / \"open guide\"\n• \"explica esse código\" / \"explain this code\"\n• \"explica esse erro\" / \"explain this error\"\n• \"abre as configurações\" / \"open settings\"\n• \"verifica os builds\" / \"check the builds\"\n• \"resume o PR 28\" / \"summarize PR 28\"\n• \"abre a câmera\" / \"open the camera\"\n• \"para de falar\" / \"stop speaking\"\nTodo lo demás se envía como mensaje normal.';

  @override
  String get guideGlossaryTitle => 'Palabras que puedes ver';

  @override
  String get guideGlossaryPr =>
      'PR (pull request): un cambio propuesto para un proyecto, esperando revisión antes de formar parte de él.';

  @override
  String get guideGlossaryBuild =>
      'Build: convertir código en una aplicación o programa que funciona, comprobando que compila sin errores.';

  @override
  String get guideGlossaryCi =>
      'CI (integración continua): comprobaciones automáticas en cada cambio, como pruebas y builds, para encontrar problemas pronto.';

  @override
  String get guideGlossaryToken =>
      'Token: una clave secreta que una aplicación usa para probar quién es, como el token de GitHub en Ajustes. Trátalo como una contraseña.';

  @override
  String get guideGlossaryRepo =>
      'Repositorio (repo): la carpeta donde vive un proyecto en GitHub, con su código e historial. Se escribe dueño/nombre.';

  @override
  String get guideStart => 'Empezar a usar Jarvinho';

  @override
  String get settingsBeginnerMode => 'Modo principiante (lenguaje simple)';

  @override
  String get settingsBeginnerModeHint =>
      'Las respuestas usan palabras cotidianas y explican términos técnicos. Activado por defecto.';

  @override
  String get plainCodeDetected => 'Eso parece código.';

  @override
  String get plainCodeExplain => 'Explicar en palabras simples';

  @override
  String plainCodeAsk(String code) {
    return 'Explica este código a un principiante total, en palabras cotidianas, exactamente con estas secciones:\n1. Qué hace\n2. Qué pide o necesita (entradas, archivos, permisos, lo que espera)\n3. Qué puedes hacer / próximos pasos\n4. Palabras explicadas (un glosario pequeño de las palabras técnicas)\nNo repitas secretos ni valores privados del código.\n\n$code';
  }

  @override
  String get plainCameraCodeAsk =>
      'Lee el código de esta foto y explícalo a un principiante total en palabras cotidianas, exactamente con estas secciones: 1. Qué hace 2. Qué pide o necesita 3. Qué puedes hacer / próximos pasos 4. Palabras explicadas (glosario pequeño). No repitas secretos ni valores privados.';

  @override
  String get voiceCommandExplainCodeNeedText =>
      'Pega o dicta primero el código y luego di \"explica este código\" otra vez.';

  @override
  String get menuTitle => '¿Qué puedo hacer por ti?';

  @override
  String get menuSubtitle =>
      'Toca una cosa, o di \"abre el menú\" cuando quieras.';

  @override
  String get setupTitle => 'Configurar una IA';

  @override
  String get setupIntro =>
      'Yo hago la configuración. Elige demo, Ollama o pega una clave una vez. No puedo crear cuentas ni claves por ti.';

  @override
  String get setupDemo => 'Empezar con demo';

  @override
  String get setupOllama => 'Usar Ollama en mi computadora';

  @override
  String get setupCloud =>
      'IA en la nube: crea una clave gratis y pégala aquí una vez.';

  @override
  String get setupPasteKey => 'Pega tu clave aquí';

  @override
  String get setupSaveTest => 'Guardar y probar';

  @override
  String get setupDone => '¡Listo! Tu IA está configurada y probada.';

  @override
  String get setupFailed => 'Todavía no funcionó.';

  @override
  String get settingsNaturalVoice => 'Voz natural automática.';

  @override
  String get settingsPersonality => 'Personalidad sarcástica';

  @override
  String get mcpTitle => 'Conectores MCP';

  @override
  String get mcpIntro =>
      'Añade un servidor MCP por HTTP; lo pruebo automáticamente.';

  @override
  String get mcpName => 'Nombre';

  @override
  String get mcpAddTest => 'Añadir y probar';

  @override
  String get mcpOk => '¡Conectado! Herramientas:';

  @override
  String get mcpFailed => 'No pude conectar.';

  @override
  String get firecrawlHelp =>
      'Firecrawl lee sitios web para la IA: scrape convierte una página en texto limpio, search busca páginas desde una pregunta y crawl lee muchas páginas de un sitio. La dirección ya está completa. Pega tu clave de API de Firecrawl (créala en firecrawl.dev/app/api-keys) o prueba sin clave: scrape y search son gratis con límites, crawl necesita clave.';

  @override
  String get firecrawlApiKey =>
      'Clave de API de Firecrawl (opcional para probar)';

  @override
  String get firecrawlTryInput => 'Dirección de la página o pregunta';

  @override
  String get firecrawlResearch => 'Investigar con fuentes';

  @override
  String get firecrawlDomains => 'Dominios permitidos (opcional)';

  @override
  String get firecrawlLimitReached => 'Límite diario de Firecrawl alcanzado.';

  @override
  String get firecrawlSources => 'Fuentes:';

  @override
  String get firecrawlSavedMemory =>
      'Guardado en la memoria de este dispositivo.';

  @override
  String get selfTestTitle => 'Probar mi sistema';

  @override
  String get selfTestIntro => 'Solo comprobaciones seguras de tu sistema.';

  @override
  String get selfTestDomain => 'Tu dominio';

  @override
  String get selfTestOwn => 'Es mi sistema o tengo permiso';

  @override
  String get selfTestRun => 'Ejecutar comprobaciones';

  @override
  String get selfTestGate => 'Escribe tu dominio y confirma.';

  @override
  String get selfTestHeadersOk => 'Cabeceras públicas bien.';

  @override
  String get selfTestChecklist => 'Lista OWASP para revisar.';

  @override
  String get selfTestFailed => 'Comprobación falló.';

  @override
  String get setupDeepSeek =>
      'Recomendado para empezar: DeepSeek es económico y las cuentas nuevas reciben créditos gratis. Crea tu clave gratuita en la dirección de abajo y pégala aquí una vez. No puedo crear la cuenta por ti.';

  @override
  String get daybreakHelp =>
      'Daybreak es el plugin de ciberdefensa de OpenAI para Codex. Límite honesto: corre localmente en un ordenador y no tiene dirección pública en internet, así que no conecta directo desde el teléfono. Si tienes tu propio puente HTTP, pega su dirección y token y toca añadir y probar.';

  @override
  String get malwarebytesHelp =>
      'Malwarebytes comprueba si un enlace, correo, teléfono o dominio es conocido por estafas o phishing. La dirección ya está completa y no necesita cuenta ni clave: toca añadir y probar. Límite honesto: no escanea ni limpia tu teléfono; solo comprueba lo que compartas.';

  @override
  String get privacyHawkHelp =>
      'PrivacyHawk muestra qué empresas tienen tus datos personales y puede pedir que los borren. La dirección ya está completa, pero necesita una cuenta PrivacyHawk con inicio de sesión OAuth (Google o Apple). Jarvinho aún no tiene ventana de inicio de sesión: pega un token de acceso OAuth si tienes uno; si no, la prueba automática dirá que hace falta iniciar sesión.';
}
