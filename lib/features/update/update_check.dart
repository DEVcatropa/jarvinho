import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/security/sha256.dart';

/// Free automatic updates via GitHub Releases, with integrity verification
/// (backlog #22, safe updates).
///
/// An update is only ever handed back after its SHA-256 matches the
/// `.sha256` asset published next to it in the same release (the release
/// workflow writes that file from the built APK). Missing checksum,
/// malformed checksum, name mismatch, unexpected download host, oversize
/// asset or hash mismatch all refuse the update — bytes are never returned
/// unverified. Rollback procedure: docs/SAFE_UPDATES.md.

int compareVersions(String a, String b) {
  List<int> parse(String v) {
    var s = v.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    s = s.split('+').first.split('-').first;
    return s.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  final pa = parse(a);
  final pb = parse(b);
  for (var i = 0; i < 3; i++) {
    final d = (pa.length > i ? pa[i] : 0) - (pb.length > i ? pb[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.downloadUrl,
    this.size = 0,
  });
  final String name;
  final Uri downloadUrl;
  final int size;
}

class ReleaseInfo {
  const ReleaseInfo({required this.tag, required this.assets});
  final String tag;
  final List<ReleaseAsset> assets;

  ReleaseAsset? get apkAsset {
    for (final asset in assets) {
      if (asset.name.toLowerCase().endsWith('.apk')) return asset;
    }
    return null;
  }

  /// The checksum asset must be exactly `<apk name>.sha256` — a checksum
  /// for some other file proves nothing about this APK.
  ReleaseAsset? get checksumAsset {
    final apk = apkAsset;
    if (apk == null) return null;
    for (final asset in assets) {
      if (asset.name == '${apk.name}.sha256') return asset;
    }
    return null;
  }
}

/// Parses a GitHub "latest release" payload. Returns null on anything
/// malformed instead of guessing.
ReleaseInfo? parseReleaseInfo(Object? decoded) {
  if (decoded is! Map) return null;
  final tag = decoded['tag_name'];
  if (tag is! String || !RegExp(r'^v?\d+\.\d+\.\d+').hasMatch(tag)) {
    return null;
  }
  final assets = <ReleaseAsset>[];
  final rawAssets = decoded['assets'];
  if (rawAssets is List) {
    for (final raw in rawAssets) {
      if (raw is! Map) continue;
      final name = raw['name'];
      final url = raw['browser_download_url'];
      if (name is! String || url is! String) continue;
      final uri = Uri.tryParse(url);
      if (uri == null) continue;
      assets.add(
        ReleaseAsset(
          name: name,
          downloadUrl: uri,
          size: (raw['size'] as num?)?.toInt() ?? 0,
        ),
      );
    }
  }
  return ReleaseInfo(tag: tag, assets: assets);
}

/// Hosts a release asset may legitimately download from. Anything else —
/// even if the API payload claims it — is refused.
const allowedUpdateHosts = {
  'github.com',
  'objects.githubusercontent.com',
  'release-assets.githubusercontent.com',
};

bool isAllowedUpdateUrl(Uri url) =>
    url.scheme == 'https' && allowedUpdateHosts.contains(url.host);

/// Parses `sha256sum` output (`<hex>  <filename>`). The filename, when
/// present, must name [expectedAssetName]; a bare hex digest is accepted.
String? parseChecksumFile(String content, String expectedAssetName) {
  for (final line in content.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) continue;
    final match = RegExp(r'^([0-9a-fA-F]{64})(?:\s+\*?(.+))?$')
        .firstMatch(trimmed);
    if (match == null) return null;
    final named = match.group(2)?.trim();
    if (named != null && named.isNotEmpty) {
      final base = named.split('/').last.split('\\').last;
      if (base != expectedAssetName) return null;
    }
    return match.group(1)!.toLowerCase();
  }
  return null;
}

/// The integrity gate: true only when [bytes] hash to [expectedSha256].
bool verifyAssetBytes(List<int> bytes, String expectedSha256) =>
    bytes.isNotEmpty && sha256Equals(sha256Hex(bytes), expectedSha256);

class UpdateVerificationException implements Exception {
  const UpdateVerificationException(this.reason);
  final String reason;
  @override
  String toString() => 'Update refused: $reason';
}

class VerifiedUpdate {
  const VerifiedUpdate({
    required this.tag,
    required this.assetName,
    required this.sha256,
    required this.bytes,
  });
  final String tag;
  final String assetName;
  final String sha256;
  final List<int> bytes;
}

const _latestReleaseUrl =
    'https://api.github.com/repos/DEVcatropa/jarvinho/releases/latest';

Future<ReleaseInfo?> fetchLatestRelease(http.Client client) async {
  final res = await client.get(Uri.parse(_latestReleaseUrl));
  if (res.statusCode != 200) return null;
  try {
    return parseReleaseInfo(jsonDecode(res.body));
  } catch (_) {
    return null;
  }
}

Future<String?> latestRelease(http.Client client) async =>
    (await fetchLatestRelease(client))?.tag;

/// Downloads and verifies the latest release APK.
///
/// Returns null when there is no newer version. Throws
/// [UpdateVerificationException] when a newer release exists but cannot
/// be verified (no APK, no/malformed checksum, disallowed host, oversize,
/// hash mismatch) — the caller must surface that, never install anyway.
Future<VerifiedUpdate?> fetchVerifiedUpdate(
  http.Client client, {
  required String currentVersion,
  int maxAssetBytes = 200 * 1024 * 1024,
}) async {
  final release = await fetchLatestRelease(client);
  if (release == null) return null;
  if (compareVersions(release.tag, currentVersion) <= 0) return null;
  final apk = release.apkAsset;
  if (apk == null) {
    throw const UpdateVerificationException('release has no APK asset');
  }
  final checksum = release.checksumAsset;
  if (checksum == null) {
    throw UpdateVerificationException(
      'release has no ${apk.name}.sha256 checksum asset',
    );
  }
  for (final asset in [apk, checksum]) {
    if (!isAllowedUpdateUrl(asset.downloadUrl)) {
      throw UpdateVerificationException(
        'asset ${asset.name} downloads from a disallowed host',
      );
    }
  }
  if (apk.size > maxAssetBytes) {
    throw const UpdateVerificationException('APK asset is oversize');
  }
  final checksumRes = await client.get(checksum.downloadUrl);
  if (checksumRes.statusCode != 200 || checksumRes.bodyBytes.length > 4096) {
    throw const UpdateVerificationException('checksum download failed');
  }
  final expected = parseChecksumFile(
    utf8.decode(checksumRes.bodyBytes, allowMalformed: true),
    apk.name,
  );
  if (expected == null) {
    throw const UpdateVerificationException(
      'checksum file is malformed or names a different asset',
    );
  }
  final apkRes = await client.get(apk.downloadUrl);
  if (apkRes.statusCode != 200) {
    throw const UpdateVerificationException('APK download failed');
  }
  final bytes = apkRes.bodyBytes;
  if (bytes.length > maxAssetBytes) {
    throw const UpdateVerificationException('APK download is oversize');
  }
  if (!verifyAssetBytes(bytes, expected)) {
    throw const UpdateVerificationException(
      'SHA-256 mismatch: downloaded APK does not match the published checksum',
    );
  }
  return VerifiedUpdate(
    tag: release.tag,
    assetName: apk.name,
    sha256: expected,
    bytes: bytes,
  );
}
