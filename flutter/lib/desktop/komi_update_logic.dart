// Pure helpers for the KomiRemote update notification. No I/O here so the
// rules (GitHub allow-list, version ordering, 24h throttle) are unit tested.
import 'dart:convert';

const String kKomiUpdateApiHost = 'api.github.com';
const String kKomiUpdateWebHost = 'github.com';
const String kKomiUpdateManifestUrl = 'https://api.github.com/repos/komjordan/KomiRemote/releases/latest';

/// Version of this build. Keep in sync with flutter/pubspec.yaml (2.0.0+95).
const String kKomiCurrentVersion = '2.0.0';
const int kKomiCurrentBuild = 95;

const Duration kKomiUpdateCheckInterval = Duration(hours: 24);
const Duration kKomiUpdateTimeout = Duration(seconds: 6);
const int kKomiUpdateMaxBytes = 64 * 1024;

class KomiUpdateInfo {
  final String version;
  final int build;
  final Uri url;
  final String notes;

  const KomiUpdateInfo(this.version, this.build, this.url, this.notes);
}

/// Visible product name. The technical application name stays `KomiRemote`.
const String kKomiDisplayName = 'Komi Remote';

/// Product label shown as "Komi Remote 2.0" from [kKomiCurrentVersion].
String komiProductVersionLabel([String version = kKomiCurrentVersion]) {
  final parts = version.split('.');
  if (parts.length >= 2 &&
      int.tryParse(parts[0]) != null &&
      int.tryParse(parts[1]) != null) {
    return '${parts[0]}.${parts[1]}';
  }
  return version;
}

/// https only, no userinfo, default port, no fragment, no path traversal.
/// Hosts are exactly api.github.com or github.com, and the path must stay
/// inside this repository's API or releases tree.
bool komiIsAllowedUpdateUri(Uri? uri) {
  if (uri == null) return false;
  final secure = uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      uri.fragment.isEmpty &&
      (!uri.hasPort || uri.port == 443);
  if (!secure) return false;
  final path = uri.path;
  if (path.contains('..') || path.contains('//') || path.contains('/./')) {
    return false;
  }
  if (uri.pathSegments.any((segment) => segment == '.' || segment == '..')) {
    return false;
  }
  final host = uri.host.toLowerCase();
  if (host == kKomiUpdateApiHost) {
    return path.startsWith('/repos/komjordan/KomiRemote/');
  }
  if (host == kKomiUpdateWebHost) {
    return _komiGithubReleasePath(uri.pathSegments);
  }
  return false;
}

/// Release pages and assets only. A `..` segment is resolved by [Uri.parse]
/// before this runs, so a traversal that leaves `download/<tag>/` is rejected
/// unless it still lands on a tag page, the latest page, or one asset file.
bool _komiGithubReleasePath(List<String> segments) {
  if (segments.length < 3 ||
      segments[0] != 'komjordan' ||
      segments[1] != 'KomiRemote' ||
      segments[2] != 'releases') {
    return false;
  }
  if (segments.length == 4 && segments[3] == 'latest') return true;
  if (segments.length == 5 && segments[3] == 'tag') {
    return segments[4].isNotEmpty;
  }
  if (segments.length == 6 && segments[3] == 'download') {
    return segments[4].isNotEmpty && segments[5].isNotEmpty;
  }
  return false;
}

List<int>? _versionParts(String version) {
  if (!RegExp(r'^\d{1,6}(\.\d{1,6}){0,3}$').hasMatch(version)) return null;
  final parts = version.split('.').map(int.parse).toList();
  while (parts.length < 4) {
    parts.add(0);
  }
  return parts;
}

/// Accepts `v2.1.0` or `2.1.0`. Pre-release suffixes are rejected.
String? komiNormalizeReleaseTag(String tag) {
  var text = tag.trim();
  if (text.startsWith('v') || text.startsWith('V')) {
    text = text.substring(1);
  }
  if (_versionParts(text) == null) return null;
  return text;
}

