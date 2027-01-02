import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/common.dart' show MyTheme;
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/desktop/widgets/material_mod_popup_menu.dart'
    as mod_menu;

void main() {
  test('selected and hover fills keep text above 4.5:1', () {
    for (final KomiMenuHighlight colors in [
      KomiMenuHighlight.light,
      KomiMenuHighlight.dark,
    ]) {
      expect(colors.hover, isNot(colors.selected));
      expect(colors.selectedHover, isNot(colors.selected));
      expect(colors.selectedHover, isNot(colors.hover));
      expect(
        KomiMenuHighlight.contrastRatio(colors.selected, colors.onSelected),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        KomiMenuHighlight.contrastRatio(colors.selectedHover, colors.onSelected),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        KomiMenuHighlight.contrastRatio(colors.hover, colors.onHover),
        greaterThanOrEqualTo(4.5),
      );
    }
    expect(KomiMenuHighlight.light.selected, const Color(0xFF4FBB85));
    expect(KomiMenuHighlight.light.onSelected, const Color(0xFF10261B));
    expect(KomiMenuHighlight.dark.onHover, const Color(0xFFECEEF1));
    expect(
      KomiMenuHighlight.contrastRatio(
        KomiMenuHighlight.visibleHoverDark,
        KomiMenuHighlight.onGreen,
      ),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      KomiMenuHighlight.contrastRatio(
        KomiMenuHighlight.visibleHoverLight,
        KomiMenuHighlight.onGreen,
      ),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      KomiMenuHighlight.visibleHoverDark,
      isNot(KomiMenuHighlight.green),
    );
  });

  test('menu style separates rest, hover and the keyboard sentinel', () {
    final ButtonStyle idle = KomiMenuHighlight.light.menuItemStyle();
    expect(idle.foregroundColor!.resolve(<MaterialState>{}), isNull);
    expect(
      idle.backgroundColor!.resolve(<MaterialState>{MaterialState.hovered}),
      KomiMenuHighlight.light.hover,
    );
    expect(
      idle.iconColor!.resolve(<MaterialState>{MaterialState.hovered}),
      KomiMenuHighlight.light.onHover,
    );
    expect(
      idle.overlayColor!.resolve(<MaterialState>{MaterialState.hovered}),
      Colors.transparent,
    );

    final Color? keyboard = idle.foregroundColor!
        .resolve(<MaterialState>{MaterialState.focused});
    expect(keyboard, isA<KomiMenuKeyboardColor>());
    expect(keyboard!.withOpacity(0.12), KomiMenuHighlight.light.hover);
    expect(keyboard.value, KomiMenuHighlight.light.onHover.value);

    final ButtonStyle selected =
        KomiMenuHighlight.dark.menuItemStyle(selected: true);
    expect(
      selected.backgroundColor!.resolve(<MaterialState>{}),
      KomiMenuHighlight.dark.selected,
    );
    expect(
      selected.foregroundColor!.resolve(<MaterialState>{
        MaterialState.hovered,
        MaterialState.focused,
      }),
      KomiMenuHighlight.onGreen,
    );
    final Color? selectedKey = selected.foregroundColor!
        .resolve(<MaterialState>{MaterialState.focused});
    expect(selectedKey!.withOpacity(0.12), KomiMenuHighlight.green);
    expect(selectedKey.value, KomiMenuHighlight.onGreen.value);
    expect(
      selected.backgroundColor!.resolve(<MaterialState>{MaterialState.pressed}),
      KomiMenuHighlight.dark.selectedHover,
    );
  });

  testWidgets('the current popup row paints green with dark text and icons',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: MyTheme.darkTheme,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () {
              mod_menu.showMenu<String>(
                context: context,
                position: const RelativeRect.fromLTRB(0, 0, 0, 0),
                initialValue: 'b',
                items: const [
                  mod_menu.PopupMenuItem<String>(
                    value: 'a',
                    child: Text('Alpha'),
                  ),
                  mod_menu.PopupMenuItem<String>(
                    value: 'b',
                    child: Text('Bravo'),
                  ),
                ],
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final Element selected = tester.element(find.text('Bravo'));
    expect(DefaultTextStyle.of(selected).style.color, KomiMenuHighlight.onGreen);
    expect(IconTheme.of(selected).color, KomiMenuHighlight.onGreen);
    Material? green;
    selected.visitAncestorElements((ancestor) {
      final Widget widget = ancestor.widget;
      if (widget is Material && widget.color == KomiMenuHighlight.green) {
        green = widget;
        return false;
      }
      return true;
    });
    expect(green, isNotNull);

    final Element other = tester.element(find.text('Alpha'));
    expect(
      DefaultTextStyle.of(other).style.color,
      isNot(KomiMenuHighlight.onGreen),
    );
  });
}
