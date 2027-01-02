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

/// Vertical wash behind the home logo.
///
/// Dark stops are the À propos header: 180deg, #25302A to #23262B.
/// The light wash uses the same green family as the light accent, then
/// fades into the white panel so the dark wordmark stays readable.
class KomiLogoZoneGradient {
  final Color top;
  final Color bottom;

  const KomiLogoZoneGradient({required this.top, required this.bottom});

  static const dark = KomiLogoZoneGradient(
    top: Color(0xFF25302A),
    bottom: Color(0xFF23262B),
  );

  static const light = KomiLogoZoneGradient(
    top: Color(0xFFE7F4ED),
    bottom: Color(0xFFFFFFFF),
  );

  static KomiLogoZoneGradient of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  LinearGradient toLinear() => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      );
}

/// Full-width logo band. The connection-name section stays outside this widget.
class KomiLogoZoneBackdrop extends StatelessWidget {
  final Widget child;

  const KomiLogoZoneBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: KomiLogoZoneGradient.of(Theme.of(context).brightness)
            .toLinear(),
      ),
      child: child,
    );
  }
}

bool komiLeftUsesFrench(String locale) {
  final value = locale.toLowerCase().replaceAll('_', '-');
  return value == 'fr' || value.startsWith('fr-');
}

const int kKomiLeftNameMaxLength = 16;

/// Same option value as [kUsePermanentPassword], kept here so this file does
/// not import the server model.
const String kKomiLeftPermanentPassword = 'use-permanent-password';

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
  'current': 'Nom actuel',
  'copy': 'Copier l’ID',
  'copied': 'ID copié dans le presse-papiers',
  'theme': 'Changer le thème',
  'manual': 'Les connexions nécessitent une acceptation manuelle',
  'permanent': 'Seul le mot de passe permanent est utilisé',
  'noPassword': 'Mot de passe à usage unique indisponible',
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
  'current': 'Current name',
  'copy': 'Copy ID',
  'copied': 'ID copied to the clipboard',
  'theme': 'Switch theme',
  'manual': 'Connections require manual acceptance',
  'permanent': 'Only the permanent password is used',
  'noPassword': 'One-time password unavailable',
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

