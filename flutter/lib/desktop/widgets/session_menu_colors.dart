import 'package:flutter/material.dart';

import '../../common/komi_menu_highlight.dart';

/// Couleurs des menus de la barre de session.
///
/// [MenuItemButton] transmet son style à un [TextButton]. Un premier plan nul
/// au repos n'est pas repris par le thème du menu : le bouton retombe sur
/// `colorScheme.primary` (#4FBB85) en clair, ou sur le gris du thème de
/// [TextButton] en sombre. Le texte non sélectionné doit donc être la couleur
/// de texte du thème, et tout élément posé sur le vert #4FBB85 doit être
/// #10261B.
class SessionMenuColors {
  /// Encre secondaire du thème clair, [KomiPalette.light.muted].
  static const Color lightMuted = Color(0xFF5F6671);

  /// Encre secondaire du thème sombre, [KomiPalette.dark.muted].
  static const Color darkMuted = Color(0xFFA7ADB7);

  static const Color menuSurfaceDark = Color(0xFF1E2126);

  /// Texte courant du thème. [ColorScheme.onSurface] vaut la couleur de texte.
  static Color rest(BuildContext context) =>
      Theme.of(context).colorScheme.onSurface;

  /// Libellé désactivé. Reprend l'encre déjà utilisée par les boutons texte
  /// de l'application, plus pâle que [rest] mais encore lisible.
  static Color disabledText(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) return Colors.white70;
    return theme.colorScheme.onSurface.withOpacity(0.38);
  }

  /// Case ou radio sélectionné mais désactivé. #10261B disparaît sur le fond
  /// anthracite. Cette encre reste visible et plus discrète qu'une sélection.
  static Color disabledControl(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? darkMuted : lightMuted;

  /// Coche d'une case désactivée, contrastée avec [disabledControl].
  static Color disabledCheck(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? menuSurfaceDark
          : const Color(0xFFFFFFFF);
}

/// Style des entrées de menu de session.
ButtonStyle sessionMenuItemStyle(
  BuildContext context, {
  bool selected = false,
}) {
  final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
  final ButtonStyle base = colors.menuItemStyle(selected: selected);
  final Color rest = SessionMenuColors.rest(context);
  final Color disabled = SessionMenuColors.disabledText(context);

  Color paint(Set<MaterialState> states, Color? fromBase) {
    if (fromBase != null) return fromBase;
    if (states.contains(MaterialState.disabled)) return disabled;
    return rest;
  }

  return base.copyWith(
    foregroundColor: MaterialStateProperty.resolveWith(
      (states) => paint(states, base.foregroundColor?.resolve(states)),
    ),
    iconColor: MaterialStateProperty.resolveWith(
      (states) => paint(states, base.iconColor?.resolve(states)),
    ),
  );
}

/// Remplissage des cases et radios sélectionnés.
///
/// Activé, le contrôle est #10261B sur le fond #4FBB85. Désactivé, il prend
/// [SessionMenuColors.disabledControl] pour rester lisible sans perdre
/// l'indication de désactivation.
MaterialStateProperty<Color?> sessionMenuSelectedControlFill(
  BuildContext context,
) {
  final Color disabled = SessionMenuColors.disabledControl(context);
  return MaterialStateProperty.resolveWith((Set<MaterialState> states) {
    if (states.contains(MaterialState.disabled)) return disabled;
    return KomiMenuHighlight.onGreen;
  });
}

MaterialStateProperty<Color?> sessionMenuCheckColor(BuildContext context) {
  final Color disabled = SessionMenuColors.disabledCheck(context);
  return MaterialStateProperty.resolveWith((Set<MaterialState> states) {
    if (states.contains(MaterialState.disabled)) return disabled;
    return KomiMenuHighlight.green;
  });
}

/// Thème local des cases et radios déjà sélectionnés.
Widget sessionMenuCheckedTheme({
  required BuildContext context,
  required bool checkbox,
  required Widget child,
}) {
  final ThemeData theme = Theme.of(context);
  final MaterialStateProperty<Color?> fill =
      sessionMenuSelectedControlFill(context);
  if (checkbox) {
    return Theme(
      data: theme.copyWith(
        checkboxTheme: theme.checkboxTheme.copyWith(
          fillColor: fill,
          checkColor: sessionMenuCheckColor(context),
        ),
      ),
      child: child,
    );
  }
  return Theme(
    data: theme.copyWith(
      radioTheme: theme.radioTheme.copyWith(fillColor: fill),
    ),
    child: child,
  );
}
