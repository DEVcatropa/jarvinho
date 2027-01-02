import 'package:http/http.dart' as http;

/// The only hosts Jarvinho talks to, besides addresses the user typed in
/// Settings (Ollama or an OpenAI-compatible server) and MCP servers with
/// at least one tool enabled. A new host needs a PR that changes this
/// list and says why (see CONTRIBUTING.md, Security).
///
/// Zero-trust rules enforced here, for the first request *and* every
/// redirect hop (the inner client never follows redirects itself):
/// - fixed hosts: HTTPS on the default port only — an explicit
///   non-443 port is a different service and is refused;
/// - no userinfo (`https://user:pass@host/`) on any request: embedded
///   credentials leak into logs and confuse host checks;
/// - user-typed servers: exactly the scheme, host and port the user
///   configured, nothing adjacent;
/// - redirects are re-validated hop by hop, capped, and credentials
///   (Authorization / provider API-key headers) are stripped whenever
///   the host changes, so an allowed host cannot bounce a request —
///   or the user's key — to a third party.
const fixedHosts = {
  'api.deepseek.com', // DeepSeek provider (suggested default)
  'api.anthropic.com', // Anthropic provider
  'api.openai.com', // OpenAI provider
  'generativelanguage.googleapis.com', // Google Gemini provider
  'api.github.com', // GitHub panel (read-only) + update release lookup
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
/// Embedded credentials (userinfo) are never accepted: keys go in headers
/// from secure storage, not in a URL that gets persisted and displayed.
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

/// Whether a request may go out: a fixed host over HTTPS on port 443,
/// exactly the scheme, host and port of one of the user's own server
/// addresses, or a URL a narrowly-scoped [extraAllowed] predicate accepts
/// (used only by the update client, which pins repo + asset path).
/// Userinfo is refused unconditionally, even on an allowed host.
bool isAllowedRequest(
  Uri url,
  Iterable<String> userUrls, {
  required bool allowLanHttp,
  bool Function(Uri url)? extraAllowed,
}) {
  if (url.host.isEmpty || url.userInfo.isNotEmpty) return false;
  if (url.scheme == 'https' && fixedHosts.contains(url.host) && (!url.hasPort || url.port == 443)) {
    return true;
  }
  for (final raw in userUrls) {
    if (!isAllowedUserUrl(raw, allowLanHttp: allowLanHttp)) continue;
    final u = Uri.parse(raw.trim());
    if (u.scheme == url.scheme && u.host == url.host && u.port == url.port) return true;
  }
  return extraAllowed?.call(url) ?? false;
}

/// Headers that must never cross to a different host on a redirect.
const _credentialHeaders = {'authorization', 'x-api-key', 'x-goog-api-key', 'cookie', 'proxy-authorization'};

/// Every app request goes through this client, so nothing reaches a host
/// outside the allowlist, whatever code asks for it — including via a
/// redirect from an allowed host, which the platform client would
/// otherwise follow without re-checking.
class AllowlistClient extends http.BaseClient {
  AllowlistClient(this.userUrls, this.allowLanHttp, [http.Client? inner])
    : extraAllowed = null,
      _inner = inner ?? http.Client();

  /// A client scoped to one purpose: [extraAllowed] is an additional
  /// exact-URL predicate (e.g. the update download paths) on top of the
  /// fixed hosts. It never widens the shared app client.
  AllowlistClient.scoped({required this.extraAllowed, http.Client? inner})
    : userUrls = (() => const <String>[]),
      allowLanHttp = (() => false),
      _inner = inner ?? http.Client();

  final Iterable<String> Function() userUrls;
  final bool Function() allowLanHttp;
  final bool Function(Uri url)? extraAllowed;
  final http.Client _inner;

  static const maxRedirects = 5;

  bool _allowed(Uri url) => isAllowedRequest(url, userUrls(), allowLanHttp: allowLanHttp(), extraAllowed: extraAllowed);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    // package:http promise: followRedirects=false returns the raw 3xx.
    final callerFollows = request.followRedirects && request.maxRedirects > 0;
    var current = request;
    for (var hop = 0; ; hop++) {
      if (!_allowed(current.url)) {
        throw http.ClientException('Blocked: ${current.url.host} is not an allowed host', current.url);
      }
      // We follow redirects ourselves, re-validating each hop; the
      // inner client must never follow one unchecked.
      current.followRedirects = false;
      final response = await _inner.send(current);
      final location = response.headers['location'];
      final isRedirect =
          const {301, 302, 303, 307, 308}.contains(response.statusCode) && location != null && location.isNotEmpty;
      if (!isRedirect || !callerFollows) return response;
      if (hop >= maxRedirects) {
        await response.stream.drain<void>().catchError((_) {});
        throw http.ClientException('Blocked: too many redirects from ${request.url.host}', request.url);
      }
      final next = current.url.resolve(location);
      if (!_allowed(next)) {
        await response.stream.drain<void>().catchError((_) {});
        throw http.ClientException('Blocked: redirect to ${next.host} is not an allowed host', next);
      }
      await response.stream.drain<void>().catchError((_) {});
      current = _redirectRequest(current, response.statusCode, next);
    }
  }

  http.BaseRequest _redirectRequest(http.BaseRequest previous, int statusCode, Uri next) {
    // 303 always becomes GET; 301/302 turn POST into GET (browser/http
    // convention). 307/308 preserve method and body.
    final toGet =
        statusCode == 303 || ((statusCode == 301 || statusCode == 302) && previous.method.toUpperCase() == 'POST');
    final method = toGet ? 'GET' : previous.method;
    final headers = Map<String, String>.of(previous.headers);
    if (next.host != previous.url.host) {
      headers.removeWhere((name, _) => _credentialHeaders.contains(name.toLowerCase()));
    }
    if (toGet) {
      headers.removeWhere((name, _) => const {'content-type', 'content-length'}.contains(name.toLowerCase()));
    }
    if (!toGet && previous is! http.Request && (previous.contentLength ?? 0) > 0) {
      // A streamed body cannot be replayed; refuse rather than send a
      // truncated/empty body to the redirect target.
      throw http.ClientException('Blocked: cannot replay a streamed request body on redirect', next);
    }
    final redirected = http.Request(method, next)..headers.addAll(headers);
    if (!toGet && previous is http.Request) {
      redirected.bodyBytes = previous.bodyBytes;
    }
    return redirected;
  }

  @override
  void close() => _inner.close();
}
