import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_public_names.dart';

/// Mockup C-final column width. Wide layout (1400) is 280, narrow (900) is 260.
double komiLeftPanelWidthFor(double windowWidth, {bool incomingOnly = false}) {
  if (incomingOnly || windowWidth >= 1100) return 280;
  return 260;
}

/// Colors taken from the validated C-final stylesheet.
class KomiLeftPalette {
  final Color panel;
  final Color card;
  final Color line;
  final Color text;
  final Color muted;
  final Color accent;
  final Color field;

  const KomiLeftPalette({
    required this.panel,
    required this.card,
    required this.line,
    required this.text,
    required this.muted,
    required this.accent,
    required this.field,
  });

  static const dark = KomiLeftPalette(
    panel: Color(0xFF1E2126),
    card: Color(0xFF25282E),
    line: Color(0xFF353941),
    text: Color(0xFFECEEF1),
    muted: Color(0xFFA7ADB7),
    accent: Color(0xFF4FBB85),
    field: Color(0xFF16181C),
  );

  static const light = KomiLeftPalette(
    panel: Color(0xFFFFFFFF),
    card: Color(0xFFF1F2F4),
    line: Color(0xFFD9DDE2),
    text: Color(0xFF202329),
    muted: Color(0xFF5F6671),
    accent: Color(0xFF238454),
    field: Color(0xFFF6F7F9),
  );

  static KomiLeftPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

bool komiLeftUsesFrench(String locale) {
  final value = locale.toLowerCase().replaceAll('_', '-');
  return value == 'fr' || value.startsWith('fr-');
}

const int kKomiLeftNameMaxLength = 16;

const Map<String, String> _kKomiLeftFrench = {
  'address': 'Votre adresse / ID',
  'help':
      'Choisissez un nom facile à retenir, utilisable à la place de votre ID.',
  'available': 'Nom disponible',
  'unavailable': 'Nom indisponible',
  'invalid': 'Nom invalide',
  'checking': 'Vérification en cours',
  'registered': 'Nom déjà enregistré',
  'error': 'Erreur',
  'service': 'Service de noms indisponible',
  'locked': 'Modification du nom désactivée',
  'offline': 'Connexion au serveur requise',
  'create': 'Créer ce nom',
  'copy': 'Copier l’ID',
  'copied': 'ID copié dans le presse-papiers',
  'theme': 'Changer le thème',
};

const Map<String, String> _kKomiLeftEnglish = {
  'address': 'Your address / ID',
  'help':
      'Choose a name that is easy to remember and can be used instead of your ID.',
  'available': 'Name available',
  'unavailable': 'Name unavailable',
  'invalid': 'Invalid name',
  'checking': 'Checking',
  'registered': 'Name already registered',
  'error': 'Error',
  'service': 'Name service unavailable',
  'locked': 'Name changes are disabled',
  'offline': 'Server connection required',
  'create': 'Create this name',
  'copy': 'Copy ID',
  'copied': 'ID copied to the clipboard',
  'theme': 'Switch theme',
};

/// Local labels for the left panel. Missing keys stay in this file so the
/// shared language catalogs are left untouched.
String komiLeftCopy(String key, {required bool french}) {
  final table = french ? _kKomiLeftFrench : _kKomiLeftEnglish;
  return table[key] ?? _kKomiLeftEnglish[key] ?? key;
}

Iterable<String> komiLeftFrenchCopies() => _kKomiLeftFrench.values;

String normalizeKomiHomeAlias(String raw) => raw.trim().toLowerCase();

enum KomiLeftNamePhase {
  idle,
  invalid,
  checking,
  available,
  unavailable,
  error,
  registered,
  locked,
  serviceUnavailable,
  offline,
}

class KomiLeftNameView {
  final KomiLeftNamePhase phase;
  final String status;
  final bool canCreate;
  final String? operation;
  final int length;

  const KomiLeftNameView({
    required this.phase,
    required this.status,
    required this.canCreate,
    required this.operation,
    required this.length,
  });
}

/// Decides what the home name field may claim.
///
/// "Nom disponible" is returned only when [available] was confirmed for the
/// exact alias now in the field, the name service is configured, changes are
/// allowed, and the rendezvous server is connected. A stale or missing answer
/// never counts as available.
KomiLeftNameView komiLeftNameView({
  required String raw,
  required String? confirmedAlias,
  required bool serviceReady,
  required bool changeDisabled,
  required bool serverReady,
  required bool checking,
  required String? checkingAlias,
  required String? checkedAlias,
  required bool? available,
  required String? errorText,
  required bool french,
}) {
  String text(String key) => komiLeftCopy(key, french: french);
  final normalized = normalizeKomiHomeAlias(raw);
  final length = normalized.length;
  final confirmed = confirmedAlias != null && validKomiAlias(confirmedAlias)
      ? confirmedAlias
      : null;

  KomiLeftNameView result(KomiLeftNamePhase phase, String status,
      {bool canCreate = false, String? operation}) {
    return KomiLeftNameView(
      phase: phase,
      status: status,
      canCreate: canCreate,
      operation: operation,
      length: length,
    );
  }

  if (normalized.isEmpty) {
    return result(KomiLeftNamePhase.idle, '');
  }
  if (!validKomiAlias(normalized)) {
    return result(KomiLeftNamePhase.invalid, text('invalid'));
  }
  if (confirmed != null && normalized == confirmed) {
    return result(KomiLeftNamePhase.registered, text('registered'));
  }
  if (changeDisabled) {
    return result(KomiLeftNamePhase.locked, text('locked'));
  }
  if (!serviceReady) {
    return result(KomiLeftNamePhase.serviceUnavailable, text('service'));
  }
  if (checking && checkingAlias == normalized) {
    return result(KomiLeftNamePhase.checking, text('checking'));
  }
  if (checkedAlias == normalized &&
      errorText != null &&
      errorText.trim().isNotEmpty) {
    return result(KomiLeftNamePhase.error, errorText.trim());
  }
  if (checkedAlias == normalized && available == true) {
    if (!serverReady) {
      return result(KomiLeftNamePhase.offline, text('offline'));
    }
    final operation = komiNameDialogOperation(confirmed, normalized);
    return result(
      KomiLeftNamePhase.available,
      text('available'),
      canCreate: operation != null,
      operation: operation,
    );
  }
  if (checkedAlias == normalized && available == false) {
    return result(KomiLeftNamePhase.unavailable, text('unavailable'));
  }
  return result(KomiLeftNamePhase.idle, '');
}
