const String kOptionKomiDeviceName = 'komi-device-name';
const int kMaxKomiDeviceNameCharacters = 64;

/// Preserve Unicode letters and accents, reject control characters, normalize
/// whitespace, and limit by Unicode code points rather than UTF-16 units.
String sanitizeKomiDeviceName(String value) {
  final withoutControls =
      value.replaceAll(RegExp(r'[\u0000-\u001F\u007F-\u009F]'), ' ');
  final normalized = withoutControls.trim().replaceAll(RegExp(r'\s+'), ' ');
  return String.fromCharCodes(
      normalized.runes.take(kMaxKomiDeviceNameCharacters));
}

/// No confirmed naming service is available. Never use the legacy local alias
/// as a public name; keep the fallback aligned with the native advertised name.
String komiAutomaticDeviceName(String hostname) {
  final cleanHostname = sanitizeKomiDeviceName(hostname);
  return cleanHostname.isNotEmpty ? cleanHostname : 'Komi Remote';
}

/// Name shown when no custom connection name is reserved.
///
/// A real stored device name wins when [configuredDeviceName] is non-empty
/// after sanitization. Otherwise the live hostname is used, the same fallback
/// the home screen showed before the creation field. The legacy
/// `komi-device-name` option is not a verified name and must not be passed
/// here. The result is display-only: it is not checked against custom-name
/// rules and must not be written to the registry or copied into the field.
String komiVisibleMachineName({
  required String hostname,
  String configuredDeviceName = '',
}) {
  final configured = sanitizeKomiDeviceName(configuredDeviceName);
  if (configured.isNotEmpty) return configured;
  return komiAutomaticDeviceName(hostname);
}

String komiRecentPrimaryName({
  required String alias,
  required String hostname,
  required String id,
}) {
  final cleanAlias = alias.trim();
  if (cleanAlias.isNotEmpty) return cleanAlias;
  final cleanHostname = hostname.trim();
  if (cleanHostname.isNotEmpty) return cleanHostname;
  return id;
}
