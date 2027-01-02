import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';

import 'komi_peer_tabs.dart';

const Color kKomiConnectButton = Color(0xFF4FBB85);
const Color kKomiConnectButtonText = Color(0xFF10261B);
const Color kKomiConnectButtonDivider = Color(0xFF3B9E70);

/// Placeholder du champ. Le français de la maquette reste local pour ne pas
/// modifier les fichiers de traduction communs.
String komiConnectFieldHint(
    String languageCode, String translatedEnterRemoteId) {
  const french = 'Saisissez l\u2019ID ou le nom du poste\u2026';
  final code = languageCode.toLowerCase();
  if (code == 'fr' || code.startsWith('fr_') || code.startsWith('fr-')) {
    return french;
  }
  // La langue de l'application peut être le français alors que la locale
  // Flutter reste celle du système. On reconnaît alors l'ancienne traduction.
  const legacyFrench = 'Saisissez l\u2019ID de l\u2019appareil distant';
  if (translatedEnterRemoteId == legacyFrench) {
    return french;
  }
  return translatedEnterRemoteId;
}

/// Carte « Contrôler un bureau à distance » : titre à gauche, champ, bouton.
class KomiConnectCard extends StatelessWidget {
  final String title;
  final String helpTooltip;
  final VoidCallback? onHelp;
  final Widget input;
  final Widget connectButton;

  const KomiConnectCard({
    super.key,
    required this.title,
    required this.helpTooltip,
    required this.input,
    required this.connectButton,
    this.onHelp,
  });

  @override
  Widget build(BuildContext context) {
    final palette = KomiPalette.of(context);
    final narrow =
        MediaQuery.sizeOf(context).width < kKomiPeerTabsWideWindow;
    return Container(
      key: const Key('komi-connect-card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  key: const Key('komi-connect-title'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    color: palette.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              IconButton(
                tooltip: helpTooltip,
                onPressed: onHelp,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                icon: Icon(Icons.help_outline, size: 15, color: palette.muted),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _fieldChrome(palette)),
              SizedBox(width: narrow ? 8 : 10),
              connectButton,
            ],
          ),
        ],
      ),
    );
  }

  Widget _fieldChrome(KomiPalette palette) {
    return Container(
      height: 46,
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: palette.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Row(
        children: [
          Icon(Icons.search,
              key: const Key('komi-connect-search'),
              size: 17,
              color: palette.muted),
          const SizedBox(width: 10),
          Expanded(child: input),
        ],
      ),
    );
  }
}

/// Bouton scindé « Se connecter » et menu des modes de connexion.
class KomiConnectSplitButton extends StatelessWidget {
  final String label;
  final bool menuOpen;
  final VoidCallback onConnect;
  final void Function(Offset globalPosition) onMenu;

  const KomiConnectSplitButton({
    super.key,
    required this.label,
    required this.menuOpen,
    required this.onConnect,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    Offset menuAnchor = Offset.zero;
    final narrow =
        MediaQuery.sizeOf(context).width < kKomiPeerTabsWideWindow;
    return SizedBox(
      height: 46,
      child: Material(
        color: kKomiConnectButton,
        borderRadius: BorderRadius.circular(7),
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              key: const Key('komi-connect-button'),
              onTap: onConnect,
              child: Padding(
                padding:
                    EdgeInsets.symmetric(horizontal: narrow ? 13 : 20),
                child: Center(
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: kKomiConnectButtonText,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(
              width: 1,
              height: 46,
              child: ColoredBox(color: kKomiConnectButtonDivider),
            ),
            GestureDetector(
              key: const Key('komi-connect-menu'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => menuAnchor = details.globalPosition,
              onTap: () => onMenu(menuAnchor),
              child: SizedBox(
                width: 36,
                height: 46,
                child: Center(
                  child: Transform.rotate(
                    angle: menuOpen ? math.pi : 0,
                    child: const Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: kKomiConnectButtonText,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
