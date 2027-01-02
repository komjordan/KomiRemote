import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/komi_mobile_theme.dart';
import 'package:flutter_hbb/common/komi_shared_style.dart';
import 'package:flutter_hbb/desktop/komi_about_logic.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/widgets/komi_left_panel_logic.dart';
import 'package:flutter_hbb/mobile/komi_mobile_chrome.dart';
import 'package:flutter_hbb/mobile/pages/komi_mobile_about_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:settings_ui/settings_ui.dart';

const _fingerprint =
    '7b368a403905e3c8eca12bc52de3256b22e5d3428e0f45a5c65e0b91faf66433';

const _snapshot = KomiAboutSnapshot(
  version: '2.0.0',
  buildDate: '2027-01-02 11:13',
  fingerprint: _fingerprint,
  platformLabel: 'Android arm64',
);

Future<void> _pump(WidgetTester tester, Widget home, {bool dark = true}) {
  return tester.pumpWidget(MaterialApp(
    key: ValueKey<bool>(dark),
    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
    theme: ThemeData.light(),
    darkTheme: ThemeData.dark(),
    home: home,
  ));
}

TextSpan? _spanWithText(InlineSpan span, String text) {
  if (span is TextSpan) {
    if (span.text == text) return span;
    for (final child in span.children ?? const <InlineSpan>[]) {
      final found = _spanWithText(child, text);
      if (found != null) return found;
    }
  }
  return null;
}

