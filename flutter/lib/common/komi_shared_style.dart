/// Style partagé entre le bureau et le mobile.
///
/// Ce fichier ne dépend pas du code du bureau. Le bureau et le mobile
/// l'importent pour obtenir le même rendu.
///
/// Il contient :
/// - les cartes de paramètres : [kKomiSettingsCardRadius] (14, comme À propos),
///   [kKomiSettingsCardDark] (#25282E), [kKomiSettingsCardLight] (blanc, même
///   valeur que la carte À propos), [kKomiSettingsCardBorderDark] (#2E3238),
///   [kKomiSettingsCardBorderLight] (#D9DDE2), [komiSettingsCardFill],
///   [komiSettingsCardBorder] et [KomiSettingsSurface] ;
/// - le fond des menus déroulants ouverts : [komiDropdownMenuColor]
///   (sombre #25282E, clair blanc) ;
/// - la surbrillance des menus, réexportée depuis `komi_menu_highlight.dart` :
///   [KomiMenuHighlight], [KomiDropdownOption] et [kKomiDropdownMenuRadius].
library;

import 'package:flutter/material.dart';

export 'komi_menu_highlight.dart'
    show KomiDropdownOption, KomiMenuHighlight, kKomiDropdownMenuRadius;

/// Même rayon que la carte À propos.
const double kKomiSettingsCardRadius = 14;

/// Fond sombre des cartes de paramètres, #25282E.
const Color kKomiSettingsCardDark = Color(0xFF25282E);

/// Fond clair des cartes de paramètres. Même blanc que la carte À propos,
/// défini ici pour rester utilisable sans le code du bureau.
const Color kKomiSettingsCardLight = Color(0xFFFFFFFF);

/// Bordure sombre. Même valeur que la bordure de la carte À propos.
const Color kKomiSettingsCardBorderDark = Color(0xFF2E3238);

/// Bordure claire. Même valeur que la bordure de la carte À propos.
const Color kKomiSettingsCardBorderLight = Color(0xFFD9DDE2);

/// Fond de carte. Sombre : #25282E. Clair : blanc.
Color komiSettingsCardFill(Brightness brightness) =>
    brightness == Brightness.dark
        ? kKomiSettingsCardDark
        : kKomiSettingsCardLight;

/// Bordure de carte. Sombre : #2E3238. Clair : #D9DDE2.
Color komiSettingsCardBorder(Brightness brightness) =>
    brightness == Brightness.dark
        ? kKomiSettingsCardBorderDark
        : kKomiSettingsCardBorderLight;

/// Panneau arrondi des paramètres. Remplace la carte Material (rayon 4,
/// sans bordure).
class KomiSettingsSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;

  const KomiSettingsSurface({
    Key? key,
    required this.child,
    this.margin = const EdgeInsets.only(top: 12),
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      key: const Key('komi-settings-surface'),
      margin: margin,
      decoration: BoxDecoration(
        color: komiSettingsCardFill(brightness),
        borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
        border: Border.all(color: komiSettingsCardBorder(brightness)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// Fond d'un menu déroulant ouvert. Sombre : la carte #25282E. Clair : le
/// panneau blanc, le même que la carte À propos. [DropdownButton] peindrait
/// sinon [ThemeData.canvasColor] (#303030 quand Material 3 est désactivé).
Color komiDropdownMenuColor(Brightness brightness) =>
    brightness == Brightness.dark
        ? kKomiSettingsCardDark
        : kKomiSettingsCardLight;
