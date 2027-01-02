import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';

/// Key read from the existing Rust install probe (`mainGetCommonSync`).
const String kKomiWindowsInstallFactsKey = 'komi-windows-install-facts';

/// Mockup sentence for the portable banner. The shared `install_tip` still
/// says RustDesk, so the KomiRemote wording stays in this file.
const String kKomiPortableTitleFr = 'Version portable';

const String kKomiPortableBannerFr =
    'Komi Remote n’est pas installé, ce qui peut limiter son utilisation à cause de l’UAC. Cliquez ci-dessous pour l’installer.';

const String kKomiPortableActionFr = 'Installer';

const String kKomiPortableTitleEn = 'Portable version';

const String kKomiPortableBannerEn =
    'Komi Remote is not installed, which can limit its use because of UAC. Click below to install it.';

bool _frenchLocale(String locale) {
  final language = locale.trim().toLowerCase().split(RegExp(r'[_-]')).first;
  return language == 'fr';
}

class KomiPortableCopy {
  final String title;
  final String message;
  final String action;

  const KomiPortableCopy({
    required this.title,
    required this.message,
    required this.action,
  });
}

const KomiPortableCopy kKomiPortableCopyFr = KomiPortableCopy(
  title: kKomiPortableTitleFr,
  message: kKomiPortableBannerFr,
  action: kKomiPortableActionFr,
);

const KomiPortableCopy kKomiPortableCopyEn = KomiPortableCopy(
  title: kKomiPortableTitleEn,
  message: kKomiPortableBannerEn,
  action: 'Install',
);

KomiPortableCopy komiPortableCopyForLocale(
  String locale, {
  String Function(String key)? translate,
}) {
  if (_frenchLocale(locale)) return kKomiPortableCopyFr;
  if (translate == null) return kKomiPortableCopyEn;
  final action = translate('Install').trim();
  var message = translate('install_tip').trim();
  if (message.isEmpty || message == 'install_tip') {
    message = kKomiPortableBannerEn;
  } else {
    message = message.replaceAll('RustDesk', 'Komi Remote');
  }
  final title = translate('komi_portable_banner_title').trim();
  return KomiPortableCopy(
    title: title.isEmpty || title == 'komi_portable_banner_title'
        ? kKomiPortableTitleEn
        : title,
    message: message,
    action: action.isEmpty ? kKomiPortableCopyEn.action : action,
  );
}

/// Facts used to decide whether the running executable is the installed copy.
class KomiInstallFacts {
  final bool available;
  final String currentExecutable;
  final String portableRuntimeName;
  final String registeredLocation;
  final String installDirectory;
  final String installExe;
  final bool installFileExists;
  final bool serviceInstalled;
  final bool legacyInstallFileExists;

  const KomiInstallFacts({
    required this.available,
    required this.currentExecutable,
    required this.portableRuntimeName,
    required this.registeredLocation,
    required this.installDirectory,
    required this.installExe,
    required this.installFileExists,
    required this.serviceInstalled,
    required this.legacyInstallFileExists,
  });

  factory KomiInstallFacts.unavailable({
    required String currentExecutable,
    required String portableRuntimeName,
    required bool legacyInstallFileExists,
  }) {
    return KomiInstallFacts(
      available: false,
      currentExecutable: currentExecutable,
      portableRuntimeName: portableRuntimeName,
      registeredLocation: '',
      installDirectory: '',
      installExe: '',
      installFileExists: false,
      serviceInstalled: false,
      legacyInstallFileExists: legacyInstallFileExists,
    );
  }
}

KomiInstallFacts komiInstallFactsFromJson(
  String raw, {
  required String currentExecutable,
  required String portableRuntimeName,
  required bool legacyInstallFileExists,
}) {
  KomiInstallFacts missing() => KomiInstallFacts.unavailable(
        currentExecutable: currentExecutable,
        portableRuntimeName: portableRuntimeName,
        legacyInstallFileExists: legacyInstallFileExists,
      );
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return missing();
    if (!decoded.containsKey('registeredLocation') ||
        !decoded.containsKey('serviceInstalled') ||
        !decoded.containsKey('installDirectory') ||
        !decoded.containsKey('installExe') ||
        !decoded.containsKey('installFileExists')) {
      return missing();
    }
    String text(String key) =>
        decoded[key] is String ? decoded[key] as String : '';
    return KomiInstallFacts(
      available: true,
      currentExecutable: currentExecutable,
      portableRuntimeName: portableRuntimeName,
      registeredLocation: text('registeredLocation'),
      installDirectory: text('installDirectory'),
      installExe: text('installExe'),
      installFileExists: decoded['installFileExists'] == true,
      serviceInstalled: decoded['serviceInstalled'] == true,
      legacyInstallFileExists: legacyInstallFileExists,
    );
  } catch (_) {
    return missing();
  }
}