/// Returns >0 when (aVersion, aBuild) is newer than (bVersion, bBuild),
/// 0 when equal and <0 when older. Returns null if a version is malformed.
int? komiCompareVersions(
    String aVersion, int aBuild, String bVersion, int bBuild) {
  final a = _versionParts(aVersion);
  final b = _versionParts(bVersion);
  if (a == null || b == null) return null;
  for (var i = 0; i < 4; i++) {
    if (a[i] != b[i]) return a[i].compareTo(b[i]);
  }
  return aBuild.compareTo(bBuild);
}

/// Collapses whitespace and keeps a short summary for the dialog.
String komiSummarizeNotes(String body) {
  final collapsed = body.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.length <= 400) return collapsed;
  return collapsed.substring(0, 400).trimRight();
}

/// Higher is a better installer for [platform] (`windows`, `macos`, `linux`)
/// and [arch] (`x64` or `arm64`). Zero means the asset is ignored.
int komiAssetScore(String name, String platform, String arch) {
  final lower = name.toLowerCase();
  if (lower.contains('android') ||
      lower.contains('.apk') ||
      lower.contains('ios') ||
      lower.endsWith('.ipa')) {
    return 0;
  }
  var score = 0;
  if (platform == 'windows') {
    if (lower.endsWith('.exe') ||
        lower.contains('windows') ||
        lower.contains('win')) {
      score = 10;
    } else {
      return 0;
    }
  } else if (platform == 'macos') {
    if (lower.endsWith('.dmg') ||
        lower.endsWith('.pkg') ||
        lower.contains('macos') ||
        lower.contains('darwin')) {
      score = 10;
    } else {
      return 0;
    }
  } else if (platform == 'linux') {
    if (lower.endsWith('.deb') ||
        lower.endsWith('.rpm') ||
        lower.endsWith('.appimage') ||
        lower.contains('linux')) {
      score = 10;
    } else {
      return 0;
    }
  } else {
    return 0;
  }
  final arm = arch == 'arm64' || arch == 'aarch64';
  final looksArm = lower.contains('arm64') || lower.contains('aarch64');
  final looksX64 = lower.contains('x64') ||
      lower.contains('amd64') ||
      lower.contains('x86_64');
  if (arm) {
    if (looksArm) score += 5;
    if (looksX64) score -= 3;
  } else {
    if (looksX64) score += 5;
    if (looksArm) score -= 3;
  }
  return score;
}

/// Parses a GitHub `/releases/latest` document. Any unexpected shape returns
/// null. [platform] and [arch] choose the asset; the release page is the
/// fallback when no asset URL is on the allow-list.
KomiUpdateInfo? komiParseGithubRelease(
  String body, {
  required String platform,
  required String arch,
}) {
  try {
    if (body.length > kKomiUpdateMaxBytes) return null;
    final data = jsonDecode(body);
    if (data is! Map) return null;
    final tag = data['tag_name'];
    if (tag is! String) return null;
    final version = komiNormalizeReleaseTag(tag);
    if (version == null) return null;
    final notesRaw = data['body'];
    final notes = komiSummarizeNotes(notesRaw is String ? notesRaw : '');
    Uri? fallback;
    final html = data['html_url'];
    if (html is String) {
      final uri = Uri.tryParse(html);
      if (komiIsAllowedUpdateUri(uri)) fallback = uri;
    }
    Uri? assetUrl;
    var best = 0;
    final assets = data['assets'];
    if (assets is List) {
      for (final asset in assets) {
        if (asset is! Map) continue;
        final name = asset['name'];
        final download = asset['browser_download_url'];
        if (name is! String || download is! String) continue;
        final score = komiAssetScore(name, platform, arch);
        if (score <= best) continue;
        final uri = Uri.tryParse(download);
        if (!komiIsAllowedUpdateUri(uri)) continue;
        best = score;
        assetUrl = uri;
      }
    }
    final url = assetUrl ?? fallback;
    if (url == null) return null;
    return KomiUpdateInfo(version, 0, url, notes);
  } catch (_) {
    return null;
  }
}