double _komiLeftTextWidth(BuildContext context, InlineSpan text) {
  final painter = TextPainter(
    text: text,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout(maxWidth: double.infinity);
  final width = painter.width;
  painter.dispose();
  return width;
}

/// "Nom actuel : …" shown only when no custom connection name is reserved.
///
/// The label stays visible. A name that does not fit the card is ellipsized
/// and the full value is available from the tooltip.
class KomiCurrentMachineNameLine extends StatelessWidget {
  final String name;
  final bool french;
  final Color labelColor;
  final Color nameColor;

  const KomiCurrentMachineNameLine({
    super.key,
    required this.name,
    required this.french,
    required this.labelColor,
    required this.nameColor,
  });

  @override
  Widget build(BuildContext context) {
    final label = '${komiLeftCopy('current', french: french)} : ';
    final labelStyle = TextStyle(
      fontSize: 12,
      height: 1.25,
      fontWeight: FontWeight.w500,
      color: labelColor,
    );
    final nameStyle = labelStyle.copyWith(
      color: nameColor,
      fontWeight: FontWeight.w600,
    );
    final span = TextSpan(
      style: labelStyle,
      children: [
        TextSpan(text: label),
        TextSpan(text: name, style: nameStyle),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final overflows =
            maxWidth.isFinite && _komiLeftTextWidth(context, span) > maxWidth;
        final line = Text.rich(
          span,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        );
        if (!overflows) return line;
        return Tooltip(message: name, child: line);
      },
    );
  }
}

/// Name field inside the card. The desktop theme fills every field and draws
/// an outline. Those must stay off so the card shows one flat background.
const InputDecoration komiLeftFlatFieldDecoration = InputDecoration(
  filled: false,
  isDense: true,
  isCollapsed: true,
  contentPadding: EdgeInsets.zero,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  disabledBorder: InputBorder.none,
  errorBorder: InputBorder.none,
  focusedErrorBorder: InputBorder.none,
);

/// True when the status can sit on the same row as the create button.
/// A long status moves under the full card width instead of wrapping in the
/// narrow gap beside the button.
bool komiLeftStatusFitsBesideButton({
  required double maxWidth,
  required double statusWidth,
  required double buttonWidth,
  double gap = 5,
}) {
  if (statusWidth <= 0) return true;
  if (!maxWidth.isFinite || maxWidth <= 0) return false;
  return statusWidth + gap + buttonWidth <= maxWidth;
}

enum KomiLeftPasswordKind {
  oneTime,
  manualApproval,
  permanentOnly,
  unavailable,
}

class KomiLeftPasswordView {
  final KomiLeftPasswordKind kind;
  final String? secret;
  final String status;
  final bool canReveal;
  final bool canRefresh;
  final bool canCopy;

  const KomiLeftPasswordView({
    required this.kind,
    required this.secret,
    required this.status,
    required this.canReveal,
    required this.canRefresh,
    required this.canCopy,
  });

  bool get hasSecret => secret != null && secret!.isNotEmpty;
}

/// `-` is the engine placeholder when no one-time password exists.
bool komiLeftPasswordIsPlaceholder(String raw) {
  final value = raw.trim();
  return value.isEmpty || value == '-';
}

/// Decides the one-time password row.
///
/// Manual approval and permanent-only verification have no one-time password.
/// A placeholder is never masked into a dot. Reveal and refresh stay off in
/// those cases. The approve mode itself is left unchanged.
KomiLeftPasswordView komiLeftPasswordView({
  required String raw,
  required String approveMode,
  required String verificationMethod,
  required bool french,
}) {
  String text(String key) => komiLeftCopy(key, french: french);

  KomiLeftPasswordView absent(KomiLeftPasswordKind kind, String key) {
    return KomiLeftPasswordView(
      kind: kind,
      secret: null,
      status: text(key),
      canReveal: false,
      canRefresh: false,
      canCopy: false,
    );
  }

  if (approveMode == 'click') {
    return absent(KomiLeftPasswordKind.manualApproval, 'manual');
  }
  if (verificationMethod == kKomiLeftPermanentPassword) {
    return absent(KomiLeftPasswordKind.permanentOnly, 'permanent');
  }
  if (komiLeftPasswordIsPlaceholder(raw)) {
    return absent(KomiLeftPasswordKind.unavailable, 'noPassword');
  }
  return KomiLeftPasswordView(
    kind: KomiLeftPasswordKind.oneTime,
    secret: raw,
    status: '',
    canReveal: true,
    canRefresh: true,
    canCopy: true,
  );
}

/// Masked dots for a real one-time password. Placeholders yield nothing.
String komiLeftMaskedPassword(String secret) {
  if (komiLeftPasswordIsPlaceholder(secret)) return '';
  return '•' * secret.length;
}

/// Three bordered actions: 30 px each, with 6 px between them.
const double kKomiLeftPasswordActionsWidth = 30 * 3 + 6 * 2;

const double _kKomiLeftPasswordActionGap = 8;

/// Status line of the one-time password card.
///
/// The explanation keeps the full card width. When that sentence and the
/// actions fit on one line, the actions sit just after the text. Otherwise
/// they move to the next line as one compact group, aligned with the text.
class KomiLeftPasswordStatus extends StatelessWidget {
  final String status;
  final TextStyle style;
  final Widget actions;
  final double actionsWidth;

  const KomiLeftPasswordStatus({
    super.key,
    required this.status,
    required this.style,
    required this.actions,
    this.actionsWidth = kKomiLeftPasswordActionsWidth,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final painter = TextPainter(
          text: TextSpan(text: status, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: double.infinity);
        final textWidth = painter.width;
        painter.dispose();
        final beside = maxWidth.isFinite &&
            textWidth + _kKomiLeftPasswordActionGap + actionsWidth <=
                maxWidth - 1;
        if (beside) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                status,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: style,
              ),
              const SizedBox(width: _kKomiLeftPasswordActionGap),
              actions,
            ],
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: maxWidth,
              child: Text(status, style: style),
            ),
            const SizedBox(height: _kKomiLeftPasswordActionGap),
            actions,
          ],
        );
      },
    );
  }
}
