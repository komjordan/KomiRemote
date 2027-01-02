import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/common/komi_mobile_theme.dart';
import 'package:flutter_hbb/common/komi_shared_style.dart';
import 'package:flutter_hbb/desktop/komi_about_logic.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_hbb/desktop/widgets/komi_left_panel_logic.dart';
import 'package:flutter_hbb/desktop/widgets/komi_version_badge.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:settings_ui/settings_ui.dart';

/// Nom de marque « Komi Remote », avec Remote en vert d'accent du thème.
class KomiBrandTitle extends StatelessWidget {
  final double fontSize;
  final bool showBadge;

  const KomiBrandTitle({
    super.key,
    this.fontSize = 18,
    this.showBadge = false,
  });

  @override
  Widget build(BuildContext context) {
    final palette = KomiAboutPalette.of(Theme.of(context).brightness);
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      color: palette.text,
      height: 1.15,
    );
    final name = Text.rich(
      TextSpan(
        style: style,
        children: [
          const TextSpan(text: kKomiAboutProductNameLead),
          const TextSpan(text: ' '),
          TextSpan(
            text: kKomiAboutProductNameAccent,
            style: style.copyWith(
              color: palette.accent,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
    );
    if (!showBadge) return name;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          name,
          const SizedBox(width: 8),
          const KomiVersionBadge(),
        ],
      ),
    );
  }
}

/// Logo curseur. Le PNG est la source. Si le décodeur le refuse, le SVG
/// montre le même carré vert, le curseur blanc et la barre grise.
Widget komiMobileBrandLogo({
  required double size,
  Key? key,
  FilterQuality filterQuality = FilterQuality.low,
}) {
  return Image.asset(
    'assets/icon.png',
    key: key,
    width: size,
    height: size,
    filterQuality: filterQuality,
    errorBuilder: (context, error, stackTrace) => SvgPicture.asset(
      'assets/icon.svg',
      width: size,
      height: size,
    ),
  );
}

/// Bandeau compact : logo, dégradé de l'accueil et nom.
class KomiMobileLogoHeader extends StatelessWidget {
  const KomiMobileLogoHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = KomiAboutPalette.of(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kKomiMobileRadius),
        child: KomiLogoZoneBackdrop(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                komiMobileBrandLogo(
                  size: 48,
                  filterQuality: FilterQuality.medium,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const KomiBrandTitle(fontSize: 22),
                      const SizedBox(height: 2),
                      Text(
                        kKomiAboutTagline,
                        style: TextStyle(color: palette.muted, fontSize: 13),
                      ),
                    ],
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

/// Carte de paramètres. Même fond, bordure et rayon que le bureau.
class KomiMobileSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;

  const KomiMobileSurfaceCard({
    super.key,
    required this.child,
    this.margin = EdgeInsets.zero,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      margin: margin,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: komiSettingsCardFill(brightness),
        borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
        border: Border.all(color: komiSettingsCardBorder(brightness)),
      ),
      child: child,
    );
  }
}

SettingsThemeData komiMobileSettingsThemeData(Brightness brightness) {
  final palette = KomiAboutPalette.of(brightness);
  final canvas = brightness == Brightness.dark
      ? const Color(0xFF16181C)
      : const Color(0xFFF6F7F9);
  return SettingsThemeData(
    settingsListBackground: canvas,
    settingsSectionBackground: komiSettingsCardFill(brightness),
    titleTextColor: palette.accent,
    settingsTileTextColor: palette.text,
    tileDescriptionTextColor: palette.muted,
    leadingIconsColor: komiToolRestColor(brightness),
    trailingTextColor: palette.muted,
    dividerColor: komiSettingsCardBorder(brightness),
    tileHighlightColor: palette.badgeBackground,
    inactiveTitleColor: palette.muted.withOpacity(0.7),
    inactiveSubtitleColor: palette.muted.withOpacity(0.55),
  );
}

/// Liste de paramètres en cartes, pour Android et iOS.
///
/// Les tuiles restent celles de settings_ui. Le rendu et la plateforme
/// Material sont forcés : sur iOS, [Switch.adaptive] deviendrait sinon un
/// [CupertinoSwitch], qui ignore [SwitchTheme].
class KomiMobileSettingsList extends StatelessWidget {
  final List<AbstractSettingsSection> sections;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  const KomiMobileSettingsList({
    super.key,
    required this.sections,
    this.shrinkWrap = false,
    this.physics,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = KomiAboutPalette.of(brightness);
    final canvas = brightness == Brightness.dark
        ? const Color(0xFF16181C)
        : const Color(0xFFF6F7F9);
    return Theme(
      data: Theme.of(context).copyWith(platform: TargetPlatform.android),
      child: ColoredBox(
        key: const Key('komi-mobile-settings'),
        color: canvas,
        child: SettingsTheme(
          themeData: komiMobileSettingsThemeData(brightness),
          platform: DevicePlatform.android,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 810),
              child: ListView(
                shrinkWrap: shrinkWrap,
                physics: physics,
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                children: [
                  for (final section in sections)
                    _wrapSection(section, palette, brightness),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wrapSection(AbstractSettingsSection section,
      KomiAboutPalette palette, Brightness brightness) {
    if (section is CustomSettingsSection) {
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: section.child,
      );
    }
    if (section is! SettingsSection || section.tiles.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (section.title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
              child: DefaultTextStyle(
                style: TextStyle(
                  color: palette.accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
                child: section.title!,
              ),
            ),
          Container(
            key: const Key('komi-mobile-settings-card'),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: komiSettingsCardFill(brightness),
              borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
              border: Border.all(color: komiSettingsCardBorder(brightness)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < section.tiles.length; i++) ...[
                  section.tiles[i],
                  if (i != section.tiles.length - 1)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: komiSettingsCardBorder(brightness),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ligne de menu. La valeur courante couvre toute la largeur en vert.
PopupMenuItem<T> komiMobilePopupItem<T>({
  required T value,
  required Widget Function(Color? foreground) builder,
  bool selected = false,
  bool enabled = true,
}) {
  if (!selected) {
    return PopupMenuItem<T>(
      value: value,
      enabled: enabled,
      child: builder(null),
    );
  }
  return PopupMenuItem<T>(
    value: value,
    enabled: enabled,
    padding: EdgeInsets.zero,
    child: KomiMenuLine(
      selected: true,
      builder: (context, foreground) => builder(foreground),
    ),
  );
}
