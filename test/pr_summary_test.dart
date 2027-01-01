import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:jarvinho/app_controller.dart';
import 'package:jarvinho/core/knowledge/knowledge_base.dart';
import 'package:jarvinho/core/llm/llm_provider.dart';
import 'package:jarvinho/core/storage/settings_store.dart';
import 'package:jarvinho/features/github/github_screen.dart';
import 'package:jarvinho/features/github/github_service.dart';
import 'package:jarvinho/features/github/pr_summary.dart';
import 'package:jarvinho/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

const prJson = {
  'title': 'Add voice summary',
  'body': 'Reads a summary aloud.',
  'changed_files': 2,
  'additions': 30,
  'deletions': 4,
  'draft': false,
  'user': {'login': 'devcatropa'},
  'base': {'ref': 'main'},
  'head': {'ref': 'feat/pr-summary'},
};

const filesJson = [
  {
    'filename': 'lib/features/github/pr_summary.dart',
    'status': 'added',
    'additions': 28,
    'deletions': 0,
    'patch': '@@ -0,0 +1 @@\n+// summary',
  },
  {
    'filename': 'assets/logo.png',
    'status': 'modified',
    'additions': 2,
    'deletions': 4,
    // Binary files come without a patch.
  },
];

class FakeProvider extends LlmProvider {
  FakeProvider([this.reply = 'A short summary.']);
  final String reply;
  List<ChatMessage>? seen;

  @override
  Future<String> complete(List<ChatMessage> messages, {String? system}) async {
    seen = messages;
    return reply;
  }
}

PullRequestDetails details({
  String body = 'Reads a summary aloud.',
  int changedFiles = 2,
  List<PrFileChange> files = const [
    PrFileChange(
      path: 'lib/a.dart',
      status: 'modified',
      additions: 3,
      deletions: 1,
      patch: '@@ -1 +1 @@\n-old\n+new',
    ),
  ],
}) => PullRequestDetails(
  repo: 'owner/repo',
  number: 7,
  title: 'Add voice summary',
  body: body,
  changedFiles: changedFiles,
  additions: 30,
  deletions: 4,
  author: 'devcatropa',
  baseRef: 'main',
  headRef: 'feat/pr-summary',
  files: files,
);