/// The update to announce, or null when the release is invalid or not newer
/// than [currentVersion]. Build numbers are not part of a GitHub tag.
KomiUpdateInfo? komiNewerUpdate(
  String body, {
  String currentVersion = kKomiCurrentVersion,
  String platform = 'linux',
  String arch = 'x64',
}) {
  final info =
      komiParseGithubRelease(body, platform: platform, arch: arch);
  if (info == null) return null;
  final cmp = komiCompareVersions(info.version, 0, currentVersion, 0);
  return (cmp != null && cmp > 0) ? info : null;
}

/// At most one check per 24h. A last-check time in the future (clock changed)
/// allows a new check.
bool komiUpdateCheckDue(int? lastCheckMs, int nowMs) {
  if (lastCheckMs == null || lastCheckMs <= 0) return true;
  if (lastCheckMs > nowMs) return true;
  return nowMs - lastCheckMs >= kKomiUpdateCheckInterval.inMilliseconds;
}

enum KomiManualUpdateKind {
  upToDate,
  noPublishedRelease,
  networkError,
  available,
}

class KomiManualUpdateResult {
  final KomiManualUpdateKind kind;
  final KomiUpdateInfo? info;

  const KomiManualUpdateResult(this.kind, [this.info]);
}

const String kKomiUpdateSectionTitle = 'Mises à jour';
const String kKomiUpdateCheckLabel = 'Vérifier les mises à jour';
const String kKomiUpdateCheckingMessage = 'Vérification en cours';
const String kKomiUpdateOpenLabel = 'Ouvrir la version';

/// French copy for the About page. The rest of that page is French as well.
String komiManualUpdateMessage(KomiManualUpdateKind kind, {String version = ''}) {
  switch (kind) {
    case KomiManualUpdateKind.upToDate:
      return 'Aucune mise à jour disponible';
    case KomiManualUpdateKind.noPublishedRelease:
      return 'Aucune version publiée';
    case KomiManualUpdateKind.networkError:
      return 'Erreur réseau';
    case KomiManualUpdateKind.available:
      final shown = version.trim();
      if (shown.isEmpty) return 'Nouvelle version disponible';
      return 'Nouvelle version disponible ($shown)';
  }
}

/// Classifies a real GitHub `/releases/latest` response. A body that does not
/// yield an allow-listed URL is a failure, not an update to open.
KomiManualUpdateResult komiClassifyManualUpdate({
  int? statusCode,
  String? body,
  bool transportError = false,
  String platform = 'linux',
  String arch = 'x64',
  String currentVersion = kKomiCurrentVersion,
}) {
  if (transportError || statusCode == null) {
    return const KomiManualUpdateResult(KomiManualUpdateKind.networkError);
  }
  if (statusCode == 404) {
    return const KomiManualUpdateResult(KomiManualUpdateKind.noPublishedRelease);
  }
  if (statusCode != 200 || body == null || body.isEmpty) {
    return const KomiManualUpdateResult(KomiManualUpdateKind.networkError);
  }
  final info = komiParseGithubRelease(body, platform: platform, arch: arch);
  if (info == null || !komiIsAllowedUpdateUri(info.url)) {
    return const KomiManualUpdateResult(KomiManualUpdateKind.networkError);
  }
  final cmp = komiCompareVersions(info.version, 0, currentVersion, 0);
  if (cmp == null) {
    return const KomiManualUpdateResult(KomiManualUpdateKind.networkError);
  }
  if (cmp > 0) {
    return KomiManualUpdateResult(KomiManualUpdateKind.available, info);
  }
  return const KomiManualUpdateResult(KomiManualUpdateKind.upToDate);
}
