import 'package:flutter/material.dart';

/// Dark hero from the validated About mockup: linear-gradient(180deg, #25302a, #23262b).
const Color kKomiAboutGradientTopDark = Color(0xFF25302A);
const Color kKomiAboutGradientBottomDark = Color(0xFF23262B);

/// Light hero keeps the same top-to-bottom fade, into the light card.
const Color kKomiAboutGradientTopLight = Color(0xFFE4F5EC);
const Color kKomiAboutGradientBottomLight = Color(0xFFFFFFFF);

/// Colors for the About card and the settings navigation, dark and light.
class KomiAboutPalette {
  final Color card;
  final Color cardBorder;
  final Color heroTop;
  final Color heroBottom;
  final Color text;
  final Color muted;
  final Color accent;
  final Color badgeBackground;
  final Color badgeForeground;
  final Color buttonBackground;
  final Color buttonForeground;
  final Color monoBackground;
  final Color monoBorder;
  final Color linkBorder;
  final Color linkForeground;
  final Color footerMuted;
  final Color navSelectedBackground;
  final Color navSelectedForeground;

  const KomiAboutPalette({
    required this.card,
    required this.cardBorder,
    required this.heroTop,
    required this.heroBottom,
    required this.text,
    required this.muted,
    required this.accent,
    required this.badgeBackground,
    required this.badgeForeground,
    required this.buttonBackground,
    required this.buttonForeground,
    required this.monoBackground,
    required this.monoBorder,
    required this.linkBorder,
    required this.linkForeground,
    required this.footerMuted,
    required this.navSelectedBackground,
    required this.navSelectedForeground,
  });

  static const dark = KomiAboutPalette(
    card: Color(0xFF23262B),
    cardBorder: Color(0xFF2E3238),
    heroTop: kKomiAboutGradientTopDark,
    heroBottom: kKomiAboutGradientBottomDark,
    text: Color(0xFFE6E7E9),
    muted: Color(0xFF9AA0A6),
    accent: Color(0xFF4FBB85),
    badgeBackground: Color(0xFF1F3A2C),
    badgeForeground: Color(0xFF4FBB85),
    buttonBackground: Color(0xFF4FBB85),
    buttonForeground: Color(0xFF0F1A14),
    monoBackground: Color(0xFF1B1D21),
    monoBorder: Color(0xFF2E3238),
    linkBorder: Color(0xFF3A3F46),
    linkForeground: Color(0xFFC9CBD1),
    footerMuted: Color(0xFF8B9097),
    navSelectedBackground: Color(0xFF1F3A2C),
    navSelectedForeground: Color(0xFF4FBB85),
  );

  /// Same structure as [dark]. Text greens are darker so they stay readable
  /// on a white card. The update button keeps the mockup green.
  static const light = KomiAboutPalette(
    card: Color(0xFFFFFFFF),
    cardBorder: Color(0xFFD9DDE2),
    heroTop: kKomiAboutGradientTopLight,
    heroBottom: kKomiAboutGradientBottomLight,
    text: Color(0xFF202329),
    muted: Color(0xFF5F6671),
    accent: Color(0xFF238454),
    badgeBackground: Color(0xFFE7F4ED),
    badgeForeground: Color(0xFF238454),
    buttonBackground: Color(0xFF4FBB85),
    buttonForeground: Color(0xFF0F1A14),
    monoBackground: Color(0xFFF6F7F9),
    monoBorder: Color(0xFFD9DDE2),
    linkBorder: Color(0xFFC5CAD1),
    linkForeground: Color(0xFF3C424A),
    footerMuted: Color(0xFF5F6671),
    navSelectedBackground: Color(0xFFE7F4ED),
    navSelectedForeground: Color(0xFF238454),
  );

  static KomiAboutPalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  LinearGradient get heroGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [heroTop, heroBottom],
      );
}
