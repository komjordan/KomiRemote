import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/common.dart' show MyTheme;
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/desktop/widgets/popup_menu.dart';
import 'package:get/get.dart';

import 'request_approval_menu_test.dart' as menu;

Color _menuHover(ThemeData theme) => theme.brightness == Brightness.light
    ? KomiMenuHighlight.green
    : KomiMenuHighlight.green;

Finder _outerTrigger(String label) => find
    .ancestor(of: find.text(label), matching: find.byType(TextButton))
    .at(1);

Color _triggerFill(WidgetTester tester, String label) {
  final shape = find
      .descendant(
          of: _outerTrigger(label), matching: find.byType(PhysicalShape))
      .first;
  return tester.widget<PhysicalShape>(shape).color;
}

Color _triggerText(WidgetTester tester, String label) =>
    DefaultTextStyle.of(tester.element(find.text(label))).style.color!;

Color _triggerIcon(WidgetTester tester, String label) {
  final icon = find.descendant(
    of: _outerTrigger(label),
    matching: find.byIcon(Icons.keyboard_arrow_right),
  );
  return IconTheme.of(tester.element(icon)).color!;
}

void _expectTriggerColors(
  WidgetTester tester,
  String label,
  Color fill,
  Color foreground, {
  required String reason,
}) {
  expect(_triggerFill(tester, label), fill, reason: reason);
  expect(_triggerText(tester, label), foreground, reason: reason);
  expect(_triggerIcon(tester, label), foreground, reason: reason);
}

