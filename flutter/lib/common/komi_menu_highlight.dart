import 'package:flutter/material.dart';

/// Surbrillance commune des menus, listes et onglets.
///
/// La sélection est le vert #4FBB85 avec un texte sombre. Le survol est une
/// teinte plus claire ou plus sombre, jamais le même aplat, pour que les deux
/// états restent distincts. Le texte et les icônes posés sur ces fonds visent
/// un contraste d'au moins 4,5:1.
class KomiMenuHighlight {
  static const Color green = Color(0xFF4FBB85);
  static const Color onGreen = Color(0xFF10261B);
  static const Color selectedHoverGreen = Color(0xFF3FA874);
  static const Color lightHover = Color(0xFFA7DDC2);
  static const Color darkHover = Color(0xFF346651);
  static const Color onDarkHover = Color(0xFFECEEF1);

  /// Teinte de survol plus claire que l'ancien vert sombre, distincte du
  /// vert plein de la sélection. Le texte reste #10261B.
  static const Color visibleHoverLight = Color(0xFFA7DDC2);
  static const Color visibleHoverDark = Color(0xFF5FBF8C);

  static Color visibleHover(Brightness brightness) =>
      brightness == Brightness.dark ? visibleHoverDark : visibleHoverLight;

  final Color selected;
  final Color onSelected;
  final Color selectedHover;
  final Color hover;
  final Color onHover;

  const KomiMenuHighlight._({
    required this.selected,
    required this.onSelected,
    required this.selectedHover,
    required this.hover,
    required this.onHover,
  });

  static const light = KomiMenuHighlight._(
    selected: green,
    onSelected: onGreen,
    selectedHover: selectedHoverGreen,
    hover: lightHover,
    onHover: onGreen,
  );

  static const dark = KomiMenuHighlight._(
    selected: green,
    onSelected: onGreen,
    selectedHover: selectedHoverGreen,
    hover: darkHover,
    onHover: onDarkHover,
  );

  static KomiMenuHighlight of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  /// Rapport de contraste WCAG entre deux couleurs opaques.
  static double contrastRatio(Color a, Color b) {
    final double l1 = a.computeLuminance();
    final double l2 = b.computeLuminance();
    final double lighter = l1 > l2 ? l1 : l2;
    final double darker = l1 > l2 ? l2 : l1;
    return (lighter + 0.05) / (darker + 0.05);
  }

  bool _hot(Set<MaterialState> states) =>
      states.contains(MaterialState.hovered) ||
      states.contains(MaterialState.focused) ||
      states.contains(MaterialState.pressed);

  /// Style des [MenuItemButton]. Le premier plan reste nul au repos pour
  /// laisser le thème fournir la couleur de texte. L'état clavier exact
  /// `{focused}` renvoie une couleur sentinelle : [DropdownMenu] appelle
  /// `withOpacity(0.12)` sur ce premier plan pour peindre la ligne active.
  ButtonStyle menuItemStyle({bool selected = false}) {
    return ButtonStyle(
      backgroundColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.disabled)) return null;
        final bool hot = _hot(states);
        if (selected && hot) return selectedHover;
        if (selected) return this.selected;
        if (hot) return hover;
        return Colors.transparent;
      }),
      foregroundColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.disabled)) return null;
        if (states.length == 1 && states.contains(MaterialState.focused)) {
          return KomiMenuKeyboardColor(
            foreground: selected ? onSelected : onHover,
            fill: selected ? this.selected : hover,
          );
        }
        final bool hot = _hot(states);
        if (selected) return onSelected;
        if (hot) return onHover;
        return null;
      }),
      iconColor: MaterialStateProperty.resolveWith((states) {
        if (states.contains(MaterialState.disabled)) return null;
        if (states.length == 1 && states.contains(MaterialState.focused)) {
          return selected ? onSelected : onHover;
        }
        final bool hot = _hot(states);
        if (selected) return onSelected;
        if (hot) return onHover;
        return null;
      }),
      overlayColor: const MaterialStatePropertyAll<Color>(Colors.transparent),
    );
  }

  static DropdownMenuEntry<T> dropdownEntry<T>({
    required BuildContext context,
    required T value,
    required String label,
    required bool selected,
  }) {
    final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
    return DropdownMenuEntry<T>(
      value: value,
      label: label,
      style: colors.menuItemStyle(selected: selected),
      labelWidget: selected
          ? KomiMenuRow(
              selected: true,
              child: Text(label, overflow: TextOverflow.ellipsis),
            )
          : null,
    );
  }
}

