import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/net/host_allowlist.dart';
import 'pr_summary.dart';

/// One open pull request in the panel list.
class PullRequestRef {
  const PullRequestRef(this.number, this.title);
  final int number;
  final String title;

  String get label => '#$number $title';
}

class RepoStatus {
  const RepoStatus(this.repo, this.pullRequests, this.lastRun);
  final String repo;
  final List<PullRequestRef> pullRequests;

  /// `success`, `failure`, `cancelled`, `in_progress`… or null when there are no runs.
  final String? lastRun;

  List<String> get prTitles => [for (final p in pullRequests) p.label];
}

/// A GitHub call that failed. [statusCode] lets the panel explain the usual
/// cases (a private repo without a token, too many calls) in plain words.
/// The message never holds the token.
class GithubException implements Exception {
  const GithubException(this.statusCode, this.path);
  final int statusCode;
  final String path;

  @override
  String toString() => 'GitHub HTTP $statusCode for $path';
}

/// Read-only GitHub REST calls. The token is optional for public repos.
class GithubService {
  GithubService({this.token, http.Client? client}) : _client = client ?? AllowlistClient(() => const [], () => false);
  final String? token;
  final http.Client _client;

  bool get hasToken => token != null && token!.isNotEmpty;

  Future<dynamic> _get(String path, [Map<String, String> query = const {}]) async {
    final res = await _client
        .get(
          Uri.https('api.github.com', path, query.isEmpty ? null : query),
          headers: {
            'accept': 'application/vnd.github+json',
            'x-github-api-version': '2022-11-28',
            if (hasToken) 'authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw GithubException(res.statusCode, path);
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<RepoStatus> status(String repo) async {
    final results = await Future.wait([
      _get('/repos/$repo/pulls', {'state': 'open', 'per_page': '20'}),
      _get('/repos/$repo/actions/runs', {'per_page': '1'}),
    ]);
    final prs = [
      for (final p in results[0] as List)
        PullRequestRef(p['number'] as int, p['title'] as String? ?? ''),
    ];
    final runs = (results[1] as Map)['workflow_runs'] as List;
    String? last;
    if (runs.isNotEmpty) {
      final r = runs.first as Map;
      last = r['status'] == 'completed' ? r['conclusion'] as String? : 'in_progress';
    }
    return RepoStatus(repo, prs, last);
  }

  /// One pull request with its changed files and patches, for the AI summary.
  /// Only the first page of files is read; the totals still cover them all,
  /// and the prompt caps how much of this is sent on.
  Future<PullRequestDetails> pullRequest(String repo, int number) async {
    final results = await Future.wait([
      _get('/repos/$repo/pulls/$number'),
      _get('/repos/$repo/pulls/$number/files', {'per_page': '100'}),
    ]);
    final pr = results[0] as Map;
    int count(String key) => (pr[key] as num?)?.toInt() ?? 0;
    return PullRequestDetails(
      repo: repo,
      number: number,
      title: pr['title'] as String? ?? '',
      body: pr['body'] as String? ?? '',
      changedFiles: count('changed_files'),
      additions: count('additions'),
      deletions: count('deletions'),
      author: (pr['user'] as Map?)?['login'] as String?,
      baseRef: (pr['base'] as Map?)?['ref'] as String?,
      headRef: (pr['head'] as Map?)?['ref'] as String?,
      draft: pr['draft'] as bool? ?? false,
      mergeable: pr['mergeable'] as bool?,
      files: [
        for (final f in results[1] as List)
          PrFileChange(
            path: f['filename'] as String? ?? '',
            status: f['status'] as String? ?? '',
            additions: (f['additions'] as num?)?.toInt() ?? 0,
            deletions: (f['deletions'] as num?)?.toInt() ?? 0,
            previousPath: f['previous_filename'] as String?,
            patch: f['patch'] as String?,
          ),
      ],
    );
  }
}
