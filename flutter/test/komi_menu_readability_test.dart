import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart' show MyTheme;
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/common/komi_peer_view_menu.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_hbb/desktop/widgets/komi_top_bar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('libellés français des vues et icône de disposition active', () {
    final fr = File('../src/lang/fr.rs').readAsStringSync();
    expect(fr.contains('("Big tiles", "Grandes mosaïques")'), isTrue);
    expect(fr.contains('("Small tiles", "Petites mosaïques")'), isTrue);
    expect(fr.contains('("List", "Liste")'), isTrue);
    final peers =
        File('lib/common/widgets/peer_tab_page.dart').readAsStringSync();
    expect(peers.contains('komiPeerViewMenuEntries'), isTrue);
    expect(peers.contains("translate('Big tiles')") ||
        peers.contains('translate(_peerViewLabel(type))'), isTrue);
    expect(peers.contains('active: _komiToolChrome()'), isTrue);
    expect(peers.contains('Icons.grid_view_rounded'), isTrue);
    expect(peers.contains('Icons.view_agenda_rounded'), isTrue);
    expect(peers.contains('Icons.view_list_rounded'), isTrue);
  });

  testWidgets('le menu principal survolé est vert avec un texte sombre',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const barText = Color(0xFFECEEF1);
    await tester.pumpWidget(MaterialApp(
      theme: MyTheme.darkTheme,
      home: const Scaffold(
        body: KomiTopBar(
          panel: Color(0xFF1E2126),
          background: Color(0xFF16181C),
          border: Color(0xFF353941),
          text: barText,
          muted: Color(0xFFA7ADB7),
          accent: Color(0xFF4FBB85),
          accentSoft: Color(0xFF223A30),
          tabs: [
            KomiMainTabSpec(
              key: kKomiHomeTabKey,
              label: 'Accueil',
              icon: Icons.home_outlined,
            ),
          ],
          selectedIndex: 0,
          onSelectTab: _ignoreIndex,
          menuActions: [
            KomiMainMenuAction(
              KomiMainMenuAction.relay,
              'Serveur ID/relais',
              Icons.dns_outlined,
            ),
            KomiMainMenuAction(
              KomiMainMenuAction.about,
              'À propos',
              Icons.info_outline,
            ),
          ],
          windowButtons: SizedBox(width: 72, height: 28),
        ),
      ),
    ));

    await tester.tap(find.byKey(const Key('komi-main-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Serveur ID/relais'), findsOneWidget);

    final Icon idle = tester.widget<Icon>(find.byIcon(Icons.dns_outlined));
    expect(idle.color, barText);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Serveur ID/relais')));
    await tester.pumpAndSettle();

    final Element row = tester.element(find.text('Serveur ID/relais'));
    ColoredBox? fill;
    row.visitAncestorElements((ancestor) {
      final widget = ancestor.widget;
      if (widget is ColoredBox && widget.color == KomiMenuHighlight.green) {
        fill = widget;
        return false;
      }
      return true;
    });
    expect(fill, isNotNull);
    expect(
      DefaultTextStyle.of(row).style.color,
      KomiMenuHighlight.onGreen,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.dns_outlined)).color,
      KomiMenuHighlight.onGreen,
    );
    expect(find.byType(KomiToolIcon), findsWidgets);
  });

  for (final ThemeData theme in [MyTheme.darkTheme, MyTheme.lightTheme]) {
    testWidgets(
        'disposition ${theme.brightness.name} : sélection verte et survol teinté',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          body: KomiMenuScope(
            builder: (context) => TextButton(
              onPressed: () {
                showMenu<int>(
                  context: context,
                  position: const RelativeRect.fromLTRB(0, 0, 0, 0),
                  items: komiPeerViewMenuEntries(
                    title: 'Disposition',
                    titleStyle: TextStyle(
                      color: Theme.of(context).textTheme.titleLarge?.color,
                      fontSize: 14,
                    ),
                    choices: [
                      KomiMenuChoice(
                        label: 'Grandes mosaïques',
                        icon: Icons.grid_view_rounded,
                        selected: true,
                        onSelected: () {},
                      ),
                      KomiMenuChoice(
                        label: 'Petites mosaïques',
                        icon: Icons.view_agenda_rounded,
                        selected: false,
                        onSelected: () {},
                      ),
                      const KomiMenuChoice(
                        label: 'Liste',
                        icon: Icons.view_list_rounded,
                        selected: false,
                      ),
                    ],
                  ),
                );
              },
              child: const Text('open-view'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open-view'));
      await tester.pumpAndSettle();
      expect(find.text('Grandes mosaïques'), findsOneWidget);
      expect(find.text('Petites mosaïques'), findsOneWidget);
      expect(find.text('Liste'), findsOneWidget);
      expect(find.byType(Radio<int>), findsNWidgets(3));

      ColoredBox? selectedFill;
      tester.element(find.text('Grandes mosaïques')).visitAncestorElements(
        (ancestor) {
          final widget = ancestor.widget;
          if (widget is ColoredBox && widget.color == KomiMenuHighlight.green) {
            selectedFill = widget;
            return false;
          }
          return true;
        },
      );
      expect(selectedFill, isNotNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.grid_view_rounded)).color,
        KomiMenuHighlight.onGreen,
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(400, 400));
      await mouse.moveTo(tester.getCenter(find.text('Petites mosaïques')));
      await tester.pump();
      final Color hover = KomiMenuHighlight.visibleHover(theme.brightness);
      ColoredBox? hoverFill;
      tester.element(find.text('Petites mosaïques')).visitAncestorElements(
        (ancestor) {
          final widget = ancestor.widget;
          if (widget is ColoredBox && widget.color == hover) {
            hoverFill = widget;
            return false;
          }
          return true;
        },
      );
      expect(hoverFill, isNotNull);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.view_agenda_rounded)).color,
        KomiMenuHighlight.onGreen,
      );
      await mouse.removePointer();
    });
  }
}

void _ignoreIndex(int index) {}
