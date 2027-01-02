import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart'
    show ComboBox, MyTheme, komiDropdownMenuColor;
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_settings_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('change id stays enabled while the service is still connecting', () {
    expect(
      komiChangeIdEnabled(locked: false, connectStatus: 0),
      isTrue,
    );
    expect(
      komiChangeIdEnabled(locked: false, connectStatus: 1),
      isTrue,
    );
    expect(
      komiChangeIdEnabled(locked: false, connectStatus: -1),
      isFalse,
    );
    expect(
      komiChangeIdEnabled(locked: true, connectStatus: 1),
      isFalse,
    );
    expect(
      komiChangeIdEnabled(locked: true, connectStatus: 0),
      isFalse,
    );
  });

  testWidgets('a connecting change-id button stays green in the dark theme',
      (tester) async {
    Future<Color?> paint(bool enabled) async {
      await tester.pumpWidget(MaterialApp(
        theme: MyTheme.darkTheme,
        home: Scaffold(
          backgroundColor: kKomiSettingsCardDark,
          body: Center(
            child: ElevatedButton(
              onPressed: enabled ? () {} : null,
              child: const Text('Modifier le nom'),
            ),
          ),
        ),
      ));
      // Reusing the button element goes opaque green → translucent white10.
      // Material keeps the previous fill until that elevation animation ends,
      // so a single pump() still reports #4FBB85. The settled color is the
      // one that composites to #3B3E43 on the #25282E card.
      await tester.pumpAndSettle();
      final Material material = tester.widget<Material>(
        find
            .descendant(
              of: find.byType(ElevatedButton),
              matching: find.byType(Material),
            )
            .first,
      );
      return material.color;
    }

    expect(
      await paint(komiChangeIdEnabled(locked: false, connectStatus: 0)),
      const Color(0xFF4FBB85),
    );
    expect(
      await paint(komiChangeIdEnabled(locked: false, connectStatus: -1)),
      Colors.white10,
    );
    expect(
      await paint(komiChangeIdEnabled(locked: true, connectStatus: 1)),
      Colors.white10,
    );
  });

  testWidgets('settings cards use the about radius in both themes',
      (tester) async {
    Future<void> pump(Brightness brightness) async {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(brightness),
        theme: ThemeData(brightness: Brightness.light),
        darkTheme: ThemeData(brightness: Brightness.dark),
        themeMode:
            brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        home: const Scaffold(
          body: KomiSettingsSurface(
            margin: EdgeInsets.zero,
            child: SizedBox(height: 40, child: Text('Général')),
          ),
        ),
      ));
    }

    await pump(Brightness.dark);
    BoxDecoration dark = tester
        .widget<Container>(find.byKey(const Key('komi-settings-surface')))
        .decoration! as BoxDecoration;
    expect(dark.color, kKomiSettingsCardDark);
    expect(dark.borderRadius, BorderRadius.circular(kKomiSettingsCardRadius));
    expect(dark.borderRadius, BorderRadius.circular(14));
    expect(
      (dark.border! as Border).top.color,
      KomiAboutPalette.dark.cardBorder,
    );

    await pump(Brightness.light);
    final BoxDecoration light = tester
        .widget<Container>(find.byKey(const Key('komi-settings-surface')))
        .decoration! as BoxDecoration;
    expect(light.color, KomiAboutPalette.light.card);
    expect(light.color, const Color(0xFFFFFFFF));
    expect(light.borderRadius, BorderRadius.circular(14));
    expect(
      (light.border! as Border).top.color,
      KomiAboutPalette.light.cardBorder,
    );
  });

  testWidgets('nav hover stays distinct from the green selection',
      (tester) async {
    Future<void> pump(Brightness brightness, bool selected) async {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey('$brightness-$selected'),
        theme: ThemeData(brightness: Brightness.light),
        darkTheme: ThemeData(brightness: Brightness.dark),
        themeMode:
            brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        home: Scaffold(
          body: KomiSettingsNavTile(
            selected: selected,
            icon: Icons.link,
            label: 'Réseau',
            onTap: () {},
          ),
        ),
      ));
    }

    Future<Color?> fill() async {
      return tester
          .widget<Material>(
            find.descendant(
              of: find.byType(KomiSettingsNavTile),
              matching: find.byType(Material),
            ),
          )
          .color;
    }

    for (final brightness in [Brightness.dark, Brightness.light]) {
      final colors = brightness == Brightness.dark
          ? KomiMenuHighlight.dark
          : KomiMenuHighlight.light;
      await pump(brightness, true);
      expect(await fill(), colors.selected);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(2, 2));
      await mouse.moveTo(tester.getCenter(find.text('Réseau')));
      await tester.pump();
      expect(await fill(), colors.selectedHover);
      expect(await fill(), isNot(colors.selected));
      expect(await fill(), isNot(colors.hover));
      await mouse.removePointer();

      await pump(brightness, false);
      expect(await fill(), Colors.transparent);
      final hover = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await hover.addPointer(location: const Offset(2, 2));
      await hover.moveTo(tester.getCenter(find.text('Réseau')));
      await tester.pump();
      expect(await fill(), colors.hover);
      expect(await fill(), isNot(colors.selected));
      expect(
        tester.widget<Text>(find.text('Réseau')).style?.color,
        colors.onHover,
      );
      await hover.removePointer();
    }
  });

  testWidgets('an open combo menu uses the theme fill and a rounded selection',
      (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Future<void> open(Brightness brightness) async {
      final ThemeData theme = brightness == Brightness.dark
          ? MyTheme.darkTheme
          : MyTheme.lightTheme;
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(brightness),
        theme: theme,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 280,
              child: ComboBox(
                keys: const ['fr', 'en'],
                values: const ['Français', 'English'],
                initialKey: 'fr',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      final DropdownButton<String> button = tester.widget(
        find.byType(DropdownButton<String>),
      );
      expect(
        button.dropdownColor,
        komiDropdownMenuColor(brightness),
      );
      expect(
        button.borderRadius,
        BorderRadius.circular(kKomiDropdownMenuRadius),
      );
      expect(button.focusColor, isNotNull);
      expect(button.focusColor, isNot(Colors.transparent));
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
    }

    BoxDecoration decorationOf(String label) {
      DecoratedBox? box;
      tester.element(find.text(label).last).visitAncestorElements((ancestor) {
        final widget = ancestor.widget;
        if (widget is DecoratedBox) {
          box = widget;
          return false;
        }
        return true;
      });
      expect(box, isNotNull);
      return box!.decoration as BoxDecoration;
    }

    await open(Brightness.dark);
    expect(komiDropdownMenuColor(Brightness.dark), const Color(0xFF25282E));
    final BoxDecoration selected = decorationOf('Français');
    expect(selected.color, KomiMenuHighlight.green);
    expect(selected.borderRadius, BorderRadius.circular(8));
    expect(
      tester.widget<Text>(find.text('Français').last).style?.color,
      isNull,
    );
    expect(
      DefaultTextStyle.of(tester.element(find.text('Français').last))
          .style
          .color,
      KomiMenuHighlight.onGreen,
    );

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(4, 4));
    await mouse.moveTo(tester.getCenter(find.text('English').last));
    await tester.pump();
    final BoxDecoration hovered = decorationOf('English');
    expect(hovered.color, KomiMenuHighlight.dark.hover);
    expect(hovered.color, isNot(KomiMenuHighlight.green));
    expect(
      DefaultTextStyle.of(tester.element(find.text('English').last))
          .style
          .color,
      KomiMenuHighlight.dark.onHover,
    );
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();

    await open(Brightness.light);
    expect(komiDropdownMenuColor(Brightness.light), const Color(0xFFFFFFFF));
    expect(decorationOf('Français').color, KomiMenuHighlight.green);
    final lightMouse =
        await tester.createGesture(kind: PointerDeviceKind.mouse);
    await lightMouse.addPointer(location: const Offset(4, 4));
    await lightMouse.moveTo(tester.getCenter(find.text('English').last));
    await tester.pump();
    expect(decorationOf('English').color, KomiMenuHighlight.light.hover);
    expect(decorationOf('English').color, isNot(KomiMenuHighlight.green));
    await lightMouse.removePointer();
  });

  test('shared style is available to desktop and mobile', () {
    final shared = File('lib/common/komi_shared_style.dart').readAsStringSync();
    expect(shared, contains('partagé entre le bureau et le mobile'));
    expect(shared, contains('kKomiSettingsCardRadius'));
    expect(shared, contains('kKomiSettingsCardDark'));
    expect(shared, contains('komiSettingsCardFill'));
    expect(shared, contains('class KomiSettingsSurface'));
    expect(shared, contains('komiDropdownMenuColor'));
    expect(shared, contains('KomiMenuHighlight'));
    expect(shared, contains('KomiDropdownOption'));
    expect(shared, contains('kKomiDropdownMenuRadius'));
    expect(shared, contains('Color(0xFFFFFFFF)'));
    expect(shared, contains('Color(0xFF2E3238)'));
    expect(shared, contains('Color(0xFFD9DDE2)'));
    expect(shared, isNot(contains('KomiAboutPalette')));
    expect(shared, isNot(contains('package:flutter_hbb/desktop')));

    final layout =
        File('lib/desktop/komi_settings_layout.dart').readAsStringSync();
    expect(layout, contains("export 'package:flutter_hbb/common/komi_shared_style.dart'"));
    expect(layout, isNot(contains('class KomiSettingsSurface')));
    expect(layout, isNot(contains('KomiAboutPalette')));

    final common = File('lib/common.dart').readAsStringSync();
    expect(common, contains("show komiDropdownMenuColor"));
    expect(common, isNot(contains('Color komiDropdownMenuColor')));
  });

  test('the key field and the settings cards go through the shared widgets',
      () {
    final dialog = File('lib/mobile/widgets/dialog.dart').readAsStringSync();
    expect(dialog, contains("buildField(translate('Key'), keyCtrl, '')"));
    expect(dialog, isNot(contains("buildField('Key'")));

    final fr = File('../src/lang/fr.rs').readAsStringSync();
    final en = File('../src/lang/en.rs').readAsStringSync();
    expect(fr, contains('("Key", "Clé")'));
    expect(en, contains('("Key", "Key")'));

    final settings =
        File('lib/desktop/pages/desktop_setting_page.dart').readAsStringSync();
    expect(settings, contains('KomiSettingsSurface('));
    expect(settings, contains('komiChangeIdEnabled('));
    expect(settings, isNot(contains('model.connectStatus > 0')));

    final combo = File('lib/common.dart').readAsStringSync();
    expect(combo, contains('KomiDropdownOption('));
    expect(combo, contains('dropdownColor:'));
    expect(combo, contains('borderRadius: menuRadius'));
  });
}
