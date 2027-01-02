import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/desktop/widgets/session_menu_colors.dart';

const Color _onLight = Color(0xFF202329);
const Color _onDark = Color(0xFFECEEF1);
const Color _primary = Color(0xFF4FBB85);
const Color _onGreen = Color(0xFF10261B);

ThemeData _trapTheme(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final Color onSurface = dark ? _onDark : _onLight;
  final Color surface =
      dark ? SessionMenuColors.menuSurfaceDark : const Color(0xFFFFFFFF);
  final ColorScheme scheme = dark
      ? ColorScheme.dark(
          primary: _primary,
          onSurface: onSurface,
          surface: surface,
        )
      : ColorScheme.light(
          primary: _primary,
          onSurface: onSurface,
          surface: surface,
        );
  return ThemeData(
    useMaterial3: false,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: TextTheme(
      // Le vert d'accent dans labelLarge ne doit pas teindre les entrées.
      labelLarge: const TextStyle(fontSize: 16, color: _primary),
      bodyMedium: TextStyle(color: onSurface),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: dark ? Colors.white70 : null,
        disabledForegroundColor: dark ? Colors.white70 : null,
      ),
    ),
  );
}

Color _textColor(WidgetTester tester, String label) {
  final Element element = tester.element(find.text(label));
  final Color? color = DefaultTextStyle.of(element).style.color;
  expect(color, isNotNull, reason: label);
  return color!;
}

Color _arrowColor(WidgetTester tester, String label) {
  final Element text = tester.element(find.text(label));
  Element? host;
  text.visitAncestorElements((Element ancestor) {
    if (ancestor.widget is MenuItemButton) {
      host = ancestor;
      return false;
    }
    return true;
  });
  expect(host, isNotNull, reason: label);
  Color? color;
  void walk(Element element) {
    final Widget widget = element.widget;
    if (widget is Icon && widget.icon == Icons.arrow_right) {
      color = IconTheme.of(element).color;
    }
    element.visitChildren(walk);
  }

  walk(host!);
  expect(color, isNotNull, reason: label);
  return color!;
}