void main() {
  testWidgets('mobile about page follows the validated card', (tester) async {
    String? copied;
    await _pump(
      tester,
      KomiMobileAboutPage(
        snapshot: _snapshot,
        id: '123 456 789',
        onCopy: (value) => copied = value,
      ),
    );

    expect(find.text('Bureau à distance'), findsOneWidget);
    expect(find.text('Version 2.0'), findsOneWidget);
    expect(find.text('2.0.0 (Android arm64)'), findsOneWidget);
    expect(find.text('02/01/2027 11:13'), findsOneWidget);
    expect(find.text('RustDesk 1.5.5'), findsOneWidget);
    expect(find.text(_fingerprint), findsOneWidget);
    expect(find.text('ID'), findsOneWidget);
    expect(find.text('123 456 789'), findsOneWidget);
    expect(find.text('Code source'), findsOneWidget);
    expect(find.text('Mentions légales'), findsOneWidget);
    expect(find.text('Licence AGPL-3.0'), findsOneWidget);
    expect(find.text(kKomiAboutFooterPrimary), findsOneWidget);
    expect(find.text(kKomiAboutFooterSecondary), findsOneWidget);
    expect(find.textContaining('http'), findsNothing);
    expect(find.text(kKomiAboutUpdateLabel), findsNothing);

    final titles = find.byWidgetPredicate((widget) {
      if (widget is! RichText) return false;
      final span = widget.text;
      if (span is! TextSpan) return false;
      final plain = span.toPlainText();
      return plain.contains('Komi') && plain.contains('Remote');
    });
    expect(titles, findsWidgets);
    final rich = tester.widget<RichText>(titles.first);
    final accent = _spanWithText(rich.text, 'Remote');
    expect(accent, isNotNull);
    expect(accent!.style?.color, KomiAboutPalette.dark.accent);

    final card = tester
        .widget<Container>(find.byKey(const Key('komi-mobile-about-card')));
    final decoration = card.decoration! as BoxDecoration;
    expect(decoration.color, KomiAboutPalette.dark.card);
    expect(decoration.borderRadius, BorderRadius.circular(14));
    expect(
      (decoration.border! as Border).top.color,
      KomiAboutPalette.dark.cardBorder,
    );

    await tester.ensureVisible(
        find.byKey(const Key('komi-mobile-about-copy-fingerprint')));
    await tester
        .tap(find.byKey(const Key('komi-mobile-about-copy-fingerprint')));
    await tester.pump();
    expect(copied, _fingerprint);
  });

  testWidgets('settings sections are rounded theme cards', (tester) async {
    Future<void> expectCard(bool dark) async {
      await _pump(
        tester,
        KomiMobileSettingsList(
          sections: [
            SettingsSection(
              title: const Text('Compte'),
              tiles: [
                SettingsTile(title: const Text('Langue')),
              ],
            ),
          ],
        ),
        dark: dark,
      );
      final palette = dark ? KomiAboutPalette.dark : KomiAboutPalette.light;
      final brightness = dark ? Brightness.dark : Brightness.light;
      final cardContext =
          tester.element(find.byKey(const Key('komi-mobile-settings-card')));
      expect(Theme.of(cardContext).brightness, brightness);
      final card = tester.widget<Container>(
          find.byKey(const Key('komi-mobile-settings-card')));
      final decoration = card.decoration! as BoxDecoration;
      expect(decoration.color, komiSettingsCardFill(brightness));
      expect(decoration.color,
          dark ? kKomiSettingsCardDark : const Color(0xFFFFFFFF));
      expect(decoration.borderRadius, BorderRadius.circular(14));
      expect((decoration.border! as Border).top.color,
          komiSettingsCardBorder(brightness));
      final titleStyle = tester
          .widget<DefaultTextStyle>(find
              .ancestor(
                of: find.text('Compte'),
                matching: find.byType(DefaultTextStyle),
              )
              .first)
          .style;
      expect(titleStyle.color, palette.accent);
      expect(find.byKey(const Key('komi-mobile-settings')), findsOneWidget);
    }

    await expectCard(true);
    await expectCard(false);
  });

  testWidgets('a chosen radio row is green with dark ink', (tester) async {
    await _pump(
      tester,
      Scaffold(
        body: getRadio<String>(const Text('Français'), 'fr', 'fr', (_) {}),
      ),
    );
    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.selected, isTrue);
    expect(tile.selectedTileColor, const Color(0xFF4FBB85));
    expect(tile.selectedColor, const Color(0xFF10261B));
  });

  test('mobile controls are green and the check stays readable', () {
    final checkbox = komiCheckboxTheme(mobile: true);
    final fill = checkbox.fillColor!.resolve({MaterialState.selected});
    final check = checkbox.checkColor!.resolve({MaterialState.selected});
    expect(fill, const Color(0xFF4FBB85));
    expect(check, const Color(0xFF10261B));
    expect(KomiMenuHighlight.contrastRatio(fill!, check!),
        greaterThanOrEqualTo(4.5));

    expect(
      komiSwitchTheme(mobile: true)
          .thumbColor!
          .resolve({MaterialState.selected}),
      const Color(0xFF4FBB85),
    );
    expect(
      komiRadioTheme(mobile: true).fillColor!.resolve({MaterialState.selected}),
      const Color(0xFF4FBB85),
    );

    final desktop = komiCheckboxTheme(mobile: false);
    expect(desktop.fillColor, isNull);
    expect(desktop.checkColor, isNull);
    expect(MyTheme.checkboxTheme().fillColor, isNull);
    expect(MyTheme.checkboxTheme().checkColor, isNull);
  });

  test('mobile menus use the shared card and desktop menus stay radius 8', () {
    final popup = komiMobilePopupMenuTheme(Brightness.dark);
    expect(popup.color, kKomiSettingsCardDark);
    final mobileShape = popup.shape! as RoundedRectangleBorder;
    expect(mobileShape.borderRadius, BorderRadius.circular(14));
    expect(mobileShape.side.color, kKomiSettingsCardBorderDark);
    expect(komiMobilePopupMenuTheme(Brightness.light).color,
        kKomiSettingsCardLight);
    expect(komiMobileDialogTheme(Brightness.dark).backgroundColor,
        kKomiSettingsCardDark);
    expect(komiMobileDialogTheme(Brightness.light).backgroundColor,
        const Color(0xFFFFFFFF));
    expect(komiMobileBottomSheetTheme(Brightness.dark).backgroundColor,
        kKomiSettingsCardDark);
    expect(komiMobileAppBarTheme(Brightness.dark).backgroundColor,
        kKomiSettingsCardDark);
    expect(komiMobileAppBarTheme(Brightness.light).backgroundColor,
        const Color(0xFFFFFFFF));
    expect(komiMobileNavigationTheme(Brightness.dark).backgroundColor,
        kKomiSettingsCardDark);
    expect(
        komiMobileCardTheme(Brightness.light).color, const Color(0xFFFFFFFF));

    final light =
        MyTheme.lightTheme.popupMenuTheme.shape! as RoundedRectangleBorder;
    final dark =
        MyTheme.darkTheme.popupMenuTheme.shape! as RoundedRectangleBorder;
    expect(light.borderRadius, BorderRadius.circular(8));
    expect(dark.borderRadius, BorderRadius.circular(8));
    expect(dark.side.color, KomiPalette.dark.border);
    final dialog =
        MyTheme.lightTheme.dialogTheme.shape! as RoundedRectangleBorder;
    expect(dialog.borderRadius, BorderRadius.circular(18));
  });

  testWidgets('the phone header puts Remote in green on the logo gradient',
      (tester) async {
    await _pump(tester, const Scaffold(body: KomiMobileLogoHeader()));
    expect(find.text('Bureau à distance'), findsOneWidget);
    expect(find.byType(KomiLogoZoneBackdrop), findsOneWidget);
    final box = tester.widget<DecoratedBox>(find.descendant(
      of: find.byType(KomiLogoZoneBackdrop),
      matching: find.byType(DecoratedBox),
    ));
    final gradient =
        (box.decoration as BoxDecoration).gradient! as LinearGradient;
    expect(gradient.colors.first, kKomiAboutGradientTopDark);
    expect(gradient.colors.last, kKomiAboutGradientBottomDark);

    final rich = tester.widget<RichText>(find.byWidgetPredicate((widget) {
      if (widget is! RichText) return false;
      final span = widget.text;
      return span is TextSpan && span.toPlainText().contains('Remote');
    }));
    final accent = _spanWithText(rich.text, 'Remote');
    expect(accent, isNotNull);
    expect(accent!.style?.color, const Color(0xFF4FBB85));
  });

  test('Key is translated once and the mobile dialog uses translate', () {
    final fr = File('../src/lang/fr.rs').readAsStringSync();
    final en = File('../src/lang/en.rs').readAsStringSync();
    expect(RegExp(r'\("Key", "Clé"\)').allMatches(fr).length, 1);
    expect(RegExp(r'\("Key", "Key"\)').allMatches(en).length, 1);
    final dialog = File('lib/mobile/widgets/dialog.dart').readAsStringSync();
    expect(dialog.contains("translate('Key')"), isTrue);
    expect(dialog.contains("buildField('Key'"), isFalse);
  });
}