void main() {
  group('GithubService.pullRequest', () {
    test('reads the pull request and its files, sending the saved token', () async {
      final seen = <http.Request>[];
      final gh = GithubService(
        token: 'ghp_example',
        client: MockClient((req) async {
          seen.add(req);
          return json(req.url.path.endsWith('/files') ? filesJson : prJson);
        }),
      );
      final pr = await gh.pullRequest('owner/repo', 7);
      expect(seen.map((r) => r.url.toString()), [
        'https://api.github.com/repos/owner/repo/pulls/7',
        'https://api.github.com/repos/owner/repo/pulls/7/files?per_page=100',
      ]);
      expect(seen.every((r) => r.headers['authorization'] == 'Bearer ghp_example'), isTrue);
      expect(pr.title, 'Add voice summary');
      expect(pr.changedFiles, 2);
      expect(pr.additions, 30);
      expect(pr.author, 'devcatropa');
      expect(pr.files.first.patch, contains('+// summary'));
      expect(pr.files.last.patch, isNull);
    });

    test('without a token it sends no authorization and reports the status', () async {
      final gh = GithubService(
        client: MockClient((req) async {
          expect(req.headers.containsKey('authorization'), isFalse);
          return json({'message': 'Not Found'}, 404);
        }),
      );
      await expectLater(
        gh.pullRequest('owner/private', 1),
        throwsA(isA<GithubException>().having((e) => e.statusCode, 'statusCode', 404)),
      );
    });

    test('status keeps the number and title of each open pull request', () async {
      final gh = GithubService(
        client: MockClient(
          (req) async => json(
            req.url.path.endsWith('/pulls')
                ? [
                    {'number': 7, 'title': 'Add voice summary'},
                  ]
                : {
                    'workflow_runs': [
                      {'status': 'completed', 'conclusion': 'success'},
                    ],
                  },
          ),
        ),
      );
      final status = await gh.status('owner/repo');
      expect(status.pullRequests.single.number, 7);
      expect(status.prTitles, ['#7 Add voice summary']);
      expect(status.lastRun, 'success');
    });
  });

  group('prSummaryPrompt', () {
    test('names the title, the files and the diff, in the chosen language', () {
      final prompt = prSummaryPrompt(details(), 'Português (Brasil)');
      expect(prompt, contains('in Português (Brasil)'));
      expect(prompt, contains('#7'));
      expect(prompt, contains('Add voice summary'));
      expect(prompt, contains('Files changed: 2 (+30 -4 lines)'));
      expect(prompt, contains('lib/a.dart: modified, +3 -1'));
      expect(prompt, contains('+new'));
      // Our own words must not look like a question for the bundled
      // reference base, or a summary would drag those excerpts along.
      expect(searchTerms(prompt), isEmpty);
    });

    test('caps the description, the file list and the patches sent to the AI', () {
      final big = 'x' * 5000;
      final prompt = prSummaryPrompt(
        details(
          body: '$big BODY-TAIL',
          changedFiles: 400,
          files: [
            for (var i = 0; i < 120; i++)
              PrFileChange(
                path: 'lib/file_$i.dart',
                status: 'modified',
                additions: 1,
                deletions: 1,
                patch: '$big PATCH-TAIL-$i',
              ),
          ],
        ),
        'English',
      );
      expect(prompt, isNot(contains('BODY-TAIL')));
      expect(prompt, isNot(contains('PATCH-TAIL')));
      expect(prompt, contains('first $maxPrFilesInPrompt shown'));
      expect(prompt, contains('lib/file_${maxPrFilesInPrompt - 1}.dart'));
      expect(prompt, isNot(contains('lib/file_$maxPrFilesInPrompt.dart')));
      expect(prompt.length, lessThan(maxPrPatchCharsTotal + 12000));
    });

    test('summarizePullRequest sends one message through the provider', () async {
      final provider = FakeProvider('It reads summaries aloud.');
      expect(
        await summarizePullRequest(details(), provider, 'English'),
        'It reads summaries aloud.',
      );
      expect(provider.seen!.single.role, 'user');
      expect(provider.seen!.single.text, contains('Add voice summary'));
    });
  });

  group('GithubScreen pull request summary', () {
    late List<String> spoken;
    late List<String> providerBodies;

    Future<void> openPanel(WidgetTester tester, {bool prMissing = false}) async {
      spoken = [];
      providerBodies = [];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('flutter_tts'),
        (call) async {
          if (call.method == 'getLanguages') return ['en-US'];
          if (call.method == 'speak') {
            // Android sends a map, other platforms the text itself.
            final args = call.arguments;
            spoken.add(args is Map ? args['text'] as String : args as String);
          }
          return 1;
        },
      );
      SharedPreferences.setMockInitialValues({
        'provider': 'compatible',
        'repos': ['owner/repo'],
      });
      FlutterSecureStorage.setMockInitialValues({});
      final app = AppController(
        SettingsStore(await SharedPreferences.getInstance()),
        inner: MockClient((req) async {
          switch (req.url.path) {
            case '/repos/owner/repo/pulls':
              return json([
                {'number': 7, 'title': 'Add voice summary'},
              ]);
            case '/repos/owner/repo/actions/runs':
              return json({
                'workflow_runs': [
                  {'status': 'completed', 'conclusion': 'success'},
                ],
              });
            case '/repos/owner/repo/pulls/7':
              return prMissing ? json({'message': 'Not Found'}, 404) : json(prJson);
            case '/repos/owner/repo/pulls/7/files':
              return prMissing ? json({'message': 'Not Found'}, 404) : json(filesJson);
            default:
              providerBodies.add(req.body);
              return json({
                'choices': [
                  {
                    'message': {'content': 'It adds a spoken summary.'},
                  },
                ],
              });
          }
        }),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: GithubScreen(app: app),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('owner/repo'));
      await tester.pumpAndSettle();
    }

    testWidgets('tapping a pull request shows and speaks its summary', (tester) async {
      await openPanel(tester);
      await tester.tap(find.byTooltip('Summarize this pull request'));
      await tester.pumpAndSettle();
      expect(find.text('Summary of owner/repo #7'), findsOneWidget);
      expect(find.textContaining('2 files changed, +30'), findsOneWidget);
      expect(find.text('It adds a spoken summary.'), findsOneWidget);
      expect(providerBodies.single, contains('pr_summary.dart'));
      expect(spoken, ['It adds a spoken summary.']);
    });

    testWidgets('with voice replies off the summary is only shown', (tester) async {
      await openPanel(tester);
      await tester.tap(find.byTooltip('Read replies aloud'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('#7 Add voice summary'));
      await tester.pumpAndSettle();
      expect(find.text('It adds a spoken summary.'), findsOneWidget);
      expect(spoken, isEmpty);
    });

    testWidgets('a pull request GitHub will not show points at the token setting', (tester) async {
      await openPanel(tester, prMissing: true);
      await tester.tap(find.byTooltip('Summarize this pull request'));
      await tester.pumpAndSettle();
      expect(find.textContaining('add a GitHub token in Settings'), findsOneWidget);
      expect(providerBodies, isEmpty);
      expect(spoken, isEmpty);
    });
  });
}
