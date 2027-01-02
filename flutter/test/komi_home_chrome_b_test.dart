import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/widgets/komi_connect_card.dart';
import 'package:flutter_hbb/desktop/widgets/komi_peer_card.dart';
import 'package:flutter_hbb/desktop/widgets/komi_peer_tabs.dart';
import 'package:flutter_hbb/desktop/widgets/komi_top_bar.dart';
import 'package:flutter_hbb/desktop/widgets/komi_version_badge.dart';
import 'package:flutter_test/flutter_test.dart';

const _hintFr = 'Saisissez l\u2019ID ou le nom du poste\u2026';

void main() {
  test('placeholder français du champ de connexion', () {
    expect(komiConnectFieldHint('fr', 'Enter Remote ID'), _hintFr);
    expect(komiConnectFieldHint('fr_FR', 'Enter Remote ID'), _hintFr);
    expect(komiConnectFieldHint('fr-CA', 'Enter Remote ID'), _hintFr);
    expect(komiConnectFieldHint('en', 'Enter Remote ID'), 'Enter Remote ID');
    expect(
        komiConnectFieldHint('en', 'Saisissez l\u2019ID de l\u2019appareil distant'),
        _hintFr);
    expect(komiConnectFieldHint('de', 'Remote-ID eingeben'),
        'Remote-ID eingeben');
    expect(_hintFr.contains('!'), isFalse);
    expect(_hintFr.contains('\u2014'), isFalse);
  });

  test('badge Version 2.0 sans changer la version produit', () {
    expect(komiTopBarVersionText(), 'Version 2.0');
    expect(komiTopBarVersionText('2.0.0'), 'Version 2.0');
    expect(komiTopBarVersionText('2.1.0'), 'Version 2.1');
    expect(komiFooterVersionText(), 'Komi Remote Version 2.0');
    expect(KomiAboutPalette.dark.badgeBackground, const Color(0xFF1F3A2C));
    expect(KomiAboutPalette.dark.badgeForeground, const Color(0xFF4FBB85));
    expect(KomiAboutPalette.light.badgeBackground, const Color(0xFFE7F4ED));
    expect(KomiAboutPalette.light.badgeForeground, const Color(0xFF238454));
    expect(kKomiHomeTabKey, 'Home');
    expect(kKomiSettingsTabKey, 'Settings');
    for (final label in [komiTopBarVersionText(), komiFooterVersionText()]) {
      expect(label.contains('!'), isFalse);
      expect(label.contains('\u2014'), isFalse);
    }
  });

  test('le menu expose le nom personnalisé et À propos', () {
    final actions = komiMainMenuActions(
      settingsEnabled: true,
      safetyEnabled: true,
      networkEnabled: true,
      aboutEnabled: true,
      settingsLabel: 'Paramètres',
      customNameLabel: 'Nom de connexion personnalisé',
      relayLabel: 'Serveur ID/relais',
      aboutLabel: 'À propos',
    );
    expect(actions.map((action) => action.id), [
      KomiMainMenuAction.settings,
      KomiMainMenuAction.customName,
      KomiMainMenuAction.relay,
      KomiMainMenuAction.about,
    ]);
    for (final action in actions) {
      expect(action.label.contains('!'), isFalse);
      expect(action.label.contains('\u2014'), isFalse);
    }

    final aboutOnly = komiMainMenuActions(
      settingsEnabled: false,
      safetyEnabled: false,
      networkEnabled: false,
      aboutEnabled: true,
      settingsLabel: 'Paramètres',
      customNameLabel: 'Nom de connexion personnalisé',
      relayLabel: 'Serveur ID/relais',
      aboutLabel: 'À propos',
    );
    expect(aboutOnly.map((action) => action.id), [KomiMainMenuAction.about]);
  });

  test('onglets des postes et colonnes de la grille', () {
    expect(komiPeerTabsShowLabels(900), isFalse);
    expect(komiPeerTabsShowLabels(1099), isFalse);
    expect(komiPeerTabsShowLabels(1100), isTrue);
    expect(komiPeerTabsShowLabels(1400), isTrue);
    expect(komiPeerTabIcon(0), Icons.schedule);
    expect(komiPeerTabIcon(1), Icons.star_border);
    expect(komiPeerTabIcon(2), Icons.explore_outlined);
    expect(komiPeerGridColumns(1084), 5);
    expect(komiPeerGridColumns(800), 4);
    expect(komiPeerGridColumns(616), 3);
    expect(komiPeerGridColumns(400), 2);
    expect(komiPeerGridColumns(200), 1);
    expect(komiPeerCardWidth(1084), closeTo((1084 - 12 * 4) / 5, 0.001));
    expect(komiPeerCardWidth(616), closeTo((616 - 12 * 2) / 3, 0.001));
    expect(kKomiPeerCardHeight, 122);
    expect(kKomiTitleBarHeight, 42);
    expect(kKomiPaneInset, 12);
    expect(kKomiPeerHintHeight, 30);
    expect(kKomiPeerHintGap, 6);
  });

  test('les fichiers partagés gardent le journal et évitent les onglets dupliqués',
      () {
    final tabPage =
        File('lib/desktop/pages/desktop_tab_page.dart').readAsStringSync();
    final connection =
        File('lib/desktop/pages/connection_page.dart').readAsStringSync();
    final peers =
        File('lib/common/widgets/peer_tab_page.dart').readAsStringSync();
    final consts = File('lib/consts.dart').readAsStringSync();
    expect(tabPage.contains('select: false'), isTrue);
    expect(tabPage.contains('onKomiMenuAction'), isTrue);
    expect(tabPage.contains('openKomiSettings'), isTrue);
    expect(tabPage.contains('OutlinedButton'), isFalse);
    expect(connection.contains('const KomiConnectionLogBand()'), isTrue);
    expect(connection.contains('KomiConnectCard'), isTrue);
    expect(connection.contains('KomiConnectSplitButton'), isTrue);
    expect(connection.contains('_buildKomiConnectionTitle'), isFalse);
    expect(connection.contains('IDTextInputFormatter'), isTrue);
    expect(connection.contains('kKomiPaneInset'), isTrue);
    expect(peers.contains('KomiPeerHint'), isTrue);
    expect(peers.contains('kKomiPaneInset'), isTrue);
    expect(consts.contains('const String kTabLabelHomePage = "Home";'), isTrue);
    expect(
        consts.contains('const String kTabLabelSettingPage = "Settings";'),
        isTrue);
    expect(consts.contains('kDesktopRemoteTabBarHeight = 28.0'), isTrue);
  });

  testWidgets('barre du haut : Accueil, Paramètres, badge Version 2.0 et menu',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? selected;
    var tab = 0;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('fr'),
      theme: ThemeData(brightness: Brightness.dark),
      themeAnimationDuration: Duration.zero,
      home: Scaffold(
        body: KomiTopBar(
          panel: const Color(0xFF1E2126),
          background: const Color(0xFF16181C),
          border: const Color(0xFF353941),
          text: const Color(0xFFECEEF1),
          muted: const Color(0xFFA7ADB7),
          accent: const Color(0xFF4FBB85),
          accentSoft: const Color(0xFF223A30),
          logo: const SizedBox(width: 23, height: 23, key: Key('komi-logo')),
          tabs: const [
            KomiMainTabSpec(
              key: kKomiHomeTabKey,
              label: 'Accueil',
              icon: Icons.home_outlined,
            ),
            KomiMainTabSpec(
              key: kKomiSettingsTabKey,
              label: 'Paramètres',
              icon: Icons.settings_outlined,
              outlinedWhenIdle: true,
            ),
          ],
          selectedIndex: 0,
          onSelectTab: (index) => tab = index,
          menuActions: const [
            KomiMainMenuAction(
              KomiMainMenuAction.customName,
              'Nom de connexion personnalisé',
              Icons.badge_outlined,
            ),
            KomiMainMenuAction(
              KomiMainMenuAction.about,
              'À propos',
              Icons.info_outline,
            ),
          ],
          onMenuAction: (id) => selected = id,
          windowButtons: const SizedBox(width: 72, height: 28),
        ),
      ),
    ));

    expect(find.text('Accueil'), findsOneWidget);
    expect(find.text('Paramètres'), findsOneWidget);
    expect(find.text('Version 2.0'), findsOneWidget);
    expect(find.text('v2.0'), findsNothing);
    expect(find.byType(KomiVersionBadge), findsOneWidget);
    final badge = _topBadge(tester);
    final decoration = badge.decoration! as BoxDecoration;
    expect(decoration.color, KomiAboutPalette.dark.badgeBackground);
    expect(decoration.borderRadius, BorderRadius.circular(20));
    final version = tester.widget<Text>(find.text('Version 2.0'));
    expect(version.style!.color, KomiAboutPalette.dark.badgeForeground);
    expect(version.style!.fontSize, 12);
    expect(find.byIcon(Icons.menu), findsOneWidget);
    expect(find.byKey(const Key('komi-logo')), findsOneWidget);

    await tester.tap(find.text('Paramètres'));
    await tester.pump();
    expect(tab, 1);

    await tester.tap(find.byKey(const Key('komi-main-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Nom de connexion personnalisé'), findsOneWidget);
    expect(find.text('À propos'), findsOneWidget);
    await tester.tap(find.text('Nom de connexion personnalisé'));
    await tester.pumpAndSettle();
    expect(selected, KomiMainMenuAction.customName);

    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.light),
      themeAnimationDuration: Duration.zero,
      home: Scaffold(
        body: KomiTopBar(
          panel: const Color(0xFFFFFFFF),
          background: const Color(0xFFF6F7F9),
          border: const Color(0xFFCFD5DC),
          text: const Color(0xFF202329),
          muted: const Color(0xFF5F6671),
          accent: const Color(0xFF238454),
          accentSoft: const Color(0xFFE7F4ED),
          tabs: const [
            KomiMainTabSpec(
              key: kKomiHomeTabKey,
              label: 'Accueil',
              icon: Icons.home_outlined,
            ),
          ],
          selectedIndex: 0,
          onSelectTab: (_) {},
          menuActions: const [],
          windowButtons: const SizedBox(width: 72, height: 28),
        ),
      ),
    ));
    final lightDecoration = _topBadge(tester).decoration! as BoxDecoration;
    expect(lightDecoration.color, KomiAboutPalette.light.badgeBackground);
    expect(
      tester.widget<Text>(find.text('Version 2.0')).style!.color,
      KomiAboutPalette.light.badgeForeground,
    );
  });

  test('la barre réutilise le badge d\'À propos', () {
    final top = File('lib/desktop/widgets/komi_top_bar.dart').readAsStringSync();
    final badge =
        File('lib/desktop/widgets/komi_version_badge.dart').readAsStringSync();
    expect(top.contains('class KomiVersionBadge'), isFalse);
    expect(top.contains("Key('komi-top-version')"), isTrue);
    expect(top.contains('KomiVersionBadge('), isTrue);
    expect(badge.contains('class KomiVersionBadge'), isTrue);
    expect(badge.contains('palette.badgeBackground'), isTrue);
    expect(badge.contains('palette.badgeForeground'), isTrue);
  });

  testWidgets('carte de connexion : titre à gauche, loupe et bouton scindé',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var connected = 0;
    Offset? menuAt;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: KomiConnectCard(
          title: 'Contrôler un bureau à distance',
          helpTooltip: 'Aide',
          onHelp: () {},
          input: const TextField(
            decoration: InputDecoration(
              hintText: _hintFr,
              border: InputBorder.none,
              isCollapsed: true,
            ),
          ),
          connectButton: KomiConnectSplitButton(
            label: 'Se connecter',
            menuOpen: false,
            onConnect: () => connected++,
            onMenu: (position) => menuAt = position,
          ),
        ),
      ),
    ));

    final title =
        tester.widget<Text>(find.byKey(const Key('komi-connect-title')));
    expect(title.textAlign, TextAlign.left);
    expect(title.data, 'Contrôler un bureau à distance');
    expect(find.byKey(const Key('komi-connect-search')), findsOneWidget);
    expect(find.text(_hintFr), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);

    await tester.tap(find.byKey(const Key('komi-connect-button')));
    await tester.pump();
    expect(connected, 1);

    await tester.tap(find.byKey(const Key('komi-connect-menu')));
    await tester.pump();
    expect(menuAt, isNotNull);
    expect(menuAt!.dx, greaterThan(0));
  });

  testWidgets('onglets des postes : libellés larges, icônes et tooltip étroits',
      (tester) async {
    Future<void> pumpStrip(double width) {
      return tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: Size(width, 700)),
          child: const Scaffold(
            body: KomiPeerTabStrip(
              tabs: [
                KomiPeerTabSpec(Icons.schedule, 'Sessions récentes'),
                KomiPeerTabSpec(Icons.star_border, 'Favoris'),
                KomiPeerTabSpec(Icons.explore_outlined, 'Réseau'),
              ],
              selectedIndex: 0,
            ),
          ),
        ),
      ));
    }

    await pumpStrip(900);
    expect(find.text('Sessions récentes'), findsNothing);
    expect(find.text('Favoris'), findsNothing);
    expect(find.text('Réseau'), findsNothing);
    expect(find.byTooltip('Sessions récentes'), findsOneWidget);
    expect(find.byTooltip('Favoris'), findsOneWidget);
    expect(find.byTooltip('Réseau'), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(find.byIcon(Icons.star_border), findsOneWidget);
    expect(find.byIcon(Icons.explore_outlined), findsOneWidget);

    await pumpStrip(1400);
    expect(find.text('Sessions récentes'), findsOneWidget);
    expect(find.text('Favoris'), findsOneWidget);
    expect(find.text('Réseau'), findsOneWidget);
    expect(find.byTooltip('Sessions récentes'), findsNothing);
    final tab = tester.getRect(find.byType(KomiPeerTab).first);
    final underline =
        tester.getRect(find.byKey(const Key('komi-peer-tab-underline')));
    expect(underline.width, closeTo(tab.width, 0.5));
    expect(underline.height, 2);
    expect(underline.bottom, closeTo(tab.bottom, 0.5));
    final clip = tester.widget<ClipRRect>(find
        .descendant(
          of: find.byType(KomiPeerTab).first,
          matching: find.byType(ClipRRect),
        )
        .first);
    expect(clip.borderRadius, BorderRadius.circular(6));
  });

  testWidgets('carte de poste : hauteur, identifiant et menu points',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: const Scaffold(
        body: Center(
          child: SizedBox(
            width: 180,
            height: kKomiPeerCardHeight,
            child: KomiPeerCardFace(
              icon: Icon(Icons.computer, size: kKomiPeerCardIconSize),
              name: 'Poste atelier',
              idText: '123 456 789',
              online: true,
              onlineTooltip: 'En ligne',
              trailing: KomiPeerCardDots(),
            ),
          ),
        ),
      ),
    ));

    expect(tester.getSize(find.byType(KomiPeerCardFace)).height,
        kKomiPeerCardHeight);
    expect(find.text('Poste atelier'), findsOneWidget);
    expect(find.text('123 456 789'), findsOneWidget);
    expect(find.text('•••'), findsOneWidget);
    expect(find.byTooltip('En ligne'), findsOneWidget);
  });

  testWidgets(
      'la vignette intégrée remplit la largeur et centre le nom',
      (tester) async {
    const darkDevice = Color(0xFF1C4135);

    Future<void> pumpCard(double cardWidth) {
      return tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: cardWidth,
              height: kKomiPeerCardHeight,
              child: Container(
                foregroundDecoration: BoxDecoration(
                  border: Border.all(color: Colors.transparent, width: 2),
                  borderRadius: BorderRadius.circular(kKomiPeerCardRadius),
                ),
                child: const KomiPeerCardFace(
                  icon: Icon(
                    Icons.computer,
                    key: Key('komi-peer-card-icon'),
                    size: kKomiPeerCardIconSize,
                  ),
                  name: 'kj-lab-win2',
                  idText: '295 013 346',
                  online: true,
                  onlineTooltip: 'En ligne',
                  trailing: KomiPeerCardDots(),
                ),
              ),
            ),
          ),
        ),
      ));
    }

    void expectFullBleedAndCentered(double cardWidth) {
      final card = tester.getRect(find.byType(KomiPeerCardFace));
      final art = tester.getRect(find.byKey(const Key('komi-peer-card-art')));
      final icon = tester.getRect(find.byKey(const Key('komi-peer-card-icon')));
      final name = tester.getRect(find.text('kj-lab-win2'));
      final painted =
          tester.widget<ColoredBox>(find.byKey(const Key('komi-peer-card-art')));
      expect(painted.color, darkDevice);
      expect(card.width, closeTo(cardWidth, 0.5));
      expect(art.left, closeTo(card.left, 0.5));
      expect(art.right, closeTo(card.right, 0.5));
      expect(art.width, closeTo(card.width, 0.5));
      expect(art.top, closeTo(card.top, 0.5));
      expect(art.bottom, closeTo(card.bottom - kKomiPeerCardFootHeight, 0.5));
      expect(art.width, greaterThan(cardWidth * 0.95));
      expect(icon.center.dx, closeTo(art.center.dx, 1));
      expect(name.center.dx, closeTo(art.center.dx, 1));
      final blockTop = icon.top < name.top ? icon.top : name.top;
      final blockBottom = icon.bottom > name.bottom ? icon.bottom : name.bottom;
      expect((blockTop + blockBottom) / 2, closeTo(art.center.dy, 2));
    }

    await pumpCard(236);
    expectFullBleedAndCentered(236);
    await pumpCard(340);
    expectFullBleedAndCentered(340);
  });

  testWidgets(
      'onglets, indication et carte alignés sur le bord de la connexion',
      (tester) async {
    const hint = 'Double-cliquez sur un poste pour vous connecter';
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.only(left: kKomiPaneInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.only(right: kKomiPaneInset),
                child: KomiConnectCard(
                  title: 'Contrôler un bureau à distance',
                  helpTooltip: 'Aide',
                  input: SizedBox(height: 20),
                  connectButton: SizedBox(width: 40, height: 46),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: kKomiPaneInset),
                child: KomiPeerTabStrip(
                  showLabels: true,
                  tabs: [
                    KomiPeerTabSpec(Icons.schedule, 'Sessions récentes'),
                    KomiPeerTabSpec(Icons.star_border, 'Favoris'),
                    KomiPeerTabSpec(Icons.explore_outlined, 'Réseau'),
                  ],
                  selectedIndex: 0,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: kKomiPaneInset),
                child: KomiPeerHint(
                  text: hint,
                  color: Color(0xFFA7ADB7),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: kKomiPaneInset),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 180,
                    height: kKomiPeerCardHeight,
                    child: KomiPeerCardFace(
                      icon: Icon(Icons.computer, size: kKomiPeerCardIconSize),
                      name: 'PC Bureau',
                      idText: '123 456 701',
                      online: true,
                      onlineTooltip: 'En ligne',
                      trailing: KomiPeerCardDots(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ));

    final connect = tester.getRect(find.byKey(const Key('komi-connect-card')));
    final tabs = tester.getRect(find.byType(KomiPeerTabStrip));
    final hintBox = tester.getRect(find.byKey(const Key('komi-peer-hint')));
    final cursor =
        tester.getRect(find.byKey(const Key('komi-peer-hint-cursor')));
    final text = tester.getRect(find.text(hint));
    final card = tester.getRect(find.byType(KomiPeerCardFace));
    expect(tabs.left, closeTo(connect.left, 0.5));
    expect(hintBox.left, closeTo(connect.left, 0.5));
    expect(card.left, closeTo(connect.left, 0.5));
    expect(cursor.left, closeTo(connect.left, 0.5));
    expect(hintBox.height, kKomiPeerHintHeight);
    expect(hintBox.top, closeTo(tabs.bottom, 0.5));
    expect(card.top, closeTo(hintBox.bottom, 0.5));
    expect(cursor.right, lessThan(text.left));
    expect(text.left - cursor.right, closeTo(kKomiPeerHintGap, 1));
    expect(hint.contains('!'), isFalse);
    expect(hint.contains('\u2014'), isFalse);
  });
}

Container _topBadge(WidgetTester tester) {
  return tester.widget<Container>(
    find.descendant(
      of: find.byKey(const Key('komi-top-version')),
      matching: find.byType(Container),
    ),
  );
}
