import 'package:flutter/material.dart';
import 'package:flutter_hbb/common/komi_shared_style.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';

/// Vert d'accent des contrôles mobiles, et encre posée dessus.
const Color kKomiControlGreen = Color(0xFF4FBB85);
const Color kKomiControlOnGreen = Color(0xFF10261B);

const double kKomiMobileRadius = 14;

SwitchThemeData komiSwitchTheme({required bool mobile}) {
  if (!mobile) {
    return const SwitchThemeData(splashRadius: 0);
  }
  return SwitchThemeData(
    splashRadius: kRadialReactionRadius,
    thumbColor: MaterialStateProperty.resolveWith((states) {
      if (states.contains(MaterialState.disabled)) {
        if (states.contains(MaterialState.selected)) {
          return kKomiControlGreen.withOpacity(0.38);
        }
        return null;
      }
      if (states.contains(MaterialState.selected)) return kKomiControlGreen;
      return null;
    }),
    trackColor: MaterialStateProperty.resolveWith((states) {
      if (states.contains(MaterialState.selected)) {
        final base = states.contains(MaterialState.disabled)
            ? kKomiControlGreen.withOpacity(0.2)
            : kKomiControlGreen.withOpacity(0.45);
        return base;
      }
      return null;
    }),
  );
}

CheckboxThemeData komiCheckboxTheme({required bool mobile}) {
  const shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(5)),
  );
  if (!mobile) {
    return const CheckboxThemeData(splashRadius: 0, shape: shape);
  }
  return CheckboxThemeData(
    splashRadius: 0,
    shape: shape,
    fillColor: MaterialStateProperty.resolveWith((states) {
      if (!states.contains(MaterialState.selected)) return null;
      if (states.contains(MaterialState.disabled)) {
        return kKomiControlGreen.withOpacity(0.38);
      }
      return kKomiControlGreen;
    }),
    checkColor: MaterialStateProperty.resolveWith((states) {
      if (states.contains(MaterialState.selected)) return kKomiControlOnGreen;
      return null;
    }),
  );
}

RadioThemeData komiRadioTheme({required bool mobile}) {
  if (!mobile) {
    return const RadioThemeData(splashRadius: 0);
  }
  return RadioThemeData(
    splashRadius: kRadialReactionRadius,
    fillColor: MaterialStateProperty.resolveWith((states) {
      if (states.contains(MaterialState.disabled)) return null;
      if (states.contains(MaterialState.selected)) return kKomiControlGreen;
      return null;
    }),
  );
}

/// Menu contextuel mobile : fond de carte partagé, coins 14, texte du thème.
PopupMenuThemeData komiMobilePopupMenuTheme(Brightness brightness) {
  final palette = KomiAboutPalette.of(brightness);
  return PopupMenuThemeData(
    color: komiDropdownMenuColor(brightness),
    textStyle: TextStyle(color: palette.text, fontSize: 16),
    shape: RoundedRectangleBorder(
      side: BorderSide(color: komiSettingsCardBorder(brightness)),
      borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
    ),
  );
}

DialogTheme komiMobileDialogTheme(Brightness brightness) {
  return DialogTheme(
    elevation: 8,
    backgroundColor: komiSettingsCardFill(brightness),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
      side: BorderSide(width: 1, color: komiSettingsCardBorder(brightness)),
    ),
  );
}

BottomSheetThemeData komiMobileBottomSheetTheme(Brightness brightness) {
  return BottomSheetThemeData(
    backgroundColor: komiSettingsCardFill(brightness),
    modalBackgroundColor: komiSettingsCardFill(brightness),
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(kKomiSettingsCardRadius)),
    ),
  );
}

AppBarTheme komiMobileAppBarTheme(Brightness brightness) {
  final palette = KomiAboutPalette.of(brightness);
  final icons = komiToolRestColor(brightness);
  return AppBarTheme(
    elevation: 0,
    shadowColor: Colors.transparent,
    backgroundColor: komiSettingsCardFill(brightness),
    foregroundColor: palette.text,
    iconTheme: IconThemeData(color: icons),
    actionsIconTheme: IconThemeData(color: icons),
  );
}

TabBarTheme komiMobileTabBarTheme(Brightness brightness) {
  final palette = KomiAboutPalette.of(brightness);
  return TabBarTheme(
    labelColor: kKomiControlGreen,
    unselectedLabelColor: palette.muted,
    indicatorColor: kKomiControlGreen,
  );
}

ColorScheme komiMobileColorScheme(Brightness brightness) {
  final palette = KomiAboutPalette.of(brightness);
  final base = brightness == Brightness.dark
      ? const ColorScheme.dark()
      : const ColorScheme.light();
  return base.copyWith(
    primary: palette.accent,
    onPrimary:
        brightness == Brightness.dark ? kKomiControlOnGreen : Colors.white,
    secondary: kKomiControlGreen,
    onSecondary: kKomiControlOnGreen,
    background: brightness == Brightness.dark
        ? const Color(0xFF16181C)
        : const Color(0xFFF6F7F9),
    surface: komiSettingsCardFill(brightness),
    onSurface: palette.text,
    outline: komiSettingsCardBorder(brightness),
  );
}

TextButtonThemeData komiMobileTextButtonTheme(Brightness brightness) {
  return TextButtonThemeData(
    style: TextButton.styleFrom(
      foregroundColor: KomiAboutPalette.of(brightness).accent,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}

IconThemeData komiMobileIconTheme(Brightness brightness) {
  return IconThemeData(color: komiToolRestColor(brightness));
}

CardTheme komiMobileCardTheme(Brightness brightness) {
  return CardTheme(
    color: komiSettingsCardFill(brightness),
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
      side: BorderSide(color: komiSettingsCardBorder(brightness)),
    ),
  );
}

BottomNavigationBarThemeData komiMobileNavigationTheme(Brightness brightness) {
  final palette = KomiAboutPalette.of(brightness);
  return BottomNavigationBarThemeData(
    backgroundColor: komiSettingsCardFill(brightness),
    selectedItemColor: kKomiControlGreen,
    unselectedItemColor: palette.muted,
    type: BottomNavigationBarType.fixed,
    elevation: 0,
  );
}