void main() {
  testWidgets('submenu ink matches the effective fill in both themes',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final theme in [MyTheme.lightTheme, MyTheme.darkTheme]) {
      final reason = theme.brightness.name;
      await menu.openMenu(
        tester,
        [],
        theme: theme,
        includeRename: false,
        extraEntries: [
          MenuEntrySubMenu<String>(
            text: 'Hidden',
            enabled: false.obs,
            entries: [
              MenuEntryButton<String>(
                childBuilder: (_) => const Text('Secret'),
                proc: () {},
              ),
            ],
          ),
        ],
      );
      _expectTriggerColors(
        tester,
        'Hidden',
        Colors.transparent,
        Colors.grey,
        reason: '$reason disabled',
      );

      var focused = false;
      for (var i = 0; i < 40; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        if (_triggerFill(tester, 'Request approval') ==
            KomiMenuHighlight.green) {
          focused = true;
          break;
        }
      }
      expect(focused, isTrue, reason: '$reason keyboard focus');
      _expectTriggerColors(
        tester,
        'Request approval',
        KomiMenuHighlight.green,
        KomiMenuHighlight.onGreen,
        reason: '$reason keyboard focus',
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(2, 2));
      final row = tester.getRect(_outerTrigger('Request approval'));
      await mouse.moveTo(row.center);
      await tester.pump();
      _expectTriggerColors(
        tester,
        'Request approval',
        KomiMenuHighlight.green,
        KomiMenuHighlight.onGreen,
        reason: '$reason pointer',
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Terminal'), findsOneWidget, reason: reason);
      await mouse.moveTo(Offset(2, row.center.dy));
      await tester.pump();
      final colors =
          KomiMenuHighlight.of(tester.element(find.text('Request approval')));
      _expectTriggerColors(
        tester,
        'Request approval',
        colors.hover,
        colors.onHover,
        reason: '$reason open submenu',
      );
      expect(find.text('Terminal'), findsOneWidget, reason: reason);
      await tester.tap(find.text('Hidden'));
      await tester.pumpAndSettle();
      expect(find.text('Secret'), findsNothing, reason: reason);
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      await mouse.removePointer();
    }
  });

  testWidgets('submenu highlight stays steady while opening', (tester) async {
    for (final theme in [MyTheme.lightTheme, MyTheme.darkTheme]) {
      await menu.openMenu(tester, [], theme: theme);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(menu.approvalRow));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 199));
      for (final milliseconds in [1, 16, 50]) {
        await tester.pump(Duration(milliseconds: milliseconds));
        final background = tester.widget<PhysicalShape>(find
            .descendant(
                of: menu.approvalRow, matching: find.byType(PhysicalShape))
            .first);
        expect(background.color, _menuHover(theme));
        final innerButton = find
            .ancestor(
                of: find.text('Request approval'),
                matching: find.byType(TextButton))
            .first;
        final ink = Material.of(tester.element(innerButton)) as RenderObject;
        expect(ink, isNot(paints..rect(color: Colors.black.withOpacity(0.08))));
      }
      expect(find.text('Terminal'), findsOneWidget);
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      await mouse.removePointer();
    }
  });

  testWidgets('menu hover paints one full row and keeps its action',
      (tester) async {
    for (final theme in [MyTheme.lightTheme, MyTheme.darkTheme]) {
      final actions = <String>[];
      await menu.openMenu(tester, actions, theme: theme);
      final text = find.text('Connect');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(text));
      await tester.pumpAndSettle();
      final innerButton =
          find.ancestor(of: text, matching: find.byType(TextButton)).first;
      final rowInk = Material.of(tester.element(innerButton)) as RenderObject;
      expect(rowInk, paints..rect(color: _menuHover(theme)));
      expect(
        DefaultTextStyle.of(tester.element(text)).style.color,
        KomiMenuHighlight.onGreen,
      );
      final innerInk = Material.of(tester.element(text)) as RenderObject;
      expect(innerInk, paints..rect(color: Colors.transparent));
      await tester.tap(text);
      await tester.pumpAndSettle();
      expect(actions, ['Connect']);
      expect(find.text('Request approval'), findsNothing);
      await mouse.removePointer();
    }
  });

  testWidgets('menu actions have one Tab stop and RDP edit stays independent',
      (tester) async {
    for (final theme in [MyTheme.lightTheme, MyTheme.darkTheme]) {
      for (final action in ['Rename', 'RDP', 'Edit RDP']) {
        final actions = <String>[];
        await menu.openMenu(tester, actions, theme: theme);
        final text = find.text(action == 'Edit RDP' ? 'RDP' : action);
        final button =
            find.ancestor(of: text, matching: find.byType(TextButton)).first;
        final outerFocus = Focus.of(tester.element(button));
        for (var i = 0; i < 30 && !outerFocus.hasFocus; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(Focus.of(tester.element(text)).hasPrimaryFocus, isTrue);
        await tester.pumpAndSettle();
        final ink = Material.of(tester.element(button)) as RenderObject;
        expect(ink, paints..rect(color: _menuHover(theme)));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        if (action == 'Rename') {
          expect(outerFocus.hasFocus, isFalse);
        } else {
          expect(
              Focus.of(tester.element(find.byIcon(Icons.edit))).hasPrimaryFocus,
              isTrue);
        }
        if (action != 'Edit RDP') {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pump();
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(actions, [action]);
        expect(find.text('Request approval'), findsNothing);
      }
    }
  });

  testWidgets('parent actions remain clickable while the submenu is open',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final delay in [Duration.zero, const Duration(milliseconds: 100)]) {
      for (final action in ['Connect', 'Edit RDP', 'Keep session']) {
        final actions = <String>[];
        await menu.openMenu(tester, actions, extraEntries: [
          MenuEntrySwitchSync<String>(
            switchType: SwitchType.scheckbox,
            text: 'Keep session',
            currentValue: false,
            setter: (value) async => actions.add('keep:$value'),
          ),
        ]);
        await tester.tap(find.text('Request approval'));
        await tester.pumpAndSettle();
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(2, 2));
        final target = action == 'Edit RDP'
            ? find.byIcon(Icons.edit)
            : find.text(action).first;
        final position = tester.getCenter(target);
        await mouse.moveTo(position);
        if (delay != Duration.zero) await tester.pump(delay);
        await mouse.down(position);
        await mouse.up();
        await tester.pumpAndSettle();
        expect(actions, [action == 'Keep session' ? 'keep:true' : action]);
        expect(find.text('Terminal'), findsNothing);
        expect(find.text('Request approval'),
            action == 'Keep session' ? findsOneWidget : findsNothing);
        if (action == 'Keep session') {
          await tester.tap(find.text('Rename'));
          await tester.pumpAndSettle();
        }
        await mouse.removePointer();
      }
    }
  });

  testWidgets('parent hover and dialog action work during the close delay',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final actions = <String>[];
    await menu.openMenu(tester, actions, extraEntries: [
      MenuEntryButton<String>(
        childBuilder: (style) => Text('Open dialog', style: style),
        dismissOnClicked: true,
        proc: () {
          actions.add('dialog');
          showDialog<void>(
            context: tester.element(find.text('Open menu')),
            builder: (_) =>
                const AlertDialog(content: Text('Dialog stays open')),
          );
        },
      ),
    ]);
    await tester.tap(find.text('Request approval'));
    await tester.pumpAndSettle();
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(2, 2));
    addTearDown(mouse.removePointer);
    final target = find.text('Open dialog');
    await mouse.moveTo(tester.getCenter(target));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final button =
        find.ancestor(of: target, matching: find.byType(TextButton)).first;
    final context = tester.element(button);
    expect(Material.of(context) as RenderObject,
        paints..rect(color: KomiMenuHighlight.green));
    await tester.tap(target);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(actions, ['dialog']);
    expect(find.text('Request approval'), findsNothing);
    expect(find.text('Terminal'), findsNothing);
    expect(find.text('Dialog stays open'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Open menu'), findsOneWidget);
  });

  testWidgets('Enter on the first switch row focus toggles the option',
      (tester) async {
    for (final switchType in SwitchType.values) {
      for (final dismiss in [false, true]) {
        final actions = <String>[];
        await menu.openMenu(tester, actions, extraEntries: [
          MenuEntrySwitchSync<String>(
            switchType: switchType,
            text: 'Keep session',
            currentValue: false,
            setter: (value) async => actions.add('keep:$value'),
            dismissOnClicked: dismiss,
          ),
        ]);
        final text = find.text('Keep session');
        final button =
            find.ancestor(of: text, matching: find.byType(TextButton)).first;
        final rowFocus = Focus.of(tester.element(button));
        for (var i = 0; i < 30 && !rowFocus.hasFocus; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
        }
        expect(rowFocus.hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(actions, ['keep:true']);
        expect(text, dismiss ? findsNothing : findsOneWidget);
        if (!dismiss) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          expect(actions, ['keep:true', 'keep:false']);
          expect(text, findsOneWidget);
          await tester.tap(find.text('Rename'));
          await tester.pumpAndSettle();
        }
      }
    }
  });

  for (final submenu in [false, true]) {
    final name = submenu ? 'radio submenu' : 'radio menu';
    testWidgets('Enter on the first $name row focus selects the option',
        (tester) async {
      var selected = 'one';
      final changes = <String>[];
      List<MenuEntryRadioOption> options() => [
            MenuEntryRadioOption(text: 'First option', value: 'one'),
            MenuEntryRadioOption(text: 'Second option', value: 'two'),
          ];
      Future<String> current() async => selected;
      Future<void> select(String oldValue, String value) async {
        selected = value;
        changes.add(value);
      }

      await menu.openMenu(tester, [], extraEntries: [
        if (submenu)
          MenuEntrySubRadios<String>(
            text: 'Radio options',
            optionsGetter: options,
            curOptionGetter: current,
            optionSetter: select,
          )
        else
          MenuEntryRadios<String>(
            text: 'Radio options',
            optionsGetter: options,
            curOptionGetter: current,
            optionSetter: select,
          ),
      ]);
      if (submenu) {
        await tester.tap(find.text('Radio options'));
        await tester.pumpAndSettle();
      }
      final text = find.text('Second option');
      final buttons =
          find.ancestor(of: text, matching: find.byType(TextButton));
      final rowFocus = Focus.of(tester.element(buttons.first));
      for (var i = 0; i < 30 && !rowFocus.hasFocus; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(rowFocus.hasFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(changes, ['two']);
      expect(
          find.descendant(of: buttons.last, matching: find.byIcon(Icons.check)),
          findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      if (submenu) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets('checkbox and row toggle once without closing the menu',
      (tester) async {
    for (final checkbox in [false, true]) {
      final actions = <String>[];
      await menu.openMenu(tester, actions, extraEntries: [
        MenuEntrySwitchSync<String>(
          switchType: SwitchType.scheckbox,
          text: 'Keep session',
          currentValue: false,
          setter: (value) async => actions.add('keep:$value'),
        ),
      ]);
      await tester
          .tap(checkbox ? find.byType(Checkbox) : find.text('Keep session'));
      await tester.pumpAndSettle();
      expect(actions, ['keep:true']);
      expect(find.text('Keep session'), findsOneWidget);
      expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
    }
  });
}
