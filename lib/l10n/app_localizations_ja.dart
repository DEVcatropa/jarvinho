// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Jarvinho';

  @override
  String get navChat => 'チャット';

  @override
  String get navGithub => 'GitHub';

  @override
  String get navSettings => '設定';

  @override
  String get chatHint => 'メッセージを入力…';

  @override
  String get chatEmpty => 'コード、ビルド、プルリクエストについて聞いてください。';

  @override
  String get send => '送信';

  @override
  String get listen => '話す';

  @override
  String get stopListening => '聞き取りを停止';

  @override
  String get speakReplies => '返答を読み上げる';

  @override
  String get copyAnswer => '回答をコピー';

  @override
  String get answerCopied => 'コピーしました';

  @override
  String get copyAnswerFailed => '回答をコピーできませんでした';

  @override
  String get clearHistory => '履歴を削除';

  @override
  String get clearHistoryConfirm => 'このデバイスに保存されたメッセージをすべて削除しますか？元に戻せません。';

  @override
  String get historyCleared => '履歴を削除しました。';

  @override
  String get regenerateAnswer => '回答を再生成';

  @override
  String get explainError => 'エラーを説明';

  @override
  String get explainErrorDetected => 'エラーのようです。';

  @override
  String explainErrorAsk(String error) {
    return 'このエラーを簡単な言葉で説明してください。原因、最初に確認する場所、修正方法を、役立つ場合は短い例とともに。含まれる非公開の値は繰り返さないでください。\n\n$error';
  }

  @override
  String get settingsSpeechSpeed => '音声の速度';

  @override
  String get speechSpeedSlow => '遅い';

  @override
  String get speechSpeedNormal => '普通';

  @override
  String get speechSpeedFast => '速い';

  @override
  String get voiceUnavailable => 'このデバイスでは音声入力を利用できません。';

  @override
  String get thinking => '考え中…';

  @override
  String errorMessage(String message) {
    return 'エラー: $message';
  }

  @override
  String get noProviderConfigured => 'まず設定で AI プロバイダーを設定してください。';

  @override
  String get settingsProvider => 'AI プロバイダー';

  @override
  String get settingsModel => 'モデル';

  @override
  String get settingsApiKey => 'API キー';

  @override
  String get settingsApiKeyHint => 'このデバイスにのみ保存されます';

  @override
  String get settingsOllamaUrl => 'Ollama のアドレス';

  @override
  String get settingsOllamaUrlHint => '例: http://192.168.0.10:11434';

  @override
  String get settingsGithubToken => 'GitHub トークン（読み取り専用）';

  @override
  String get settingsRepos => 'リポジトリ';

  @override
  String get settingsReposHint => 'owner/repo をカンマ区切りで';

  @override
  String get settingsLanguage => '言語';

  @override
  String get settingsLanguageSystem => 'システムの既定';

  @override
  String get settingsMoreLanguages => 'その他の言語…';

  @override
  String get settingsSave => '保存';

  @override
  String get settingsSaved => '設定を保存しました。';

  @override
  String get invalidUrl =>
      'HTTPS を使用してください。HTTP はローカルネットワーク内のアドレスで、Wi-Fi のオプションをオンにした場合のみ使えます。';

  @override
  String invalidRepo(String repo) {
    return '無効なリポジトリ: $repo';
  }

  @override
  String get langPackDownloading => '言語パックをダウンロード中…';

  @override
  String langPackFailed(String locale) {
    return '$locale の言語パックを読み込めませんでした。英語を使用します。';
  }

  @override
  String langPackInstalled(String name) {
    return '言語パックをインストールしました: $name';
  }

  @override
  String get langPackPrompt => 'ダウンロードする言語を選択';

  @override
  String get cancel => 'キャンセル';

  @override
  String get githubNoRepos => '設定でリポジトリを追加すると、ここに表示されます。';

  @override
  String get githubRefresh => '更新';

  @override
  String githubOpenPrs(int count) {
    return 'オープンなプルリクエスト: $count';
  }

  @override
  String get githubNoPrs => 'オープンなプルリクエストはありません。';

  @override
  String githubLastRun(String status) {
    return '最新のビルド: $status';
  }

  @override
  String get githubNoRuns => 'まだビルドはありません。';

  @override
  String get githubSummarize => 'AI で要約';

  @override
  String get runSuccess => '成功';

  @override
  String get runFailure => '失敗';

  @override
  String get runInProgress => '実行中';

  @override
  String get runCancelled => 'キャンセル済み';

  @override
  String get privacyTagline => '読み取り専用。キーはこのデバイスにのみ保存されます。サーバーはありません。';

  @override
  String get demoReply =>
      'デモモード: これはサンプルの返答です。設定を開いて AI（Claude、OpenAI、互換サーバー、Ollama）を選ぶと、実際の返答が得られます。';

  @override
  String get providerDemo => 'デモ（キー不要）';

  @override
  String get providerCompatible => 'OpenAI 互換（OpenRouter、LM Studio、Groq など）';

  @override
  String get settingsBaseUrl => 'サーバーのアドレス（ベース URL）';

  @override
  String get settingsBaseUrlHint => '例: https://openrouter.ai/api/v1';

  @override
  String get settingsAllowLanHttp => 'Wi-Fi ネットワーク内での暗号化されていない接続を許可する';

  @override
  String get settingsAllowLanHttpHint => '192.168.x.x や 10.x.x.x などのローカルアドレスのみ';

  @override
  String get settingsTestConnection => '接続をテスト';

  @override
  String get connectionOk => '接続できました。';

  @override
  String get securityCheck => 'セキュリティ診断';

  @override
  String get checkSite => 'ウェブサイト';

  @override
  String get checkSystem => 'システムまたはアプリ';

  @override
  String get checkComputer => 'パソコン';

  @override
  String get checkPhone => 'スマートフォン';

  @override
  String get checkSiteHint => 'example.com';

  @override
  String get checkSiteInvalid => 'example.com のような公開サイトのアドレスを入力してください。';

  @override
  String get checkPermission => '自分のもの、または書面で診断の許可を得ています';

  @override
  String get checkSiteNote =>
      'アドレスは Mozilla の無料サービス HTTP Observatory に送られます。公開されている情報だけを読み取り、攻撃はしません。';

  @override
  String get checkDeviceNote =>
      'Jarvinho は端末を自動でスキャンできません。質問をして弱点を示します。パスワードやキーは絶対に入力しないでください。';

  @override
  String get checkStart => '開始';

  @override
  String checkSiteAsk(String host) {
    return 'ウェブサイト $host のセキュリティ診断。弱点を重大な順に、やさしい言葉で説明し、直し方も教えてください。';
  }

  @override
  String checkDeviceAsk(String target) {
    return 'セキュリティ診断：$target。自分のもの、または許可を得ています。短い質問を一つずつ、最大八つまでしてください。パスワードやキーは聞かないでください。その後、弱点を重大な順に挙げ、それぞれの直し方を教えてください。';
  }

  @override
  String checkResult(String host, String grade, int passed, int total) {
    return '$host：評価 $grade、$total 項目中 $passed 項目に合格。';
  }

  @override
  String get checkFailed =>
      'このサイトを確認できませんでした。アドレスとサイトの稼働を確かめ、1 分後にもう一度お試しください。';

  @override
  String get githubSummarizePr => 'このプルリクエストを要約';

  @override
  String githubPrSummaryTitle(String repo, int number) {
    return '$repo #$number の要約';
  }

  @override
  String voiceCommandPullRequest(int number) {
    return 'GitHubを開きます: pull request #$number。';
  }

  @override
  String get buildFailedTitle => 'ビルド失敗';

  @override
  String buildFailedCount(int count) {
    return '失敗中のビルドが$count件あります。タップすると理由を聞けます。';
  }

  @override
  String get navInterview => '面接';

  @override
  String get interviewIntro =>
      '技術面接の練習です。テーマとレベルを選び、各質問に文字入力か音声で答えると、添削とスコアが返ります。';

  @override
  String get interviewTopic => 'テーマ';

  @override
  String get interviewTopicHint => 'または自分のテーマを入力';

  @override
  String get interviewLevel => 'レベル';

  @override
  String get interviewLevelBeginner => '初級';

  @override
  String get interviewLevelIntermediate => '中級';

  @override
  String get interviewLevelAdvanced => '上級';

  @override
  String get interviewTopicFlutter => 'Dart と Flutter';

  @override
  String get interviewTopicAlgorithms => 'アルゴリズム';

  @override
  String get interviewTopicDatabases => 'データベース';

  @override
  String get interviewTopicSystemDesign => 'システム設計';

  @override
  String get interviewTopicWeb => 'Web開発';

  @override
  String get interviewTopicMobile => 'モバイル開発';

  @override
  String interviewQuestion(int count) {
    return '質問 $count';
  }

  @override
  String githubPrFilesChanged(int files, int additions, int deletions) {
    return '$files ファイル変更、+$additions −$deletions 行';
  }

  @override
  String get interviewAnswerHint => '回答を入力…';

  @override
  String get interviewSubmitAnswer => '回答を送信';

  @override
  String get interviewYourAnswer => 'あなたの回答';

  @override
  String get interviewFeedback => 'フィードバック';

  @override
  String interviewScore(int score) {
    return 'スコア: $score/10';
  }

  @override
  String get githubPrNeedsToken =>
      'このプルリクエストを読めませんでした。非公開リポジトリの場合は、設定で GitHub トークンを追加してください。';

  @override
  String get githubPrRateLimited =>
      'GitHub から少し待つよう求められました。1 分待ってからもう一度お試しください。';

  @override
  String get githubPrSummaryFailed =>
      'このプルリクエストを要約できませんでした。接続を確認してもう一度お試しください。';

  @override
  String get compareModels => 'モデルを比較';

  @override
  String get compareHint => '各AIにはチャット履歴なしで、この質問だけが送られます。';

  @override
  String get compareQuestion => '質問';

  @override
  String get compareAsk => 'すべてに聞く';

  @override
  String get compareUseAnswer => 'この回答を使う';

  @override
  String get compareOnlyOne => '設定済みのAIは1つだけです。回答を比べるには、設定でもう1つ追加してください。';

  @override
  String get compareFailed => 'このAIは回答しませんでした。';

  @override
  String get promptLibrary => 'プロンプトライブラリ';

  @override
  String get promptLibraryDev => '開発';

  @override
  String get promptLibrarySecurity => 'セキュリティ';

  @override
  String get promptLibraryMine => 'マイプロンプト';

  @override
  String get promptAdd => 'プロンプトを追加';

  @override
  String get promptName => '名前';

  @override
  String get promptText => 'プロンプト本文';

  @override
  String get promptSave => '保存';

  @override
  String get promptDelete => 'プロンプトを削除';

  @override
  String get promptLibrarySecurityNote => 'セキュリティプロンプトはアプリ内蔵のオフライン知識ベースと連携します。';

  @override
  String get buildExplain => 'なぜ失敗した？';

  @override
  String get buildAllPassing => 'すべてのビルドが成功しています。';

  @override
  String get interviewNextQuestion => '次の質問';

  @override
  String get interviewEnd => '終了してまとめる';

  @override
  String get interviewSummary => 'まとめ';

  @override
  String interviewAverageScore(String score) {
    return '平均スコア: $score/10';
  }

  @override
  String interviewAnsweredCount(int count) {
    return '回答した質問: $count';
  }

  @override
  String get interviewNewPractice => '新しい練習';

  @override
  String get cameraCode => 'コードを撮影';

  @override
  String get cameraCodeAsk => 'この写真のコードを読み取り、書き起こして、何をするか説明し、バグや改善点を指摘してください。';

  @override
  String get orchestrator => 'ロボットチーム';

  @override
  String get orchestratorHint => 'コーディネーターが計画し、スペシャリストが実行し、検証者が確認します。';

  @override
  String get orchestratorTask => 'タスクを説明';

  @override
  String get orchestratorRun => 'オーケストレート';

  @override
  String get roleCoordinator => 'コーディネーター';

  @override
  String get roleSpecialist => 'スペシャリスト';

  @override
  String get roleVerifier => '検証者';

  @override
  String get voiceCommandBuilds => 'ビルドを確認するためGitHubを開きます。';

  @override
  String get voiceCommandNothingToRegenerate => '再生成できる回答がまだありません。';

  @override
  String get voiceCommandExplainErrorNeedText =>
      'まずエラーを貼り付けてから、もう一度「このエラーを説明して」と言ってください。';

  @override
  String voiceCommandPromptLoaded(String name) {
    return 'プロンプト「$name」を読み込みました。続きを書いて送信してください。';
  }

  @override
  String voiceCommandPromptNotFound(String name) {
    return '「$name」というプロンプトは見つかりませんでした。プロンプトライブラリで名前を確認してください。';
  }

  @override
  String get navLab => '防御ラボ';

  @override
  String get labIntro =>
      '防御トレーニングのコーナーです。一般的な脆弱性パターンの仕組みと修正方法を学べます。許可された使用のみ、合成データのみで、ペイロードは決して実行されません。';

  @override
  String get labAupTitle => '利用規約';

  @override
  String get labAupBody =>
      'このラボは防御を学ぶためだけに、提供された合成データだけを使い、自分が所有しない、または書面の許可がないシステムに対しては決して使いません。ラボでの操作が下の監査リストに記録されることを理解しています。';

  @override
  String get labAupAccept => '同意します';

  @override
  String labAupAccepted(String date) {
    return '$date に同意しました。このデバイスに保存されています。';
  }

  @override
  String get labLocked => '上の利用規約に同意するとラボが使えます。';

  @override
  String get labSyntheticTitle => '合成データのみ';

  @override
  String get labSyntheticBody =>
      '下のレコードはすべてこのデバイスで作られたものです。実際の個人データ、実際の認証情報、本番データをラボに入力しないでください。';

  @override
  String get labRegenerate => '合成データを再生成';

  @override
  String get labScenariosTitle => 'パターンシミュレーション';

  @override
  String get labScenariosBody =>
      '各シナリオは脆弱性パターンを言葉で説明し、防御のオン／オフで何件の合成レコードに到達するかを数えます。パターンは決して実行されません。';

  @override
  String get labPatternLabel => 'パターン';

  @override
  String get labDefenseLabel => '防御';

  @override
  String get labDefenseToggle => '防御オン';

  @override
  String get labSimulate => 'シミュレーション';

  @override
  String labResultBlocked(int total) {
    return 'ブロックされました：合成レコード $total 件中 0 件に到達。';
  }

  @override
  String labResultExposed(int exposed, int total) {
    return '露出：合成レコード $total 件中 $exposed 件に到達します。防御をオンにして再度シミュレーションしてください。';
  }

  @override
  String get labIsolationTitle => '隔離チェック';

  @override
  String get labIsolationBody =>
      '完全なラボと同じガードレール（docs/SECURITY_LAB.md）をここで確認します：規約同意、合成データ、ネットワークなし、ペイロードなし、監査オン。';

  @override
  String get labIsolationCheck => '隔離チェックを実行';

  @override
  String get labCheckAup => '利用規約に同意済み';

  @override
  String get labCheckSynthetic => '合成データのみ';

  @override
  String get labCheckNoNetwork => 'ラボはネットワークを使いません';

  @override
  String get labCheckNoPayloads => 'パターンは説明のみ、実行されません';

  @override
  String get labCheckAudit => '監査記録オン';

  @override
  String get labAuditTitle => '監査イベント';

  @override
  String get labAuditEmpty => 'ラボのイベントはまだありません。';

  @override
  String get labEventAup => '利用規約に同意';

  @override
  String get labEventSimulation => 'シミュレーション実行';

  @override
  String get labEventRegenerated => '合成データを再生成';

  @override
  String get labEventIsolation => '隔離チェック実行';

  @override
  String get labDocsNote =>
      '自分の完全なラボを運用しますか？プロジェクトの docs/SECURITY_LAB.md にアーキテクチャがあります：HTTPS の入口（80/443 のみ）、外部接続のない隔離内部ネットワーク、MFA 付き OAuth2/OIDC、利用同意、合成データのみ、永続的な監査証跡。';

  @override
  String get guideTitle => '初心者ガイド';

  @override
  String get guideWelcomeTitle => 'Jarvinho へようこそ';

  @override
  String get guideWelcomeBody =>
      'Jarvinho は、選んだ AI とテキストや音声で話せる親しみやすいヘルパーです。この短いガイドですべてを分かりやすく説明します。? ボタンでいつでも開けます。';

  @override
  String get guideWhatTitle => 'このアプリでできること';

  @override
  String get guideWhatBody =>
      '質問したり、コードやエラーを貼ったり、コードを撮影したり、GitHub プロジェクトを確認したり、面接練習ができます。回答は読み上げられます。キーはデバイス内に留まり、Jarvinho のサーバーはありません。';

  @override
  String get guideTabsTitle => '下のタブ';

  @override
  String get guideTabsBody =>
      'チャット：AI と話します。面接：就職面接の練習。GitHub：プロジェクト、プルリクエスト、ビルドを確認。防御ラボ：合成データを使った安全なセキュリティ訓練。設定：AI、言語、音声を選択。';

  @override
  String get guideFeaturesTitle => 'チャットの便利なボタン';

  @override
  String get guideFeaturesBody =>
      'カメラ：コードを撮影して質問。プロンプトライブラリ：用意された質問。比較：設定したすべての AI に同じ質問。ロボットチーム：複数の AI が計画・実行・確認。盾：セキュリティチェック。スピーカー：回答の読み上げオン／オフ。';

  @override
  String get guideAiTitle => 'AI、プロバイダー、API キー';

  @override
  String get guideAiBody =>
      'AI は答える賢いプログラムです。プロバイダーはそれを運用する会社（Anthropic、OpenAI、Google など）か、Ollama を入れた自分のコンピューターです。API キーはアカウントが自分のものだと証明する秘密のパスワードです。デモモードには不要です。キーは誰にも共有しないでください。';

  @override
  String get guidePlainTitle => 'コードを分かりやすく';

  @override
  String get guidePlainBody =>
      'コードを貼る、撮影する、または口述して「このコードを説明して」と言ってください。日常の言葉で答えます：何をするか、何が必要か、次にできること、難しい言葉の説明。設定の初心者モードで回答が分かりやすくなります。最初からオンです。';

  @override
  String get guideVoiceTitle => '音声コマンド';

  @override
  String get guideVoiceBody =>
      'マイクをタップして、ポルトガル語か英語で言ってください：\n•「abre o guia」/「open guide」\n•「explica esse código」/「explain this code」\n•「explica esse erro」/「explain this error」\n•「abre as configurações」/「open settings」\n•「verifica os builds」/「check the builds」\n•「resume o PR 28」/「summarize PR 28」\n•「abre a câmera」/「open the camera」\n•「para de falar」/「stop speaking」\nそれ以外は通常のメッセージとして送られます。';

  @override
  String get guideGlossaryTitle => 'よく見る言葉';

  @override
  String get guideGlossaryPr =>
      'PR（プルリクエスト）：プロジェクトへの変更提案で、取り込まれる前にレビューを待っているもの。';

  @override
  String get guideGlossaryBuild =>
      'ビルド：コードを動くアプリやプログラムに変え、エラーなくコンパイルできるか確認すること。';

  @override
  String get guideGlossaryCi =>
      'CI（継続的インテグレーション）：変更のたびに自動で走るチェック（テストやビルド）で、問題を早く見つけます。';

  @override
  String get guideGlossaryToken =>
      'トークン：アプリが自分を証明するための秘密の鍵で、設定の GitHub トークンのようなもの。パスワードのように扱ってください。';

  @override
  String get guideGlossaryRepo =>
      'リポジトリ（repo）：GitHub 上でプロジェクトが置かれるフォルダーで、コードと履歴を含みます。owner/name と書きます。';

  @override
  String get guideStart => 'Jarvinho を使い始める';

  @override
  String get settingsBeginnerMode => '初心者モード（分かりやすい言葉）';

  @override
  String get settingsBeginnerModeHint => '回答は日常の言葉を使い、専門用語を説明します。最初からオンです。';

  @override
  String get plainCodeDetected => 'コードのようです。';

  @override
  String get plainCodeExplain => '分かりやすく説明';

  @override
  String plainCodeAsk(String code) {
    return 'このコードを完全な初心者に、日常の言葉で、次の見出しちょうどで説明してください：\n1. 何をするか\n2. 何を求める／必要とするか（入力、ファイル、権限、期待するもの）\n3. あなたができること／次のステップ\n4. 言葉の説明（上の専門用語の小さな用語集）\nコード内の秘密やプライベートな値を繰り返さないでください。\n\n$code';
  }

  @override
  String get plainCameraCodeAsk =>
      'この写真のコードを読み、完全な初心者に日常の言葉で、次の見出しちょうどで説明してください：1. 何をするか 2. 何を求める／必要とするか 3. あなたができること／次のステップ 4. 言葉の説明（小さな用語集）。秘密やプライベートな値を繰り返さないでください。';

  @override
  String get voiceCommandExplainCodeNeedText =>
      'まずコードを貼るか口述してから、もう一度「このコードを説明して」と言ってください。';

  @override
  String get menuTitle => '何をお手伝いしましょうか？';

  @override
  String get menuSubtitle => '1つタップするか、「メニューを開いて」と言ってください。';

  @override
  String get setupTitle => 'AIを設定';

  @override
  String get setupIntro =>
      '設定は私が行います。デモ、Ollama、またはキーを一度貼り付けてください。アカウントやキーは作成できません。';

  @override
  String get setupDemo => 'デモで開始';

  @override
  String get setupOllama => 'Ollamaを使う';

  @override
  String get setupCloud => 'クラウドAI：無料キーを作成して一度貼り付けてください。';

  @override
  String get setupPasteKey => 'キーを貼り付け';

  @override
  String get setupSaveTest => '保存してテスト';

  @override
  String get setupDone => '完了！AIの設定とテストができました。';

  @override
  String get setupFailed => 'まだうまくいきませんでした。';

  @override
  String get settingsNaturalVoice => '自然な音声を自動選択。';

  @override
  String get settingsPersonality => '性格：皮肉っぽく自然';

  @override
  String get mcpTitle => 'MCPコネクタ';

  @override
  String get mcpIntro => 'HTTP MCPサーバーを追加。自動でテストします。';

  @override
  String get mcpName => '名前';

  @override
  String get mcpAddTest => '追加してテスト';

  @override
  String get mcpOk => '接続しました！ツール：';

  @override
  String get mcpFailed => '接続できませんでした。';

  @override
  String get firecrawlHelp =>
      'FirecrawlはAIのためにウェブサイトを読みます。scrapeは1ページをきれいなテキストに、searchは質問からページを探し、crawlはサイトの多くのページを読みます。アドレスは入力済みです。FirecrawlのAPIキー（firecrawl.dev/app/api-keysで作成）を貼るか、キーなしでテストできます。scrapeとsearchは制限付きで無料、crawlにはキーが必要です。';

  @override
  String get firecrawlApiKey => 'Firecrawl APIキー（テストでは任意）';

  @override
  String get firecrawlTryInput => '試すページのアドレスまたは質問';

  @override
  String get firecrawlResearch => '出典付きで調べる';

  @override
  String get firecrawlDomains => '許可ドメイン（任意）';

  @override
  String get firecrawlLimitReached => 'Firecrawlの1日の上限に達しました。';

  @override
  String get firecrawlSources => '出典：';

  @override
  String get firecrawlSavedMemory => 'この端末のメモリに保存しました。';

  @override
  String get selfTestTitle => '自分のシステムをテスト';

  @override
  String get selfTestIntro => '自分のシステムの安全な確認のみ。';

  @override
  String get selfTestDomain => 'ドメイン';

  @override
  String get selfTestOwn => '自分のシステムか許可があります';

  @override
  String get selfTestRun => 'チェック実行';

  @override
  String get selfTestGate => 'ドメインと確認が必要です。';

  @override
  String get selfTestHeadersOk => '公開ヘッダーは良好。';

  @override
  String get selfTestChecklist => 'OWASPチェックリスト。';

  @override
  String get selfTestFailed => 'チェック失敗。';

  @override
  String get setupDeepSeek =>
      'おすすめの開始方法：DeepSeekは低価格で、新規アカウントには無料クレジットが付きます。下のアドレスで無料キーを作成し、ここに一度貼り付けてください。アカウントの作成は代行できません。';

  @override
  String get daybreakHelp =>
      'DaybreakはCodex向けのOpenAIサイバー防御プラグインです。正直な制限：コンピュータ上でローカルに動き、公開インターネットアドレスがないため、スマホから直接は接続できません。自分のHTTPブリッジがある場合は、そのアドレスとトークンを貼って、追加してテストをタップしてください。';

  @override
  String get malwarebytesHelp =>
      'Malwarebytesは、リンク、メール、電話番号、ドメインが詐欺やフィッシングで知られていないか確認します。アドレスは入力済みで、アカウントもキーも不要です。追加してテストをタップしてください。正直な制限：スマホをスキャンしたり掃除したりはしません。共有した項目だけを確認します。';

  @override
  String get privacyHawkHelp =>
      'PrivacyHawkは、どの会社があなたの個人データを持っているかを表示し、削除を依頼できます。アドレスは入力済みですが、OAuthサインイン（GoogleまたはApple）のPrivacyHawkアカウントが必要です。Jarvinhoにはまだサインイン画面がないため、OAuthアクセストークンがあれば貼ってください。なければ自動テストはサインインが必要と答えます。';
}
