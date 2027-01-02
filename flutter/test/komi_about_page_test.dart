import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_about_logic.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_settings_layout.dart';
import 'package:flutter_hbb/desktop/komi_update_logic.dart';
import 'package:flutter_hbb/desktop/pages/komi_about_page.dart';
import 'package:flutter_hbb/desktop/widgets/komi_version_badge.dart';
import 'package:flutter_test/flutter_test.dart';

const _snapshot = KomiAboutSnapshot(
  version: '2.0.0',
  buildDate: '2027-01-02 11:13',
  fingerprint:
      '7b368a403905e3c8eca12bc52de3256b22e5d3428e0f45a5c65e0b91faf66433',
  platformLabel: 'Linux x64',
);

void main() {
  test('about values come from the real fields, not the mockup literals', () {
    expect(komiAboutVersionValue('2.0.0', 'Linux x64'), '2.0.0 (Linux x64)');
    expect(komiAboutVersionValue('2.1.0', 'Windows arm64'),
        '2.1.0 (Windows arm64)');
    expect(komiAboutVersionValue('', ''), kKomiAboutUnavailable);
    expect(komiAboutBuildDate('2027-01-02 11:13'), '02/01/2027 11:13');
    expect(komiAboutBuildDate('02/01/2027 11:13'), '02/01/2027 11:13');
    expect(komiAboutBuildDate(''), kKomiAboutUnavailable);
    expect(komiAboutEngineValue(), 'RustDesk $kKomiUpstreamVersion');
    expect(kKomiUpstreamVersion, '1.5.5');
    expect(komiAboutEngineValue('1.5.4'), 'RustDesk 1.5.4');
    expect(komiAboutPlatformLabel('linux', 'x64'), 'Linux x64');
    expect(komiAboutPlatformLabel('macos', 'arm64'), 'macOS arm64');
    expect(komiVersionBadgeLabel('2.0.0'), 'Version 2.0');
    expect(komiVersionBadgeLabel(''), 'Version 2.0');
    expect(komiAboutFingerprintValue('abc'), 'abc');
    expect(komiAboutFingerprintValue('  '), kKomiAboutUnavailable);
  });

  test('the three links are labels only and the footer is the two legal lines',
      () {
    final links = komiAboutLinks();
    expect(links.map((link) => link.label), [
      'Code source',
      'Mentions légales',
      'Licence AGPL-3.0',
    ]);
    for (final link in links) {
      expect(link.label.contains('http'), isFalse);
      expect(link.label.contains(':'), isFalse);
      expect(link.url.startsWith('https://github.com/komjordan/KomiRemote'),
          isTrue);
    }
    expect(links[2].url, kKomiLicenceUrl);
    expect(kKomiAboutFooterPrimary,
        '© 2026-2027 Axel KAMGAING KOM. Tous droits réservés sur les modifications.');
    expect(kKomiAboutFooterSecondary,
        'Basé sur RustDesk, © Purslane Tech Pte. Ltd. Licence GNU AGPL-3.0.');
    for (final text in [
      kKomiAboutFooterPrimary,
      kKomiAboutFooterSecondary,
      kKomiAboutUpdateLabel,
      kKomiAboutTagline,
    ]) {
      expect(text.contains('!'), isFalse);
      expect(text.contains('—'), isFalse);
      expect(text.contains('–'), isFalse);
    }
  });

  test('one settings column until the window can hold two readable ones', () {
    expect(kKomiAboutCardMaxWidth, 980);
    expect(kKomiSettingsCardMaxWidth, 980);
    expect(komiSettingsColumnCount(1100, 6), 1);
    expect(komiSettingsColumnCount(1400, 1), 1);
    expect(komiSettingsColumnCount(1400, 4), 2);
    expect(komiSettingsColumnWidth(400, 1), 400);
    expect(komiSettingsColumnWidth(1400, 2),
        lessThanOrEqualTo(kKomiSettingsColumnMaxWidth));
    expect(komiSettingsColumnWidth(1400, 2),
        greaterThanOrEqualTo(kKomiSettingsColumnMinWidth));
  });

  testWidgets('the version badge is a reusable green pill', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: KomiVersionBadge(
        version: '2.0.0',
        background: Color(0xFF1F3A2C),
        foreground: Color(0xFF4FBB85),
      ),
    ));
    final text = tester.widget<Text>(find.text('Version 2.0'));
    expect(text.style!.color, const Color(0xFF4FBB85));
    final box = tester.widget<Container>(find.byType(Container));
    final decoration = box.decoration! as BoxDecoration;
    expect(decoration.color, const Color(0xFF1F3A2C));
    expect(decoration.borderRadius, BorderRadius.circular(20));
  });

  testWidgets('the shared badge follows the about palette', (tester) async {
    Future<void> pump(Brightness brightness) {
      return tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        themeAnimationDuration: Duration.zero,
        home: const KomiVersionBadge(version: '2.0.0'),
      ));
    }

    await pump(Brightness.dark);
    expect(
      tester.widget<Text>(find.text('Version 2.0')).style!.color,
      KomiAboutPalette.dark.badgeForeground,
    );
    var box = tester.widget<Container>(find.byType(Container));
    expect(
      (box.decoration! as BoxDecoration).color,
      KomiAboutPalette.dark.badgeBackground,
    );

    await pump(Brightness.light);
    expect(
      tester.widget<Text>(find.text('Version 2.0')).style!.color,
      KomiAboutPalette.light.badgeForeground,
    );
    box = tester.widget<Container>(find.byType(Container));
    expect(
      (box.decoration! as BoxDecoration).color,
      KomiAboutPalette.light.badgeBackground,
    );
  });

  testWidgets('the about card matches the mockup and shows live fields',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: const Scaffold(body: KomiAboutPage(snapshot: _snapshot)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Komi Remote', findRichText: true), findsOneWidget);
    expect(find.text('Version 2.0'), findsOneWidget);
    expect(find.text(kKomiAboutTagline), findsOneWidget);
    expect(find.text(kKomiAboutUpdateLabel), findsOneWidget);
    expect(find.text('2.0.0 (Linux x64)'), findsOneWidget);
    expect(find.text('02/01/2027 11:13'), findsOneWidget);
    expect(find.text('RustDesk 1.5.5'), findsOneWidget);
    expect(find.text(_snapshot.fingerprint), findsOneWidget);
    final fingerprint =
        tester.getSize(find.byKey(const Key('komi-about-fingerprint')));
    final fingerprintText = tester.getSize(find.text(_snapshot.fingerprint));
    final valueColumn = tester.getSize(
      find
          .ancestor(
            of: find.byKey(const Key('komi-about-fingerprint')),
            matching: find.byType(Align),
          )
          .first,
    );
    // The background hugs the hash (padding and border only). It does not
    // stretch to the value column. The glyph width depends on the test font.
    expect(fingerprint.width, greaterThan(fingerprintText.width));
    expect(fingerprint.width, lessThan(fingerprintText.width + 40));
    expect(valueColumn.width, greaterThan(fingerprint.width));
    expect(find.text('Code source'), findsOneWidget);
    expect(find.text('Mentions légales'), findsOneWidget);
    expect(find.text('Licence AGPL-3.0'), findsOneWidget);
    expect(find.text(kKomiAboutFooterPrimary), findsOneWidget);
    expect(find.text(kKomiAboutFooterSecondary), findsOneWidget);
    expect(find.textContaining('http'), findsNothing);
    expect(find.textContaining('Éditeur'), findsNothing);
    expect(find.textContaining('Portfolio'), findsNothing);
    expect(find.textContaining('Fait avec'), findsNothing);
    expect(tester.takeException(), isNull);

    final card = tester.getRect(find.byKey(const Key('komi-about-card')));
    expect(card.width, kKomiAboutCardMaxWidth);
    expect(card.center.dx, closeTo(700, 1));

    final logo = tester.getRect(find.byKey(const Key('komi-about-logo')));
    final logoImage =
        tester.widget<Image>(find.byKey(const Key('komi-about-logo')));
    expect(logoImage.image, isA<AssetImage>());
    expect((logoImage.image as AssetImage).assetName, 'assets/icon.png');
    expect(logoImage.width, 76);
    expect(logoImage.height, 76);
    final button = tester.getRect(find.text(kKomiAboutUpdateLabel));
    expect(button.left, greaterThan(logo.right));
    expect(logo.height, 76);

    final primary = tester.widget<Text>(find.text(kKomiAboutFooterPrimary));
    final secondary = tester.widget<Text>(find.text(kKomiAboutFooterSecondary));
    expect(primary.style!.fontSize, greaterThan(secondary.style!.fontSize!));

    var foundGradient = false;
    for (final box
        in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))) {
      final decoration = box.decoration;
      if (decoration is BoxDecoration &&
          decoration.gradient is LinearGradient) {
        final colors = (decoration.gradient! as LinearGradient).colors;
        expect(colors.first, kKomiAboutGradientTopDark);
        expect(colors.last, kKomiAboutGradientBottomDark);
        foundGradient = true;
      }
    }
    expect(foundGradient, isTrue);
  });

  testWidgets('light theme keeps the same about structure', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      home: const Scaffold(body: KomiAboutPage(snapshot: _snapshot)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Version 2.0'), findsOneWidget);
    expect(find.text(kKomiAboutFooterSecondary), findsOneWidget);
    expect(find.text(kKomiAboutUpdateLabel), findsOneWidget);
    var foundGradient = false;
    for (final box
        in tester.widgetList<DecoratedBox>(find.byType(DecoratedBox))) {
      final decoration = box.decoration;
      if (decoration is BoxDecoration &&
          decoration.gradient is LinearGradient) {
        final colors = (decoration.gradient! as LinearGradient).colors;
        expect(colors.first, kKomiAboutGradientTopLight);
        expect(colors.last, kKomiAboutGradientBottomLight);
        foundGradient = true;
      }
    }
    expect(foundGradient, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a narrow about window does not overflow', (tester) async {
    tester.view.physicalSize = const Size(340, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: const Scaffold(body: KomiAboutPage(snapshot: _snapshot)),
    ));
    await tester.pumpAndSettle();
    final card = tester.getSize(find.byKey(const Key('komi-about-card')));
    expect(card.width, lessThan(340));
    expect(card.width, greaterThan(280));
    final logo = tester.getRect(find.byKey(const Key('komi-about-logo')));
    final button = tester.getRect(find.text(kKomiAboutUpdateLabel));
    expect(button.top, greaterThan(logo.bottom - 1));
    final fingerprint =
        tester.getSize(find.byKey(const Key('komi-about-fingerprint')));
    final cardWidth = card.width;
    expect(fingerprint.width, lessThanOrEqualTo(cardWidth));
    expect(fingerprint.width, greaterThan(40));
    expect(find.text(_snapshot.fingerprint), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the update button shows the real manual check result',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: KomiAboutPage(
          snapshot: _snapshot,
          checkForUpdate: () async {
            calls += 1;
            await Future<void>.delayed(const Duration(milliseconds: 30));
            return const KomiManualUpdateResult(KomiManualUpdateKind.upToDate);
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('komi-about-update')));
    await tester.pump();
    expect(find.text(kKomiUpdateCheckingMessage), findsOneWidget);
    await tester.tap(find.byKey(const Key('komi-about-update')));
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpAndSettle();
    expect(find.text('Aucune mise à jour disponible'), findsOneWidget);
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an available update keeps the card and offers the release',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: KomiAboutPage(
          snapshot: _snapshot,
          checkForUpdate: () async => KomiManualUpdateResult(
            KomiManualUpdateKind.available,
            KomiUpdateInfo(
              '2.1.0',
              0,
              Uri.parse(
                  'https://github.com/komjordan/KomiRemote/releases/tag/v2.1.0'),
              'Correctifs',
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('komi-about-update')));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle version disponible (2.1.0)'), findsOneWidget);
    expect(find.text(kKomiUpdateOpenLabel), findsOneWidget);
    expect(find.text('Correctifs'), findsOneWidget);
    expect(find.text(kKomiAboutUpdateLabel), findsOneWidget);
    expect(find.text(kKomiAboutFooterPrimary), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'settings cards stay centered and split only on a very wide window',
      (tester) async {
    Future<void> pump(double width) async {
      tester.view.physicalSize = Size(width, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        home: KomiSettingsBody(
          children: [
            LayoutBuilder(
              key: const Key('a'),
              builder: (context, constraints) =>
                  SizedBox(width: constraints.maxWidth, height: 80),
            ),
            const SizedBox(key: Key('empty'), height: 0),
            LayoutBuilder(
              key: const Key('b'),
              builder: (context, constraints) =>
                  SizedBox(width: constraints.maxWidth, height: 40),
            ),
            LayoutBuilder(
              key: const Key('c'),
              builder: (context, constraints) =>
                  SizedBox(width: constraints.maxWidth, height: 30),
            ),
          ],
        ),
      ));
      await tester.pumpAndSettle();
    }

    await pump(720);
    final narrowA = tester.getRect(find.byKey(const Key('a')));
    final narrowB = tester.getRect(find.byKey(const Key('b')));
    expect(narrowB.top, greaterThan(narrowA.bottom - 1));
    expect(narrowA.left, closeTo(narrowB.left, 1));
    expect(narrowA.center.dx, closeTo(360, 1));
    expect(narrowA.width, lessThanOrEqualTo(kKomiSettingsCardMaxWidth));

    await pump(1680);
    final wideA = tester.getRect(find.byKey(const Key('a')));
    final wideB = tester.getRect(find.byKey(const Key('b')));
    final wideC = tester.getRect(find.byKey(const Key('c')));
    expect(wideB.top, closeTo(wideA.top, 1));
    expect(wideB.left, greaterThan(wideA.right));
    expect(wideC.left, closeTo(wideB.left, 1));
    expect(wideC.top, greaterThanOrEqualTo(wideB.bottom - 1));
    expect(wideA.width, lessThanOrEqualTo(kKomiSettingsColumnMaxWidth));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the selected settings entry uses the mockup green',
      (tester) async {
    Future<void> pump(Brightness brightness) async {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(brightness),
        themeMode: ThemeMode.light,
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
          body: KomiSettingsNavTile(
            selected: true,
            icon: Icons.info,
            label: 'À propos',
            onTap: () {},
          ),
        ),
      ));
    }

    await pump(Brightness.dark);
    final palette = KomiAboutPalette.dark;
    final tile = find.byType(KomiSettingsNavTile);
    final material = tester.widget<Material>(
      find.descendant(of: tile, matching: find.byType(Material)),
    );
    expect(material.color, palette.navSelectedBackground);
    final box = tester.widget<Container>(
      find.descendant(of: tile, matching: find.byType(Container)),
    );
    final border = (box.decoration! as BoxDecoration).border! as Border;
    expect(border.left.width, 3);
    expect(border.left.color, palette.navSelectedForeground);
    expect(find.byIcon(Icons.info), findsOneWidget);

    await pump(Brightness.light);
    final light = tester.widget<Material>(
      find.descendant(of: tile, matching: find.byType(Material)),
    );
    expect(light.color, KomiAboutPalette.light.navSelectedBackground);
  });
}
