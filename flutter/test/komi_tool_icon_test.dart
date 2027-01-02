import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// Lit une couleur de [KomiPalette] dans le source, sans importer common.dart
/// (ce fichier tire le pont natif, absent de ce worktree).
Color _paletteField(String source, String variant, String field) {
  final marker = 'static const $variant = KomiPalette(';
  final start = source.indexOf(marker);
  expect(start, greaterThanOrEqualTo(0), reason: marker);
  final end = source.indexOf('\n  );', start);
  expect(end, greaterThan(start));
  final block = source.substring(start, end);
  final match =
      RegExp('$field:\\s*Color\\((0x[0-9A-Fa-f]+)\\)').firstMatch(block);
  expect(match, isNotNull, reason: '$variant.$field');
  return Color(int.parse(match!.group(1)!.substring(2), radix: 16));
}

void main() {
  test('les couleurs suivent la palette, au repos et en accent', () {
    final common = File('lib/common.dart').readAsStringSync();
    Color field(String variant, String name) =>
        _paletteField(common, variant, name);

    expect(komiToolRestColor(Brightness.light), field('light', 'muted'));
    expect(komiToolRestColor(Brightness.dark), field('dark', 'muted'));
    expect(komiToolInkColor(Brightness.light), field('light', 'text'));
    expect(komiToolInkColor(Brightness.dark), field('dark', 'text'));
    expect(komiToolAccentColor(Brightness.light), field('light', 'accent'));
    expect(komiToolAccentColor(Brightness.dark), field('dark', 'accent'));
    expect(komiToolCutoutColor(Brightness.light), field('light', 'card'));
    expect(komiToolCutoutColor(Brightness.dark), field('dark', 'card'));

    for (final brightness in Brightness.values) {
      expect(
        komiToolIconColor(brightness, hovered: false, active: false),
        komiToolRestColor(brightness),
      );
      expect(
        komiToolIconColor(brightness,
            hovered: false, active: false, strong: true),
        komiToolInkColor(brightness),
      );
      expect(
        komiToolIconColor(brightness, hovered: true, active: false),
        komiToolAccentColor(brightness),
      );
      expect(
        komiToolIconColor(brightness, hovered: false, active: true),
        komiToolAccentColor(brightness),
      );
      expect(
        komiToolIconColor(brightness,
            hovered: true, active: false, enabled: false),
        isNot(komiToolAccentColor(brightness)),
      );
    }
  });

  testWidgets('une icône au repos, au survol, active ou forcée',
      (tester) async {
    Future<void> pump(Widget child, Brightness brightness) {
      return tester.pumpWidget(MaterialApp(
        themeAnimationDuration: Duration.zero,
        theme: brightness == Brightness.dark
            ? ThemeData.dark()
            : ThemeData.light(),
        home: Scaffold(body: child),
      ));
    }

    await pump(
      const KomiToolIcon(icon: Icons.sort_rounded, size: 18),
      Brightness.light,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.sort_rounded)).color,
      komiToolRestColor(Brightness.light),
    );

    await pump(
      const KomiIconTone(
        hovered: true,
        child: KomiToolIcon(icon: Icons.search_rounded, size: 18),
      ),
      Brightness.dark,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.search_rounded)).color,
      komiToolAccentColor(Brightness.dark),
    );

    await pump(
      const KomiToolIcon(icon: Icons.grid_view_rounded, active: true),
      Brightness.light,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.grid_view_rounded)).color,
      komiToolAccentColor(Brightness.light),
    );

    await pump(
      const KomiIconTone(
        hovered: true,
        child: KomiToolIcon(icon: Icons.delete, color: Colors.red),
      ),
      Brightness.dark,
    );
    expect(
      tester.widget<Icon>(find.byIcon(Icons.delete)).color,
      Colors.red,
    );
  });

  testWidgets('le survol réel passe l\'icône au vert d\'accent',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: KomiHoverTone(
          child: KomiToolIcon(icon: Icons.checklist, size: 18),
        ),
      ),
    ));
    expect(
      tester.widget<Icon>(find.byIcon(Icons.checklist)).color,
      komiToolRestColor(Brightness.light),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(gesture.removePointer);
    await gesture.addPointer(location: const Offset(700, 500));
    await tester.pump();
    await gesture.moveTo(tester.getCenter(find.byIcon(Icons.checklist)));
    await tester.pump();
    expect(
      tester.widget<Icon>(find.byIcon(Icons.checklist)).color,
      komiToolAccentColor(Brightness.light),
    );
  });

  testWidgets('un SVG à remplissage fixe est teinté', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(),
      home: const Scaffold(
        body: KomiMonitorGlyph(label: '2', size: 32),
      ),
    ));
    final svg = tester.widget<SvgPicture>(find.byType(SvgPicture));
    expect(
      svg.colorFilter.toString(),
      komiSvgTint(komiToolInkColor(Brightness.dark)).toString(),
    );
    expect(find.text('2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('les logos système et le bouclier rouge ne sont pas recolorés', () {
    final common = File('lib/common.dart').readAsStringSync();
    final platform = common.substring(
      common.indexOf('Widget getPlatformImage'),
      common.indexOf('class LastWindowPosition'),
    );
    expect(platform.contains('KomiToolIcon'), isFalse);
    expect(platform.contains('komiSvgTint'), isFalse);
    expect(platform.contains("assets/\$platform.svg"), isTrue);

    final model = File('lib/models/model.dart').readAsStringSync();
    final connectionStart = model.indexOf('getConnectionImageText');
    final connection = model.substring(
      connectionStart,
      model.indexOf('clearPermissions', connectionStart),
    );
    expect(connection.contains('KomiToolIcon'), isFalse);
    expect(connection.contains('insecure'), isTrue);

    final peers =
        File('lib/common/widgets/peer_tab_page.dart').readAsStringSync();
    expect(peers.contains('KomiToolIcon'), isTrue);
    expect(peers.contains('assets/checkbox-outline.svg'), isTrue);
    expect(peers.contains('Icons.sort_rounded'), isTrue);
    expect(peers.contains('Icons.search_rounded'), isTrue);
    expect(peers.contains('Icons.grid_view_rounded'), isTrue);
    expect(peers.contains('Icons.delete, color: Colors.red'), isTrue);

    final files =
        File('lib/desktop/pages/file_manager_page.dart').readAsStringSync();
    expect(files.contains("svgAsset: 'assets/search.svg'"), isTrue);
    expect(files.contains("svgAsset: 'assets/trash.svg'"), isTrue);
    expect(files.contains('assets/win.svg'), isFalse);

    final toolbar =
        File('lib/desktop/widgets/remote_toolbar.dart').readAsStringSync();
    expect(toolbar.contains('KomiMonitorGlyph'), isTrue);
    final def = toolbar.indexOf('globalMonitorsWidget(SimpleWrapper');
    final next = toolbar.indexOf('\n  onPressed(', def);
    final body = toolbar.substring(def, next);
    expect(body.contains('Brightness brightness'), isTrue);
    expect(body.contains('Theme.of(context)'), isFalse);
    expect(toolbar.contains("assets/close.svg"), isTrue);
  });

  test('paramètres, panneau, barre et journal passent par le helper', () {
    final settings =
        File('lib/desktop/pages/desktop_setting_page.dart').readAsStringSync();
    final panel =
        File('lib/desktop/widgets/komi_left_panel.dart').readAsStringSync();
    final top = File('lib/desktop/widgets/komi_top_bar.dart').readAsStringSync();
    final log =
        File('lib/desktop/komi_connection_log_view.dart').readAsStringSync();
    final nav =
        File('lib/desktop/komi_settings_layout.dart').readAsStringSync();
    for (final source in [settings, panel, top, log, nav]) {
      expect(source.contains('KomiToolIcon('), isTrue);
    }
    expect(panel.contains("Image.asset(\n          'assets/icon.png'"), isTrue);
    expect(panel.contains('onPressed: _toggleTheme'), isTrue);
    expect(panel.contains('bind.mainUpdateTemporaryPassword()'), isTrue);
    expect(panel.contains('widget.onEditPassword'), isTrue);
    expect(settings.contains('Color.fromARGB(255, 255, 204, 0)'), isTrue);
    expect(settings.contains('showServerSettings('), isTrue);
    expect(settings.contains('changeSocks5Proxy'), isTrue);
    expect(settings.contains('DesktopKeyboardShortcutsPage'), isTrue);
    expect(log.contains('KomiConnectionLogIcon('), isTrue);
    expect(log.contains('palette.incoming'), isTrue);
    expect(log.contains('Icons.south_west'), isTrue);
    expect(log.contains('onTap: onToggle'), isTrue);
  });
}
