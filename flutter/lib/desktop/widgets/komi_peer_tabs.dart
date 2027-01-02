import 'package:flutter/material.dart';

/// Large fenêtre : libellés visibles. 900 px les masque, 1400 px les montre.
const double kKomiPeerTabsWideWindow = 1100;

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
class KomiPeerTab extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final color = selected ? accent : muted;
    final tab = InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 42,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: showLabel ? 12 : 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: color),
                    if (showLabel) ...[
                      const SizedBox(width: 7),
                      Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              height: 2,
              color: selected ? const Color(0xFF4FBB85) : const Color(0x00000000),
            ),
          ],
        ),
      ),
    );
    if (showLabel) return tab;
    return Tooltip(message: label, child: tab);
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
