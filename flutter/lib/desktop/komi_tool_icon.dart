import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Encre secondaire du thème, lisible en clair et en sombre.
/// Même valeur que [KomiPalette.muted].
Color komiToolRestColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFFA7ADB7)
    : const Color(0xFF5F6671);

/// Encre principale, pour une icône qui doit rester bien contrastée au repos.
/// Même valeur que [KomiPalette.text].
Color komiToolInkColor(Brightness brightness) => brightness == Brightness.dark
    ? const Color(0xFFECEEF1)
    : const Color(0xFF202329);

/// Vert d'accent. Même valeur que [KomiPalette.accent].
Color komiToolAccentColor(Brightness brightness) =>
    brightness == Brightness.dark
        ? const Color(0xFF4FBB85)
        : const Color(0xFF238454);

/// Fond de carte, pour un chiffre découpé dans une icône d'écran.
/// Même valeur que [KomiPalette.card].
Color komiToolCutoutColor(Brightness brightness) =>
    brightness == Brightness.dark
        ? const Color(0xFF25282E)
        : const Color(0xFFECEEF2);

/// Au repos : encre du thème. Survol ou état actif : vert d'accent.
Color komiToolIconColor(
  Brightness brightness, {
  required bool hovered,
  required bool active,
  bool enabled = true,
  bool strong = false,
  Color? disabled,
}) {
  if (!enabled) {
    return disabled ?? komiToolRestColor(brightness).withOpacity(0.38);
  }
  if (hovered || active) return komiToolAccentColor(brightness);
  return strong ? komiToolInkColor(brightness) : komiToolRestColor(brightness);
}

/// Recolore tout le dessin, y compris un SVG dont le fichier a une couleur fixe.
ColorFilter komiSvgTint(Color color) =>
    ColorFilter.mode(color, BlendMode.srcIn);

/// Survol transmis aux [KomiToolIcon] enfants, sans changer leur action.
class KomiIconTone extends InheritedWidget {
  final bool hovered;
  final bool active;

  const KomiIconTone({
    super.key,
    required this.hovered,
    this.active = false,
    required super.child,
  });

  static KomiIconTone? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<KomiIconTone>();
  }

  @override
  bool updateShouldNotify(KomiIconTone oldWidget) =>
      hovered != oldWidget.hovered || active != oldWidget.active;
}

/// Suit le pointeur et publie un [KomiIconTone] pour les icônes enfants.
class KomiHoverTone extends StatefulWidget {
  final Widget child;
  final bool active;

  const KomiHoverTone({super.key, required this.child, this.active = false});

  @override
  State<KomiHoverTone> createState() => _KomiHoverToneState();
}

class _KomiHoverToneState extends State<KomiHoverTone> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: KomiIconTone(
        hovered: _hovered,
        active: widget.active,
        child: widget.child,
      ),
    );
  }
}

/// Petite icône d'action, Material ou SVG.
///
/// [color] force une teinte (danger, glyphe sur bouton coloré) et n'est pas
/// remplacée au survol. Sans [applyTheme], [fallback] ou le thème d'icônes
/// est conservé, pour ne pas changer le mobile.
class KomiToolIcon extends StatelessWidget {
  final IconData? icon;
  final String? svgAsset;
  final double? size;
  final bool active;
  final bool enabled;
  final bool strong;
  final bool applyTheme;
  final bool hoverable;
  final Color? color;
  final Color? fallback;

  const KomiToolIcon({
    super.key,
    this.icon,
    this.svgAsset,
    this.size,
    this.active = false,
    this.enabled = true,
    this.strong = false,
    this.applyTheme = true,
    this.hoverable = false,
    this.color,
    this.fallback,
  }) : assert(icon != null || svgAsset != null);

  @override
  Widget build(BuildContext context) {
    if (hoverable && applyTheme && color == null) {
      return _KomiSelfHover(
        builder: (context, selfHover) => _glyph(context, selfHover),
      );
    }
    return _glyph(context, false);
  }

  Widget _glyph(BuildContext context, bool selfHover) {
    final brightness = Theme.of(context).brightness;
    final tone = KomiIconTone.maybeOf(context);
    final Color tint;
    if (color != null) {
      tint = color!;
    } else if (applyTheme) {
      tint = komiToolIconColor(
        brightness,
        hovered: selfHover || (tone?.hovered ?? false),
        active: active || (tone?.active ?? false),
        enabled: enabled,
        strong: strong,
        disabled: Theme.of(context).disabledColor,
      );
    } else {
      tint = fallback ??
          IconTheme.of(context).color ??
          komiToolRestColor(brightness);
    }
    if (svgAsset != null) {
      return SvgPicture.asset(
        svgAsset!,
        width: size,
        height: size,
        colorFilter: komiSvgTint(tint),
      );
    }
    return Icon(icon, size: size, color: tint);
  }
}

class _KomiSelfHover extends StatefulWidget {
  final Widget Function(BuildContext context, bool hovered) builder;

  const _KomiSelfHover({required this.builder});

  @override
  State<_KomiSelfHover> createState() => _KomiSelfHoverState();
}

class _KomiSelfHoverState extends State<_KomiSelfHover> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: widget.builder(context, _hovered),
    );
  }
}

/// Icône d'écran héritée, dont le SVG est noir fixe.
/// Le moniteur suit le thème, le chiffre reste découpé dedans.
class KomiMonitorGlyph extends StatelessWidget {
  final String label;
  final double size;
  final Color? cutout;

  const KomiMonitorGlyph({
    super.key,
    required this.label,
    this.size = 32,
    this.cutout,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tone = KomiIconTone.maybeOf(context);
    final iconColor = komiToolIconColor(
      brightness,
      hovered: tone?.hovered ?? false,
      active: tone?.active ?? false,
      strong: true,
    );
    final hole = cutout ?? komiToolCutoutColor(brightness);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: const Alignment(0, -0.125),
        children: [
          SvgPicture.asset(
            'assets/display_switcher.svg',
            width: size,
            height: size,
            colorFilter: komiSvgTint(iconColor),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: hole,
              fontSize: size >= 32 ? 11 : 9,
              height: 1,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
