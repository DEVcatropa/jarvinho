import 'package:http/http.dart' as http;

/// The only hosts Jarvinho talks to, besides addresses the user typed in
/// Settings (Ollama or an OpenAI-compatible server). A new host needs a PR
/// that changes this list and says why (see CONTRIBUTING.md, Security).
const fixedHosts = {
  'api.deepseek.com', // DeepSeek provider (suggested default)
  'api.anthropic.com', // Anthropic provider
  'api.openai.com', // OpenAI provider
  'generativelanguage.googleapis.com', // Google Gemini provider
  'api.github.com', // GitHub panel (read-only)
  'observatory-api.mdn.mozilla.net', // security check of a website: receives only its host name
  'raw.githubusercontent.com', // language packs, only from DEVcatropa/jarvinho
  'mcp.firecrawl.dev', // Firecrawl MCP connector: web search/scrape for research
  'scamguard.malwarebytes.com', // Malwarebytes MCP: link/email/phone reputation checks
  'ai.privacyhawk.com', // PrivacyHawk MCP: personal-data exposure and removals (OAuth)
  'api.osv.dev', // Sentinel: OSV vulnerability lookup, sends only package name/version
  'www.cisa.gov', // Sentinel: CISA KEV known-exploited catalog (read-only)
  'euvdservices.enisa.europa.eu', // Sentinel: ENISA EUVD lookup by package name
  'api.securityscorecards.dev', // Sentinel: OpenSSF Scorecard results (read-only)
};

/// A user-typed server address. HTTPS is always fine. Plain HTTP only when the
/// user turned on the LAN opt-in and the host is a private or loopback address.
bool isAllowedUserUrl(String raw, {required bool allowLanHttp}) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) return false;
  if (uri.scheme == 'https') return true;
  return uri.scheme == 'http' && allowLanHttp && isLanHost(uri.host);
}

/// 10/8, 172.16/12, 192.168/16, or this device itself.
bool isLanHost(String host) {
  final h = host.toLowerCase();
  if (h == 'localhost') return true;
  final parts = h.split('.');
  if (parts.length != 4) return false;
  final n = parts.map(int.tryParse).toList();
  if (n.any((x) => x == null || x < 0 || x > 255)) return false;
  final a = n[0]!, b = n[1]!;
  return a == 10 || a == 127 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b <= 31);
}

/// Whether a request may go out: a fixed host over HTTPS, or exactly the
/// scheme, host and port of one of the user's own server addresses.
bool isAllowedRequest(Uri url, Iterable<String> userUrls, {required bool allowLanHttp}) {
  if (url.scheme == 'https' && fixedHosts.contains(url.host)) return true;
  for (final raw in userUrls) {
    if (!isAllowedUserUrl(raw, allowLanHttp: allowLanHttp)) continue;
    final u = Uri.parse(raw.trim());
    if (u.scheme == url.scheme && u.host == url.host && u.port == url.port) return true;
  }
  return false;
}

/// Every app request goes through this client, so nothing reaches a host
/// outside the allowlist, whatever code asks for it.
class AllowlistClient extends http.BaseClient {
  AllowlistClient(this.userUrls, this.allowLanHttp, [http.Client? inner]) : _inner = inner ?? http.Client();

  final Iterable<String> Function() userUrls;
  final bool Function() allowLanHttp;
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (!isAllowedRequest(request.url, userUrls(), allowLanHttp: allowLanHttp())) {
      throw http.ClientException('Blocked: ${request.url.host} is not an allowed host', request.url);
    }
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}
