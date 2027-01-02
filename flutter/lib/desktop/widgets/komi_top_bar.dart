import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_hbb/desktop/komi_update_logic.dart';
import 'package:flutter_hbb/desktop/widgets/komi_version_badge.dart';

/// Hauteur de la barre du haut sur la maquette C-final (42 px).
const double kKomiTitleBarHeight = 42;

/// Clés d'onglets, identiques à [kTabLabelHomePage] et [kTabLabelSettingPage].
const String kKomiHomeTabKey = 'Home';
const String kKomiSettingsTabKey = 'Settings';

/// Libellé du badge : « Version 2.0 » pour la version produit 2.0.0.
String komiTopBarVersionText([String version = kKomiCurrentVersion]) =>
    'Version ${komiProductVersionLabel(version)}';

/// Même libellé dans le pied de page, précédé du nom, sans badge.
String komiFooterVersionText([String version = kKomiCurrentVersion]) =>
    '$kKomiDisplayName ${komiTopBarVersionText(version)}';

String komiMenuTooltip(String languageCode) {
  final code = languageCode.toLowerCase();
  if (code == 'fr' || code.startsWith('fr_') || code.startsWith('fr-')) {
    return 'Menu';
  }
  return 'Menu';
}

class KomiMainMenuAction {
  static const settings = 'settings';
  static const customName = 'custom-name';
  static const relay = 'relay';
  static const about = 'about';

  final String id;
  final String label;
  final IconData icon;

  const KomiMainMenuAction(this.id, this.label, this.icon);
}

List<KomiMainMenuAction> komiMainMenuActions({
  required bool settingsEnabled,
  required bool safetyEnabled,
  required bool networkEnabled,
  required bool aboutEnabled,
  required String settingsLabel,
  required String customNameLabel,
  required String relayLabel,
  required String aboutLabel,
}) {
  return [
    if (settingsEnabled)
      KomiMainMenuAction(
          KomiMainMenuAction.settings, settingsLabel, Icons.settings_outlined),
    if (safetyEnabled)
      KomiMainMenuAction(KomiMainMenuAction.customName, customNameLabel,
          Icons.badge_outlined),
    if (networkEnabled)
      KomiMainMenuAction(
          KomiMainMenuAction.relay, relayLabel, Icons.dns_outlined),
    if (aboutEnabled)
      KomiMainMenuAction(
          KomiMainMenuAction.about, aboutLabel, Icons.info_outline),
  ];
}

class KomiMainTabSpec {
  final String key;
  final String label;
  final IconData icon;
  final bool outlinedWhenIdle;

  const KomiMainTabSpec({
    required this.key,
    required this.label,
    required this.icon,
    this.outlinedWhenIdle = false,
  });
}

IconData komiMainTabIcon(String key, {IconData? fallback}) {
  if (key == kKomiHomeTabKey) return Icons.home_outlined;
  if (key == kKomiSettingsTabKey) return Icons.settings_outlined;
  return fallback ?? Icons.tab_outlined;
}

bool komiMainTabOutlinedWhenIdle(String key) => key == kKomiSettingsTabKey;

/// Barre du haut : logo, onglets à gauche, version et menu avant les boutons.
class KomiTopBar extends StatelessWidget {
  final Color panel;
  final Color background;
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Widget? logo;
  final bool reserveTrafficLights;
  final List<KomiMainTabSpec> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelectTab;
  final List<KomiMainMenuAction> menuActions;
  final ValueChanged<String>? onMenuAction;
  final Widget windowButtons;
  final GestureDragStartCallback? onDragStart;
  final GestureDragEndCallback? onDragEnd;
  final VoidCallback? onDragCancel;
  final VoidCallback? onBarTap;

  const KomiTopBar({
    super.key,
    required this.panel,
    required this.background,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelectTab,
    required this.menuActions,
    required this.windowButtons,
    this.logo,
    this.reserveTrafficLights = false,
    this.onMenuAction,
    this.onDragStart,
    this.onDragEnd,
    this.onDragCancel,
    this.onBarTap,
  });

  Widget _dragArea(Widget child) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onPanStart: onDragStart,
      onPanEnd: onDragEnd,
      onPanCancel: onDragCancel,
      onTap: onBarTap,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final language = Localizations.localeOf(context).languageCode;
    return Container(
      height: kKomiTitleBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: panel,
        border: Border(bottom: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          if (reserveTrafficLights) const SizedBox(width: 78),
          if (logo != null) ...[
            _dragArea(logo!),
            const SizedBox(width: 12),
          ],
          for (var i = 0; i < tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _KomiMainTab(
              spec: tabs[i],
              selected: i == selectedIndex,
              text: text,
              muted: muted,
              accent: accent,
              accentSoft: accentSoft,
              background: background,
              border: border,
              onTap: () => onSelectTab(i),
            ),
          ],
          Expanded(child: _dragArea(const SizedBox.expand())),
          const KomiVersionBadge(
            key: Key('komi-top-version'),
            version: kKomiCurrentVersion,
          ),
          const SizedBox(width: 10),
          Theme(
            data: komiMenuInkTheme(Theme.of(context)),
            child: PopupMenuButton<String>(
              key: const Key('komi-main-menu'),
              tooltip: komiMenuTooltip(language),
              padding: EdgeInsets.zero,
              color: panel,
              onSelected: onMenuAction,
              itemBuilder: (context) => [
                for (final action in menuActions)
                  PopupMenuItem<String>(
                    value: action.id,
                    padding: EdgeInsets.zero,
                    child: KomiMenuLine(
                      builder: (context, foreground) {
                        final Color ink = foreground ?? text;
                        return Row(
                          children: [
                            KomiToolIcon(
                              icon: action.icon,
                              size: 18,
                              color: ink,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                action.label,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: ink, fontSize: 13),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
              child: const KomiHoverTone(
                child: SizedBox(
                  width: 28,
                  height: 28,
                  child: KomiToolIcon(icon: Icons.menu, size: 18),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          windowButtons,
        ],
      ),
    );
  }
}

class _KomiMainTab extends StatelessWidget {
  final KomiMainTabSpec spec;
  final bool selected;
  final Color text;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color background;
  final Color border;
  final VoidCallback onTap;

  const _KomiMainTab({
    required this.spec,
    required this.selected,
    required this.text,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.background,
    required this.border,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color foreground;
    final Color fill;
    Border? side;
    if (selected) {
      foreground = accent;
      fill = accentSoft;
    } else if (spec.outlinedWhenIdle) {
      foreground = text;
      fill = background;
      side = Border.all(color: border);
    } else {
      foreground = muted;
      fill = const Color(0x00000000);
    }
    return KomiHoverTone(
      active: selected,
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          borderRadius: BorderRadius.circular(7),
          onTap: onTap,
          child: Container(
            height: 31,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: side,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                KomiToolIcon(
                  icon: spec.icon,
                  size: 16,
                  active: selected,
                  strong: !selected && spec.outlinedWhenIdle,
                ),
                const SizedBox(width: 8),
                Text(
                  spec.label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