void main() {
  test('les encres muettes suivent la palette du thème', () {
    final String common = File('lib/common.dart').readAsStringSync();
    Color muted(String variant) {
      final String marker = 'static const $variant = KomiPalette(';
      final int start = common.indexOf(marker);
      expect(start, greaterThanOrEqualTo(0));
      final int end = common.indexOf('\n  );', start);
      final String block = common.substring(start, end);
      final Match? match =
          RegExp('muted:\\s*Color\\((0x[0-9A-Fa-f]+)\\)').firstMatch(block);
      expect(match, isNotNull, reason: variant);
      return Color(int.parse(match!.group(1)!.substring(2), radix: 16));
    }

    expect(SessionMenuColors.lightMuted, muted('light'));
    expect(SessionMenuColors.darkMuted, muted('dark'));
    expect(
      KomiMenuHighlight.contrastRatio(
        SessionMenuColors.lightMuted,
        const Color(0xFFFFFFFF),
      ),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      KomiMenuHighlight.contrastRatio(
        SessionMenuColors.darkMuted,
        SessionMenuColors.menuSurfaceDark,
      ),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      KomiMenuHighlight.contrastRatio(_onGreen, _primary),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('la barre de session utilise le style commun', () {
    final String source =
        File('lib/desktop/widgets/remote_toolbar.dart').readAsStringSync();
    expect(source.contains('sessionMenuItemStyle(context)'), isTrue);
    expect(
      RegExp(r'sessionMenuItemStyle\(context, selected: selected\)')
          .allMatches(source)
          .length,
      2,
    );
    expect(RegExp(r'sessionMenuCheckedTheme\(').allMatches(source).length, 2);
    expect(source.contains('menuItemStyle('), isFalse);
  });

  for (final Brightness brightness in Brightness.values) {
    final String name = brightness == Brightness.dark ? 'sombre' : 'clair';
    final Color onSurface = brightness == Brightness.dark ? _onDark : _onLight;
    final Color surface = brightness == Brightness.dark
        ? SessionMenuColors.menuSurfaceDark
        : const Color(0xFFFFFFFF);

    testWidgets('couleurs réelles des entrées en thème $name', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: _trapTheme(brightness),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) {
              return Theme(
                data: Theme.of(context).copyWith(
                  menuButtonTheme: MenuButtonThemeData(
                    style: sessionMenuItemStyle(context),
                  ),
                ),
                child: Column(
                  children: [
                    MenuItemButton(
                      onPressed: () {},
                      trailingIcon: const Icon(Icons.arrow_right),
                      child: const Text('Repos'),
                    ),
                    MenuItemButton(
                      onPressed: () {},
                      style: sessionMenuItemStyle(context, selected: true),
                      trailingIcon: const Icon(Icons.arrow_right),
                      child: const Text('Fleche'),
                    ),
                    sessionMenuCheckedTheme(
                      context: context,
                      checkbox: true,
                      child: CheckboxMenuButton(
                        value: true,
                        onChanged: (_) {},
                        style: sessionMenuItemStyle(context, selected: true),
                        child: const Text('Coche'),
                      ),
                    ),
                    sessionMenuCheckedTheme(
                      context: context,
                      checkbox: false,
                      child: RadioMenuButton<int>(
                        value: 1,
                        groupValue: 1,
                        onChanged: (_) {},
                        style: sessionMenuItemStyle(context, selected: true),
                        child: const Text('Radio'),
                      ),
                    ),
                    sessionMenuCheckedTheme(
                      context: context,
                      checkbox: false,
                      child: RadioMenuButton<int>(
                        value: 1,
                        groupValue: 1,
                        onChanged: null,
                        style: sessionMenuItemStyle(context, selected: true),
                        child: const Text('Desactive'),
                      ),
                    ),
                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: () {},
                          child: const Text('Enfant'),
                        ),
                      ],
                      child: const Text('Sousmenu'),
                    ),
                    SubmenuButton(
                      style: sessionMenuItemStyle(context, selected: true),
                      menuChildren: [
                        MenuItemButton(
                          onPressed: () {},
                          child: const Text('Enfant selection'),
                        ),
                      ],
                      child: const Text('Sous selection'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ));
      await tester.pump();

      expect(_textColor(tester, 'Repos'), onSurface);
      expect(_textColor(tester, 'Sousmenu'), onSurface);
      expect(_textColor(tester, 'Repos'), isNot(_primary));
      expect(_textColor(tester, 'Repos'), isNot(Colors.white70));
      expect(
        KomiMenuHighlight.contrastRatio(onSurface, surface),
        greaterThanOrEqualTo(4.5),
      );

      expect(_textColor(tester, 'Coche'), _onGreen);
      expect(_textColor(tester, 'Radio'), _onGreen);
      expect(_textColor(tester, 'Fleche'), _onGreen);
      expect(_textColor(tester, 'Sous selection'), _onGreen);
      expect(_arrowColor(tester, 'Repos'), onSurface);
      expect(_arrowColor(tester, 'Fleche'), _onGreen);

      final Element disabledRadio = tester.element(find.byWidgetPredicate(
        (Widget widget) => widget is Radio<int> && widget.onChanged == null,
      ));
      expect(
        RadioTheme.of(disabledRadio).fillColor!.resolve(<MaterialState>{
          MaterialState.disabled,
          MaterialState.selected,
        }),
        brightness == Brightness.dark
            ? SessionMenuColors.darkMuted
            : SessionMenuColors.lightMuted,
      );

      final Element enabledRadio = tester.element(find.byWidgetPredicate(
        (Widget widget) => widget is Radio<int> && widget.onChanged != null,
      ));
      expect(
        RadioTheme.of(enabledRadio).fillColor!.resolve(<MaterialState>{
          MaterialState.selected,
        }),
        _onGreen,
      );

      final Element checkbox = tester.element(find.byType(Checkbox));
      expect(
        CheckboxTheme.of(checkbox).fillColor!.resolve(<MaterialState>{
          MaterialState.selected,
        }),
        _onGreen,
      );
      expect(
        CheckboxTheme.of(checkbox).checkColor!.resolve(<MaterialState>{
          MaterialState.selected,
        }),
        _primary,
      );
      expect(
        CheckboxTheme.of(checkbox).fillColor!.resolve(<MaterialState>{
          MaterialState.disabled,
          MaterialState.selected,
        }),
        brightness == Brightness.dark
            ? SessionMenuColors.darkMuted
            : SessionMenuColors.lightMuted,
      );

      final Color disabledLabel = _textColor(tester, 'Desactive');
      expect(disabledLabel, isNot(_onGreen));
      expect(disabledLabel, isNot(_primary));
      expect(disabledLabel, isNot(onSurface));
      expect(
        disabledLabel,
        brightness == Brightness.dark
            ? Colors.white70
            : _onLight.withOpacity(0.38),
      );
    });
  }
}
