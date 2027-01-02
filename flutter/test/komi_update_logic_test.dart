import 'package:flutter_hbb/desktop/komi_update_logic.dart';
import 'package:flutter_test/flutter_test.dart';

const _html =
    'https://github.com/komjordan/KomiRemote/releases/tag/v2.1.0';

String release({
  String tag = 'v2.1.0',
  String body = 'Notes de version',
  String? html,
  List<Map<String, String>> assets = const [],
}) {
  final encodedAssets = assets
      .map((asset) =>
          '{"name":${jsonString(asset['name']!)},"browser_download_url":${jsonString(asset['url']!)}}')
      .join(',');
  return '{"tag_name":${jsonString(tag)},"body":${jsonString(body)},"html_url":${jsonString(html ?? _html)},"assets":[$encodedAssets]}';
}

String jsonString(String value) {
  final escaped = value
      .replaceAll(r'\', r'\\')
      .replaceAll('"', r'\"')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r')
      .replaceAll('\t', r'\t');
  return '"$escaped"';
}

void main() {
  test('only this repository on GitHub is allowed', () {
    expect(komiIsAllowedUpdateUri(Uri.parse(kKomiUpdateManifestUrl)), isTrue);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://api.github.com/repos/komjordan/KomiRemote/releases/123')),
        isTrue);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/KomiRemote.exe')),
        isTrue);
    expect(komiIsAllowedUpdateUri(Uri.parse(_html)), isTrue);
    expect(
        komiIsAllowedUpdateUri(
            Uri.parse('http://api.github.com/repos/komjordan/KomiRemote/releases/latest')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://user@api.github.com/repos/komjordan/KomiRemote/releases/latest')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://api.github.com:8443/repos/komjordan/KomiRemote/releases/latest')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://api.github.com.evil/repos/komjordan/KomiRemote/releases/latest')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(
            Uri.parse('https://evil.example/komi.html')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(
            Uri.parse('https://komjordan.fr/komi-version.json')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://api.github.com/repos/other/KomiRemote/releases/latest')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://github.com/komjordan/KomiRemote/issues/1')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/../../evil')),
        isFalse);
    expect(
        komiIsAllowedUpdateUri(Uri.parse(
            'https://api.github.com/repos/komjordan/KomiRemote/releases/latest#frag')),
        isFalse);
  });

  test('version comparison is numeric and rejects suffixes', () {
    expect(komiCompareVersions('2.1.0', 0, '2.0.0', 0)! > 0, isTrue);
    expect(komiCompareVersions('2.0.0', 0, '2.0.0', 0), 0);
    expect(komiCompareVersions('1.9.0', 0, '2.0.0', 0)! < 0, isTrue);
    expect(komiCompareVersions('2.10.0', 0, '2.9.0', 0)! > 0, isTrue);
    expect(komiCompareVersions('2.0.0', 2, '2.0.0', 1)! > 0, isTrue);
    expect(komiCompareVersions('abc', 1, '2.0.0', 0), isNull);
    expect(komiNormalizeReleaseTag('v2.1.0'), '2.1.0');
    expect(komiNormalizeReleaseTag('2.1.0'), '2.1.0');
    expect(komiNormalizeReleaseTag('V2.1.0'), '2.1.0');
    expect(komiNormalizeReleaseTag('2.1.0-beta'), isNull);
    expect(komiNormalizeReleaseTag('latest'), isNull);
  });

  test('a newer GitHub release is announced and an older one is not', () {
    expect(komiNewerUpdate(release(tag: 'v2.0.0')), isNull);
    expect(komiNewerUpdate(release(tag: '2.0.0')), isNull);
    expect(komiNewerUpdate(release(tag: 'v1.9.9')), isNull);
    expect(komiNewerUpdate(release(tag: 'v2.1.0-beta')), isNull);
    final info = komiNewerUpdate(release(tag: 'v2.1.0', body: 'Correctif\nréseau'));
    expect(info, isNotNull);
    expect(info!.version, '2.1.0');
    expect(info.build, 0);
    expect(info.notes, 'Correctif réseau');
    expect(info.url.toString(), _html);
    expect(komiNewerUpdate('not json'), isNull);
    expect(komiNewerUpdate('[]'), isNull);
    expect(komiNewerUpdate('{"tag_name":"v2.1.0"}'), isNull);
  });

  test('asset URL is preferred when it matches the platform', () {
    const linuxDeb =
        'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/KomiRemote-linux-x64.deb';
    const linuxArm =
        'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/KomiRemote-linux-arm64.deb';
    const windows =
        'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/KomiRemote-windows-x64.exe';
    const macArm =
        'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/KomiRemote-macos-arm64.dmg';
    const macIntel =
        'https://github.com/komjordan/KomiRemote/releases/download/v2.1.0/KomiRemote-macos-x86_64.dmg';
    const evil =
        'https://evil.example/KomiRemote.exe';
    final body = release(assets: [
      {'name': 'KomiRemote-android.apk', 'url': linuxDeb.replaceAll('.deb', '.apk')},
      {'name': 'KomiRemote-linux-arm64.deb', 'url': linuxArm},
      {'name': 'KomiRemote-linux-x64.deb', 'url': linuxDeb},
      {'name': 'KomiRemote-windows-x64.exe', 'url': windows},
      {'name': 'KomiRemote-macos-x86_64.dmg', 'url': macIntel},
      {'name': 'KomiRemote-macos-arm64.dmg', 'url': macArm},
      {'name': 'evil.exe', 'url': evil},
    ]);
    expect(komiNewerUpdate(body, platform: 'linux', arch: 'x64')!.url.toString(),
        linuxDeb);
    expect(komiNewerUpdate(body, platform: 'linux', arch: 'arm64')!.url.toString(),
        linuxArm);
    expect(
        komiNewerUpdate(body, platform: 'windows', arch: 'x64')!.url.toString(),
        windows);
    expect(komiNewerUpdate(body, platform: 'macos', arch: 'arm64')!.url.toString(),
        macArm);
    expect(komiNewerUpdate(body, platform: 'macos', arch: 'x64')!.url.toString(),
        macIntel);
    final windowsOnly = release(assets: [
      {'name': 'KomiRemote-windows-x64.exe', 'url': windows},
    ]);
    expect(
        komiNewerUpdate(windowsOnly, platform: 'macos', arch: 'arm64')!
            .url
            .toString(),
        _html);
    final noAsset = release(assets: [
      {'name': 'notes.txt', 'url': 'https://github.com/komjordan/KomiRemote/blob/main/README.md'},
    ]);
    expect(komiNewerUpdate(noAsset)!.url.toString(), _html);
    final evilPage = release(
        html: 'https://komjordan.fr/komi.html',
        assets: [
          {'name': 'KomiRemote.exe', 'url': evil},
        ]);
    expect(komiNewerUpdate(evilPage, platform: 'windows'), isNull);
  });

  test('notes are truncated and whitespace is collapsed', () {
    expect(komiSummarizeNotes('  a \n\n b\t'), 'a b');
    expect(komiSummarizeNotes('x' * 500).length, 400);
  });

  test('product label keeps major.minor', () {
    expect(komiProductVersionLabel(), '2.0');
    expect(komiProductVersionLabel('2.1.0'), '2.1');
    expect(kKomiCurrentVersion, '2.0.0');
    expect(kKomiCurrentBuild, 95);
  });

  test('check runs at most once per 24h', () {
    const day = 24 * 60 * 60 * 1000;
    const now = 1000 * day;
    expect(komiUpdateCheckDue(null, now), isTrue);
    expect(komiUpdateCheckDue(now - day + 1, now), isFalse);
    expect(komiUpdateCheckDue(now - day, now), isTrue);
    expect(komiUpdateCheckDue(now + 5000, now), isTrue);
  });

  test('manual check reports the real GitHub outcomes', () {
    expect(
      komiClassifyManualUpdate(statusCode: 404, body: '{"message":"Not Found"}')
          .kind,
      KomiManualUpdateKind.noPublishedRelease,
    );
    expect(
      komiClassifyManualUpdate(statusCode: 200, body: release(tag: 'v2.0.0'))
          .kind,
      KomiManualUpdateKind.upToDate,
    );
    expect(
      komiClassifyManualUpdate(statusCode: 200, body: release(tag: 'v1.9.0'))
          .kind,
      KomiManualUpdateKind.upToDate,
    );
    final newer = komiClassifyManualUpdate(
      statusCode: 200,
      body: release(tag: 'v2.1.0'),
    );
    expect(newer.kind, KomiManualUpdateKind.available);
    expect(newer.info!.version, '2.1.0');
    expect(komiIsAllowedUpdateUri(newer.info!.url), isTrue);

    expect(komiClassifyManualUpdate(statusCode: null).kind,
        KomiManualUpdateKind.networkError);
    expect(
      komiClassifyManualUpdate(statusCode: 200, transportError: true, body: release())
          .kind,
      KomiManualUpdateKind.networkError,
    );
    expect(komiClassifyManualUpdate(statusCode: 500, body: 'oops').kind,
        KomiManualUpdateKind.networkError);
    expect(komiClassifyManualUpdate(statusCode: 302, body: '').kind,
        KomiManualUpdateKind.networkError);
    expect(komiClassifyManualUpdate(statusCode: 200, body: '').kind,
        KomiManualUpdateKind.networkError);
    expect(komiClassifyManualUpdate(statusCode: 200, body: 'not json').kind,
        KomiManualUpdateKind.networkError);
    expect(
      komiClassifyManualUpdate(
        statusCode: 200,
        body: release(
          html: 'https://evil.example/komi.html',
          assets: [
            {
              'name': 'KomiRemote.exe',
              'url': 'https://evil.example/KomiRemote.exe',
            },
          ],
        ),
        platform: 'windows',
      ).kind,
      KomiManualUpdateKind.networkError,
    );
  });

  test('manual update messages stay explicit and plain', () {
    final messages = [
      kKomiUpdateSectionTitle,
      kKomiUpdateCheckLabel,
      kKomiUpdateCheckingMessage,
      kKomiUpdateOpenLabel,
      komiManualUpdateMessage(KomiManualUpdateKind.upToDate),
      komiManualUpdateMessage(KomiManualUpdateKind.noPublishedRelease),
      komiManualUpdateMessage(KomiManualUpdateKind.networkError),
      komiManualUpdateMessage(KomiManualUpdateKind.available, version: '2.1.0'),
    ];
    expect(messages, [
      'Mises à jour',
      'Vérifier les mises à jour',
      'Vérification en cours',
      'Ouvrir la version',
      'Aucune mise à jour disponible',
      'Aucune version publiée',
      'Erreur réseau',
      'Nouvelle version disponible (2.1.0)',
    ]);
    for (final message in messages) {
      expect(message.contains('!'), isFalse, reason: message);
      expect(message.contains('—'), isFalse, reason: message);
      expect(message.contains('–'), isFalse, reason: message);
    }
  });
}