/// Windows path compare used for the install directory. Separators and case
/// are ignored. A longer sibling folder is not treated as the same directory.
String komiNormalizeWindowsPath(String path) {
  var value = path.trim();
  const prefix = '\\\\?\\';
  if (value.startsWith(prefix)) {
    value = value.substring(prefix.length);
  }
  value = value.replaceAll('/', '\\');
  value = value.replaceAll(RegExp(r'\\+'), r'\');
  while (value.length > 3 && value.endsWith('\\')) {
    value = value.substring(0, value.length - 1);
  }
  return value.toLowerCase();
}

bool komiWindowsPathIsInside(String current, String directory) {
  final file = komiNormalizeWindowsPath(current);
  final dir = komiNormalizeWindowsPath(directory);
  if (file.isEmpty || dir.isEmpty) return false;
  if (file == dir) return true;
  return file.startsWith('$dir\\');
}

/// True when this process is the installed Windows binary.
///
/// The real install path wins, even when `RUSTDESK_APPNAME` was inherited by
/// that binary. A registry install location matches when the current
/// executable lives in it. Otherwise the Windows service must be registered
/// and the executable must be the installed file or sit in that install
/// directory. When the Rust facts are missing, a portable runtime name stays
/// portable and the previous file-exists check is kept.
bool komiCurrentBinaryIsInstalled(KomiInstallFacts facts) {
  final portableRuntime = facts.portableRuntimeName.trim().isNotEmpty;
  if (!facts.available) {
    if (portableRuntime) return false;
    return facts.legacyInstallFileExists;
  }
  final current = komiNormalizeWindowsPath(facts.currentExecutable);
  if (current.isEmpty) return false;
  if (komiWindowsPathIsInside(current, facts.registeredLocation)) return true;
  if (!facts.serviceInstalled) return false;
  final exe = komiNormalizeWindowsPath(facts.installExe);
  if (facts.installFileExists && exe.isNotEmpty && current == exe) return true;
  return komiWindowsPathIsInside(current, facts.installDirectory);
}

enum KomiHelpCardChoice { portableBanner, daemonInstall, systemInstall, none }

/// Which Windows help card the home pane should show.
///
/// KomiRemote uses [binaryInstalled] (current executable). Other builds keep
/// the previous file-exists check in [legacyInstalled].
KomiHelpCardChoice komiWindowsHelpCardChoice({
  required bool isKomiRemote,
  required bool installationDisabled,
  required bool legacyInstalled,
  required bool serviceInstalled,
  required bool serviceStopped,
  required bool outgoingOnly,
  required bool binaryInstalled,
  bool hideHelpCards = false,
}) {
  if (installationDisabled) return KomiHelpCardChoice.none;
  final installed = isKomiRemote ? binaryInstalled : legacyInstalled;
  if (installed && !outgoingOnly && !serviceStopped && !serviceInstalled) {
    return KomiHelpCardChoice.daemonInstall;
  }
  if (!installed) {
    if (isKomiRemote) {
      // Same rule as the old install card: hide-help-cards removes it.
      // The service card above stays visible.
      if (hideHelpCards) return KomiHelpCardChoice.none;
      return KomiHelpCardChoice.portableBanner;
    }
    return KomiHelpCardChoice.systemInstall;
  }
  return KomiHelpCardChoice.none;
}

class KomiPortableBanner extends StatelessWidget {
  const KomiPortableBanner({
    super.key,
    required this.onInstall,
    this.copy,
  });

  final VoidCallback onInstall;
  final KomiPortableCopy? copy;

  @override
  Widget build(BuildContext context) {
    final palette = KomiPalette.of(context);
    final text =
        copy ?? komiPortableCopyForLocale(localeName, translate: translate);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: const Color(0xFF4FBB85).withOpacity(0.55),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.install_desktop_outlined,
                size: 20,
                color: palette.accent,
              ),
              const SizedBox(height: 4),
              Text(
                text.title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.muted,
                  fontSize: 12,
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text.message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.text,
                  fontSize: 13,
                  height: 1.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: 150,
                height: 40,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF4FBB85),
                    foregroundColor: const Color(0xFF10261B),
                    elevation: 0,
                    padding: const EdgeInsets.all(6),
                    minimumSize: const Size(150, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  onPressed: onInstall,
                  child: Text(text.action),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
