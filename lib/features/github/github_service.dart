import 'dart:convert';

import 'package:http/http.dart' as http;

class RepoStatus {
  const RepoStatus(this.repo, this.prTitles, this.lastRun);
  final String repo;
  final List<String> prTitles;

  /// `success`, `failure`, `cancelled`, `in_progress`… or null when there are no runs.
  final String? lastRun;
}

/// Read-only GitHub REST calls. The token is optional for public repos.
class GithubService {
  GithubService({this.token, http.Client? client}) : _client = client ?? http.Client();
  final String? token;
  final http.Client _client;

  Future<dynamic> _get(String path, Map<String, String> query) async {
    final res = await _client
        .get(
          Uri.https('api.github.com', path, query),
          headers: {
            'accept': 'application/vnd.github+json',
            'x-github-api-version': '2022-11-28',
            if (token != null && token!.isNotEmpty) 'authorization': 'Bearer $token',
          },
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw Exception('GitHub HTTP ${res.statusCode} for $path');
    return jsonDecode(utf8.decode(res.bodyBytes));
  }

  Future<RepoStatus> status(String repo) async {
    final results = await Future.wait([
      _get('/repos/$repo/pulls', {'state': 'open', 'per_page': '20'}),
      _get('/repos/$repo/actions/runs', {'per_page': '1'}),
    ]);
    final prs = [for (final p in results[0] as List) '#${p['number']} ${p['title']}'];
    final runs = (results[1] as Map)['workflow_runs'] as List;
    String? last;
    if (runs.isNotEmpty) {
      final r = runs.first as Map;
      last = r['status'] == 'completed' ? r['conclusion'] as String? : 'in_progress';
    }
    return RepoStatus(repo, prs, last);
  }
}