/// [DropdownMenu] remplace le fond de la ligne clavier par
/// `foreground.withOpacity(0.12)`. Cette couleur ignore l'opacité demandée et
/// renvoie le fond voulu. Sa valeur reste la couleur de texte, lisible si le
/// bouton l'utilise vraiment.
class KomiMenuKeyboardColor extends Color {
  final Color fill;

  KomiMenuKeyboardColor({required Color foreground, required this.fill})
      : super(foreground.value);

  @override
  Color withOpacity(double opacity) => fill;
}

/// Indique qu'une ligne de menu représente la valeur courante.
/// Doit envelopper l'entrée, pas seulement son enfant.
class KomiPopupSelection extends InheritedWidget {
  final bool selected;

  const KomiPopupSelection({
    super.key,
    required this.selected,
    required super.child,
  });

  static bool isSelected(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<KomiPopupSelection>()
          ?.selected ??
      false;

  @override
  bool updateShouldNotify(KomiPopupSelection oldWidget) =>
      selected != oldWidget.selected;
}

/// Radius of an open [DropdownButton] menu, same as the other popup menus.
/// The widget can round the route through [DropdownButton.borderRadius]; it
/// cannot paint a themed fill unless [DropdownButton.dropdownColor] is set
/// (otherwise the menu uses [ThemeData.canvasColor], #303030 in the dark theme).
const double kKomiDropdownMenuRadius = 8;

/// Open-menu row. The selection is #4FBB85 / #10261B with its own radius.
/// Pointer hover uses the menu hover fill, which is never the selection fill.
/// Keyboard focus keeps the selection fill so opening the menu does not
/// restyle the current value as a hover.
class KomiDropdownOption extends StatefulWidget {
  final bool selected;
  final Widget child;

  const KomiDropdownOption({
    super.key,
    required this.selected,
    required this.child,
  });

  @override
  State<KomiDropdownOption> createState() => _KomiDropdownOptionState();
}

class _KomiDropdownOptionState extends State<KomiDropdownOption> {
  bool _hovered = false;
  bool _focused = false;
  FocusNode? _focus;

  void _onFocus() {
    final bool focused = _focus?.hasFocus ?? false;
    if (!mounted || focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final FocusNode? next = Focus.maybeOf(context);
    if (next == _focus) return;
    _focus?.removeListener(_onFocus);
    _focus = next;
    _focused = _focus?.hasFocus ?? false;
    _focus?.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus?.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
    final bool hot = _hovered || _focused;
    final Color? foreground;
    final Color? fill;
    if (widget.selected) {
      foreground = colors.onSelected;
      fill = _hovered ? colors.selectedHover : colors.selected;
    } else if (hot) {
      foreground = colors.onHover;
      fill = colors.hover;
    } else {
      foreground = null;
      fill = null;
    }
    Widget child = widget.child;
    if (foreground != null) {
      child = DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: child,
        ),
      );
    }
    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill ?? const Color(0x00000000),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              // The menu's 16px padding is offset by its 16px margin, so the
              // row lines up with the closed button. That button still uses
              // marginOnly(left: 15); this left inset keeps the same place.
              // The right inset keeps the label out of the rounded corner.
              padding: const EdgeInsets.only(left: 15, right: 12),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Ligne de menu ou de liste. Le fond opaque de la sélection couvre l'encre
/// du parent. Sans [paintBackground], seul le texte change au survol : utile
/// pour le bouton fermé d'une liste déroulante.
class KomiMenuRow extends StatefulWidget {
  final bool selected;
  final bool paintBackground;
  final Widget child;

  const KomiMenuRow({
    super.key,
    required this.selected,
    this.paintBackground = true,
    required this.child,
  });

  @override
  State<KomiMenuRow> createState() => _KomiMenuRowState();
}

class _KomiMenuRowState extends State<KomiMenuRow> {
  bool _hovered = false;
  bool _focused = false;
  FocusNode? _focus;

  void _onFocus() {
    final bool focused = _focus?.hasFocus ?? false;
    if (!mounted || focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final FocusNode? next = Focus.maybeOf(context);
    if (next == _focus) return;
    _focus?.removeListener(_onFocus);
    _focus = next;
    _focused = _focus?.hasFocus ?? false;
    _focus?.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus?.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
    final bool hot = _hovered || _focused;
    Color? foreground;
    Color? fill;
    if (widget.selected) {
      foreground = colors.onSelected;
      // Le focus clavier garde le vert plein. Seul le pointeur assombrit.
      fill = _hovered ? colors.selectedHover : colors.selected;
    } else if (hot && widget.paintBackground) {
      // Même vert #4FBB85 et même texte #10261B que la sélection. Le survol
      // des listes déroulantes standard restait sinon trop sombre.
      foreground = colors.onSelected;
      fill = colors.selected;
    } else if (hot) {
      foreground = colors.onHover;
    }
    Widget child = widget.child;
    if (foreground != null) {
      child = DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: child,
        ),
      );
    }
    // Align s'étend si la largeur est bornée et se resserre pendant la mesure
    // intrinsèque du menu. Le fond couvre alors toute la ligne.
    child = ColoredBox(
      color: widget.paintBackground && fill != null
          ? fill
          : const Color(0x00000000),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: child,
      ),
    );
    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: child,
    );
  }
}

