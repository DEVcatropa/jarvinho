import 'dart:convert';
import 'package:http/http.dart' as http;
/// Free automatic updates via GitHub Releases.
int compareVersions(String a, String b) {
  final pa = a.replaceAll('v', '').split('.').map(int.tryParse).toList();
  final pb = b.replaceAll('v', '').split('.').map(int.tryParse).toList();
  for (var i = 0; i < 3; i++) {
    final d = (pa.length > i ? pa[i] ?? 0 : 0) - (pb.length > i ? pb[i] ?? 0 : 0);
    if (d != 0) return d;
  }
  return 0;
}
Future<String?> latestRelease(http.Client client) async {
  final res = await client.get(Uri.parse(
      'https://api.github.com/repos/DEVcatropa/jarvinho/releases/latest'));
  if (res.statusCode != 200) return null;
  return (jsonDecode(res.body) as Map)['tag_name'] as String?;
}
