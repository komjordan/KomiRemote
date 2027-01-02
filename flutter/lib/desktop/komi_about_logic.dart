import 'dart:io';

import 'package:flutter_hbb/desktop/komi_update_logic.dart';

const String kKomiLicenceUrl =
    'https://github.com/komjordan/KomiRemote/blob/main/LICENCE';
const String kKomiWindowsSourceUrl = 'https://github.com/komjordan/KomiRemote';
const String kKomiMacSourceUrl = 'https://github.com/komjordan/KomiRemote';
const String kKomiLegalNoticesUrl =
    'https://github.com/komjordan/KomiRemote/blob/main/docs/komiremote/LEGAL-NOTICES-KOMIREMOTE.md';

/// macOS and the other desktops currently publish the same tree.
String get kKomiSourceUrl =>
    Platform.isMacOS ? kKomiMacSourceUrl : kKomiWindowsSourceUrl;

/// Upstream engine shown in About. Same value as `UPSTREAM_VERSION`.
const String kKomiEngineName = 'RustDesk';
const String kKomiUpstreamVersion = '1.5.5';

const String kKomiAboutUpdateLabel = 'Rechercher une mise à jour';
const String kKomiAboutProductNameLead = 'Komi';
const String kKomiAboutProductNameAccent = 'Remote';
const String kKomiAboutTagline = 'Bureau à distance';
const String kKomiAboutVersionLabel = 'Version';
const String kKomiAboutBuildDateLabel = 'Date de compilation';
const String kKomiAboutEngineLabel = 'Moteur';
const String kKomiAboutFingerprintLabel = 'Empreinte numérique';
const String kKomiAboutUnavailable = 'Indisponible';

const String kKomiAboutFooterPrimary =
    '© 2026-2027 Axel KAMGAING KOM. Tous droits réservés sur les modifications.';
const String kKomiAboutFooterSecondary =
    'Basé sur RustDesk, © Purslane Tech Pte. Ltd. Licence GNU AGPL-3.0.';

const String kKomiAboutSourceLabel = 'Code source';
const String kKomiAboutLegalLabel = 'Mentions légales';
const String kKomiAboutLicenceLabel = 'Licence AGPL-3.0';

class KomiAboutLink {
  final String label;
  final String url;

  const KomiAboutLink(this.label, this.url);
}

/// The three About actions. Labels only: the URL is the target, not the text.
List<KomiAboutLink> komiAboutLinks() => [
      KomiAboutLink(kKomiAboutSourceLabel, kKomiSourceUrl),
      const KomiAboutLink(kKomiAboutLegalLabel, kKomiLegalNoticesUrl),
      const KomiAboutLink(kKomiAboutLicenceLabel, kKomiLicenceUrl),
    ];

class KomiAboutSnapshot {
  final String version;
  final String buildDate;
  final String fingerprint;
  final String platformLabel;
  final String engineVersion;

  const KomiAboutSnapshot({
    required this.version,
    required this.buildDate,
    required this.fingerprint,
    required this.platformLabel,
    this.engineVersion = kKomiUpstreamVersion,
  });
}

/// "Version 2.0" from a full version such as 2.0.0.
String komiVersionBadgeLabel(String version) {
  final raw = version.trim().isEmpty ? kKomiCurrentVersion : version.trim();
  return 'Version ${komiProductVersionLabel(raw)}';
}

String komiAboutPlatformLabel(String platform, String arch) {
  final os = switch (platform.trim().toLowerCase()) {
    'linux' => 'Linux',
    'windows' => 'Windows',
    'macos' => 'macOS',
    'android' => 'Android',
    'ios' => 'iOS',
    '' => '',
    _ => platform.trim(),
  };
  final cpu = arch.trim();
  if (os.isEmpty) return cpu;
  if (cpu.isEmpty) return os;
  return '$os $cpu';
}

String komiAboutVersionValue(String version, String platformLabel) {
  final shown = version.trim();
  final platform = platformLabel.trim();
  if (shown.isEmpty && platform.isEmpty) return kKomiAboutUnavailable;
  if (shown.isEmpty) return platform;
  if (platform.isEmpty) return shown;
  return '$shown ($platform)';
}

/// `YYYY-MM-DD HH:MM` from the build becomes `DD/MM/YYYY HH:MM`.
/// Any other real string is shown unchanged.
String komiAboutBuildDate(String raw) {
  final trimmed = raw.trim();
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})')
      .firstMatch(trimmed);
  if (match == null) {
    return trimmed.isEmpty ? kKomiAboutUnavailable : trimmed;
  }
  return '${match.group(3)}/${match.group(2)}/${match.group(1)} ${match.group(4)}:${match.group(5)}';
}

String komiAboutEngineValue([String version = kKomiUpstreamVersion]) {
  final shown = version.trim();
  if (shown.isEmpty) return kKomiEngineName;
  return '$kKomiEngineName $shown';
}

String komiAboutFingerprintValue(String fingerprint) {
  final shown = fingerprint.trim();
  return shown.isEmpty ? kKomiAboutUnavailable : shown;
}