/// Ligne de menu dont le fond couvre toute la largeur disponible.
///
/// [strongHover] peint le survol en #4FBB85, comme la sélection. Sinon le
/// survol reste une teinte verte visible, avec le même texte #10261B.
class KomiMenuLine extends StatefulWidget {
  final bool selected;
  final bool strongHover;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final Widget Function(BuildContext context, Color? foreground) builder;

  const KomiMenuLine({
    super.key,
    required this.builder,
    this.selected = false,
    this.strongHover = true,
    this.minHeight = kMinInteractiveDimension,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  State<KomiMenuLine> createState() => _KomiMenuLineState();
}

class _KomiMenuLineState extends State<KomiMenuLine> {
  bool _hovered = false;
  bool _focused = false;
  FocusNode? _focus;

  void _onFocus() {
    final bool focused = _focus?.hasFocus ?? false;
    if (!mounted || focused == _focused) return;
    setState(() => _focused = focused);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final FocusNode? next = Focus.maybeOf(context);
    if (next == _focus) return;
    _focus?.removeListener(_onFocus);
    _focus = next;
    _focused = _focus?.hasFocus ?? false;
    _focus?.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus?.removeListener(_onFocus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
    final bool hot = _hovered || _focused;
    final Color? foreground;
    final Color? fill;
    if (widget.selected) {
      foreground = colors.onSelected;
      fill = _hovered ? colors.selectedHover : colors.selected;
    } else if (hot) {
      foreground = colors.onSelected;
      fill = widget.strongHover
          ? colors.selected
          : KomiMenuHighlight.visibleHover(Theme.of(context).brightness);
    } else {
      foreground = null;
      fill = null;
    }
    Widget child = widget.builder(context, foreground);
    if (foreground != null) {
      child = DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: child,
        ),
      );
    }
    child = ColoredBox(
      color: fill ?? const Color(0x00000000),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: widget.padding,
          child: SizedBox(
            height: widget.minHeight,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: child,
            ),
          ),
        ),
      ),
    );
    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: child,
    );
  }
}

/// Thème sans encre de survol. Le menu standard capture ce thème et laisse
/// [KomiMenuLine] peindre le vert.
ThemeData komiMenuInkTheme(ThemeData theme) => theme.copyWith(
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
    );

/// Fournit un contexte dont [showMenu] et [PopupMenuButton] capturent
/// [komiMenuInkTheme].
class KomiMenuScope extends StatelessWidget {
  final Widget Function(BuildContext context) builder;

  const KomiMenuScope({super.key, required this.builder});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: komiMenuInkTheme(Theme.of(context)),
      child: Builder(builder: builder),
    );
  }
}

/// Fond de ligne pour les listes. [tinted] garde le survol au repos, par
/// exemple une imprimante nommée alors que le mode n'est pas actif.
class KomiHighlightBox extends StatefulWidget {
  final bool selected;
  final bool tinted;
  final Color? idleColor;
  final BorderRadius? radius;
  final BoxBorder? border;
  final Widget Function(BuildContext context, Color? foreground) builder;

  const KomiHighlightBox({
    super.key,
    required this.selected,
    required this.builder,
    this.tinted = false,
    this.idleColor,
    this.radius,
    this.border,
  });

  @override
  State<KomiHighlightBox> createState() => _KomiHighlightBoxState();
}

class _KomiHighlightBoxState extends State<KomiHighlightBox> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final KomiMenuHighlight colors = KomiMenuHighlight.of(context);
    final Color? background;
    final Color? foreground;
    if (widget.selected) {
      background = _hover ? colors.selectedHover : colors.selected;
      foreground = colors.onSelected;
    } else if (_hover || widget.tinted) {
      background = colors.hover;
      foreground = colors.onHover;
    } else {
      background = widget.idleColor;
      foreground = null;
    }
    Widget child = widget.builder(context, foreground);
    if (foreground != null) {
      child = DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: IconTheme.merge(
          data: IconThemeData(color: foreground),
          child: child,
        ),
      );
    }
    return MouseRegion(
      onEnter: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: widget.radius,
          border: widget.border,
        ),
        child: child,
      ),
    );
  }
}
