import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/komi_menu_highlight.dart';

/// Large fenêtre : libellés visibles. 900 px les masque, 1400 px les montre.
const double kKomiPeerTabsWideWindow = 1100;

/// Même retrait horizontal que la carte de connexion.
const double kKomiPaneInset = 12;

/// Bandeau sous les onglets, comme `.hint` de la maquette C-final.
const double kKomiPeerHintHeight = 30;
const double kKomiPeerHintGap = 6;
const double kKomiPeerHintIcon = 14;

bool komiPeerTabsShowLabels(double windowWidth) =>
    windowWidth >= kKomiPeerTabsWideWindow;

/// 0 sessions récentes, 1 favoris, 2 réseau. Les autres onglets gardent
/// [fallback].
IconData komiPeerTabIcon(int index, {IconData? fallback}) {
  switch (index) {
    case 0:
      return Icons.schedule;
    case 1:
      return Icons.star_border;
    case 2:
      return Icons.explore_outlined;
    default:
      return fallback ?? Icons.circle_outlined;
  }
}

class KomiPeerTabSpec {
  final IconData icon;
  final String label;

  const KomiPeerTabSpec(this.icon, this.label);
}

/// Un onglet de postes. Sur fenêtre étroite, l'icône seule porte le tooltip.
class KomiPeerTab extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool showLabel;
  final Color accent;
  final Color muted;
  final VoidCallback? onTap;

  const KomiPeerTab({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.showLabel,
    required this.accent,
    required this.muted,
    this.onTap,
  });

  @override
  State<KomiPeerTab> createState() => _KomiPeerTabState();
}

class _KomiPeerTabState extends State<KomiPeerTab> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
    final Color background;
    final Color foreground;
    if (widget.selected) {
      background = _hover ? colors.selectedHover : colors.selected;
      foreground = colors.onSelected;
    } else if (_hover) {
      background = colors.hover;
      foreground = colors.onHover;
    } else {
      background = const Color(0x00000000);
      foreground = widget.muted;
    }
    // L'accent historique disparaît sur le vert plein. On le garde seulement
    // s'il contraste encore avec le fond.
    final Color line = widget.selected &&
            KomiMenuHighlight.contrastRatio(widget.accent, background) >= 3
        ? widget.accent
        : widget.selected
            ? colors.onSelected
            : const Color(0x00000000);
    final tab = MouseRegion(
      onEnter: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: InkWell(
        onTap: widget.onTap,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: ColoredBox(
            color: background,
            child: SizedBox(
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: widget.showLabel ? 12 : 13),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(widget.icon, size: 18, color: foreground),
                      if (widget.showLabel) ...[
                        const SizedBox(width: 7),
                        Text(
                          widget.label,
                          style: TextStyle(
                            color: foreground,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: SizedBox(
                    key: widget.selected
                        ? const Key('komi-peer-tab-underline')
                        : null,
                    height: 2,
                    child: ColoredBox(color: line),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
    if (widget.showLabel) return tab;
    return Tooltip(message: widget.label, child: tab);
  }
}

/// Curseur de la maquette : `m5 3 14 8-6 2-3 6Z`, trait, sans remplissage.
class KomiHintCursorPainter extends CustomPainter {
  final Color color;

  const KomiHintCursorPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24;
    final sy = size.height / 24;
    final path = Path()
      ..moveTo(5 * sx, 3 * sy)
      ..lineTo(19 * sx, 11 * sy)
      ..lineTo(13 * sx, 13 * sy)
      ..lineTo(10 * sx, 19 * sy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * sx
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(KomiHintCursorPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Indication « Double-cliquez… » avec le curseur, haute de 30 px.
class KomiPeerHint extends StatelessWidget {
  final String text;
  final Color color;

  const KomiPeerHint({super.key, required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const Key('komi-peer-hint'),
      height: kKomiPeerHintHeight,
      child: Row(
        children: [
          CustomPaint(
            key: const Key('komi-peer-hint-cursor'),
            size: const Size(kKomiPeerHintIcon, kKomiPeerHintIcon),
            painter: KomiHintCursorPainter(color),
          ),
          const SizedBox(width: kKomiPeerHintGap),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 12, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau autonome, utilisé par les tests et les aperçus.
class KomiPeerTabStrip extends StatelessWidget {
  final List<KomiPeerTabSpec> tabs;
  final int selectedIndex;
  final ValueChanged<int>? onSelect;
  final bool? showLabels;
  final Color accent;
  final Color muted;
  final Color line;

  const KomiPeerTabStrip({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    this.onSelect,
    this.showLabels,
    this.accent = const Color(0xFF4FBB85),
    this.muted = const Color(0xFFA7ADB7),
    this.line = const Color(0xFF353941),
  });

  @override
  Widget build(BuildContext context) {
    final labels = showLabels ??
        komiPeerTabsShowLabels(MediaQuery.sizeOf(context).width);
    return Container(
      height: 42,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: line)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            KomiPeerTab(
              icon: tabs[i].icon,
              label: tabs[i].label,
              selected: i == selectedIndex,
              showLabel: labels,
              accent: accent,
              muted: muted,
              onTap: onSelect == null ? null : () => onSelect!(i),
            ),
        ],
      ),
    );
  }
}
