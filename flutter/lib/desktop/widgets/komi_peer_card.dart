import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';

const double kKomiPeerCardHeight = 122;
const double kKomiPeerCardRadius = 9;
const double kKomiPeerCardFootHeight = 33;
const double kKomiPeerCardGap = 12;
const double kKomiPeerCardIconSize = 32;

/// Colonnes de la maquette : 5 au-delà de 960 px de grille, 3 entre 480 et 760.
int komiPeerGridColumns(double gridWidth) {
  if (!gridWidth.isFinite || gridWidth <= 0) return 1;
  if (gridWidth >= 960) return 5;
  if (gridWidth >= 760) return 4;
  if (gridWidth >= 480) return 3;
  if (gridWidth >= 320) return 2;
  return 1;
}

double komiPeerCardWidth(double gridWidth, {double spacing = kKomiPeerCardGap}) {
  final columns = komiPeerGridColumns(gridWidth);
  final width = (gridWidth - spacing * (columns - 1)) / columns;
  if (!width.isFinite || width <= 0) return 160;
  return width;
}

/// Face d'une carte de poste : visuel vert, nom, pastille, identifiant, menu.
class KomiPeerCardFace extends StatelessWidget {
  final Widget icon;
  final String name;
  final String idText;
  final bool online;
  final String onlineTooltip;
  final Widget trailing;
  final String? note;

  const KomiPeerCardFace({
    super.key,
    required this.icon,
    required this.name,
    required this.idText,
    required this.online,
    required this.onlineTooltip,
    required this.trailing,
    this.note,
  });

  @override
  Widget build(BuildContext context) {
    final palette = KomiPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.panel,
        borderRadius: BorderRadius.circular(kKomiPeerCardRadius),
        border: Border.all(color: palette.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kKomiPeerCardRadius - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                key: const Key('komi-peer-card-art'),
                color: palette.device,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      const SizedBox(height: 5),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          name,
                          key: const Key('komi-peer-card-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.deviceText,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (note != null && note!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(
                            note!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.deviceText.withOpacity(0.7),
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              height: kKomiPeerCardFootHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Tooltip(
                      message: onlineTooltip,
                      waitDuration: const Duration(seconds: 1),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: online
                              ? const Color(0xFF4FBB85)
                              : const Color(0xFF888D96),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        idText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: palette.text,
                        ),
                      ),
                    ),
                    trailing,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class KomiPeerCardDots extends StatelessWidget {
  const KomiPeerCardDots({super.key});

  @override
  Widget build(BuildContext context) {
    final muted = KomiPalette.of(context).muted;
    return Semantics(
      button: true,
      label: '•••',
      child: SizedBox(
        width: 28,
        height: 28,
        child: Center(
          child: Text(
            '•••',
            style: TextStyle(
              color: muted,
              fontSize: 13,
              letterSpacing: 1,
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}
