import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hbb/common/komi_menu_highlight.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';
import 'package:flutter_hbb/desktop/komi_tool_icon.dart';

/// About card cap from the validated mockup.
const double kKomiAboutCardMaxWidth = 980;

/// Same corner radius as the About card.
const double kKomiSettingsCardRadius = 14;

/// Settings cards use the palette card in the dark theme. The light fill is
/// the About card, so both themes share one border and one radius.
const Color kKomiSettingsCardDark = Color(0xFF25282E);

Color komiSettingsCardFill(Brightness brightness) =>
    brightness == Brightness.dark
        ? kKomiSettingsCardDark
        : KomiAboutPalette.light.card;

/// « Modifier le nom ».
///
/// [connectStatus] stays 0 while the rendezvous latency is still unknown:
/// the ONLINE map is empty at startup, and it is forced back to 0 after two
/// register timeouts (MAX_FAILS1). That is not a confirmed outage. Treating 0
/// as offline disabled the button. The dark theme then painted
/// `disabledBackgroundColor` (white at 10%) over the card, which composites to
/// #3B3E43 on #25282E. The security page showed that gray while it was still
/// connecting, then green once a later poll reported a positive latency.
/// Status -1 is the real outage (four timeouts, or the IPC connection
/// dropped). The security lock disables the button too.
bool komiChangeIdEnabled({required bool locked, required int connectStatus}) {
  if (locked) return false;
  return connectStatus >= 0;
}

/// Rounded settings panel. Replaces the Material card (radius 4, no border).
class KomiSettingsSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;

  const KomiSettingsSurface({
    Key? key,
    required this.child,
    this.margin = const EdgeInsets.only(top: 12),
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final palette = KomiAboutPalette.of(brightness);
    return Container(
      key: const Key('komi-settings-surface'),
      margin: margin,
      decoration: BoxDecoration(
        color: komiSettingsCardFill(brightness),
        borderRadius: BorderRadius.circular(kKomiSettingsCardRadius),
        border: Border.all(color: palette.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// Single-column cap for the other settings pages. Same as About so a wide
/// window stays readable and still uses the space beside the tab rail.
const double kKomiSettingsCardMaxWidth = kKomiAboutCardMaxWidth;

/// Two columns only once each column stays readable.
const double kKomiSettingsTwoColumnMinWidth = 1280;
const double kKomiSettingsColumnMaxWidth = 680;
const double kKomiSettingsColumnGap = 16;
const double kKomiSettingsColumnMinWidth = 460;

/// [contentWidth] is the width available to the card, tab rail excluded.
/// Large windows stop at [kKomiSettingsCardMaxWidth]. Smaller windows
/// use the space they actually have.
double komiSettingsCardWidth(double contentWidth) {
  if (!contentWidth.isFinite || contentWidth <= 0) {
    return kKomiSettingsCardMaxWidth;
  }
  if (contentWidth < kKomiSettingsCardMaxWidth) return contentWidth;
  return kKomiSettingsCardMaxWidth;
}

double komiSettingsPageInset(double width) {
  if (!width.isFinite || width < 520) return 12;
  if (width < 900) return 20;
  return 28;
}

int komiSettingsColumnCount(double contentWidth, int itemCount) {
  if (itemCount < 2) return 1;
  if (!contentWidth.isFinite || contentWidth < kKomiSettingsTwoColumnMinWidth) {
    return 1;
  }
  if (komiSettingsColumnWidth(contentWidth, 2) < kKomiSettingsColumnMinWidth) {
    return 1;
  }
  return 2;
}

double komiSettingsColumnWidth(double contentWidth, int columns) {
  if (columns <= 1) return komiSettingsCardWidth(contentWidth);
  final gaps = kKomiSettingsColumnGap * (columns - 1);
  final available = contentWidth - gaps;
  if (!available.isFinite || available <= 0) {
    return komiSettingsCardWidth(contentWidth);
  }
  final share = available / columns;
  if (share > kKomiSettingsColumnMaxWidth) return kKomiSettingsColumnMaxWidth;
  return share;
}

class KomiSettingsCardSlot extends StatelessWidget {
  final Widget child;

  const KomiSettingsCardSlot({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: komiSettingsCardWidth(constraints.maxWidth),
            child: child,
          ),
        );
      },
    );
  }
}

/// Scrollable settings content. One centered column until the window is wide
/// enough for two readable columns. Empty children take no space.
class KomiSettingsBody extends StatefulWidget {
  final List<Widget> children;
  final Widget? leading;

  const KomiSettingsBody({
    Key? key,
    required this.children,
    this.leading,
  }) : super(key: key);

  @override
  State<KomiSettingsBody> createState() => _KomiSettingsBodyState();
}

class _KomiSettingsBodyState extends State<KomiSettingsBody> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final inset = komiSettingsPageInset(constraints.maxWidth);
        final rawWidth = constraints.maxWidth - inset * 2;
        final content = rawWidth.isFinite && rawWidth > 0 ? rawWidth : 0.0;
        final columns =
            komiSettingsColumnCount(content, widget.children.length);
        final columnWidth = komiSettingsColumnWidth(content, columns);
        return SingleChildScrollView(
          controller: _controller,
          padding: EdgeInsets.fromLTRB(inset, 16, inset, 20),
          child: Align(
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (widget.leading != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: komiSettingsCardWidth(content),
                    ),
                    child: widget.leading!,
                  ),
                KomiSettingsMasonry(
                  columnWidth: columnWidth,
                  gap: kKomiSettingsColumnGap,
                  columns: columns,
                  children: widget.children,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class KomiSettingsMasonry extends MultiChildRenderObjectWidget {
  final double columnWidth;
  final double gap;
  final int columns;

  KomiSettingsMasonry({
    Key? key,
    required this.columnWidth,
    required this.gap,
    required this.columns,
    required List<Widget> children,
  }) : super(key: key, children: children);

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderKomiSettingsMasonry(
      columnWidth: columnWidth,
      gap: gap,
      columns: columns,
    );
  }

  @override
  void updateRenderObject(
      BuildContext context, RenderKomiSettingsMasonry renderObject) {
    renderObject
      ..columnWidth = columnWidth
      ..gap = gap
      ..columns = columns;
  }
}

class KomiSettingsMasonryParentData extends ContainerBoxParentData<RenderBox> {}

class RenderKomiSettingsMasonry extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, KomiSettingsMasonryParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox,
            KomiSettingsMasonryParentData> {
  RenderKomiSettingsMasonry({
    required double columnWidth,
    required double gap,
    required int columns,
  })  : _columnWidth = columnWidth,
        _gap = gap,
        _columns = columns;

  double _columnWidth;
  double _gap;
  int _columns;

  set columnWidth(double value) {
    if (_columnWidth == value) return;
    _columnWidth = value;
    markNeedsLayout();
  }

  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  set columns(int value) {
    if (_columns == value) return;
    _columns = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! KomiSettingsMasonryParentData) {
      child.parentData = KomiSettingsMasonryParentData();
    }
  }

  @override
  void performLayout() {
    final count = _columns < 1 ? 1 : _columns;
    final columnWidth = _columnWidth.isFinite && _columnWidth > 0
        ? _columnWidth
        : constraints.maxWidth;
    final gap = _gap.isFinite && _gap > 0 ? _gap : 0.0;
    final desired =
        count == 1 ? columnWidth : columnWidth * count + gap * (count - 1);
    final maxWidth = constraints.maxWidth;
    final width = !maxWidth.isFinite
        ? desired
        : (desired > maxWidth ? maxWidth : desired);
    final childMaxWidth = count == 1 ? width : columnWidth;
    final heights = List<double>.filled(count, 0);
    final childConstraints = BoxConstraints(
      minWidth: 0,
      maxWidth: childMaxWidth.isFinite ? childMaxWidth : 0,
    );
    var child = firstChild;
    while (child != null) {
      final parentData = child.parentData! as KomiSettingsMasonryParentData;
      child.layout(childConstraints, parentUsesSize: true);
      if (child.size.height >= 1 && child.size.width >= 1) {
        var target = 0;
        for (var i = 1; i < count; i++) {
          if (heights[i] < heights[target]) target = i;
        }
        parentData.offset =
            Offset(target * (columnWidth + gap), heights[target]);
        heights[target] += child.size.height;
      } else {
        parentData.offset = Offset.zero;
      }
      child = parentData.nextSibling;
    }
    var height = 0.0;
    for (final value in heights) {
      if (value > height) height = value;
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }
}

/// Selected settings entry. Same green as the menus: #4FBB85 with #10261B.
/// Hover uses the menu hover fill, never the selection fill.
class KomiSettingsNavTile extends StatefulWidget {
  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const KomiSettingsNavTile({
    Key? key,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  }) : super(key: key);

  @override
  State<KomiSettingsNavTile> createState() => _KomiSettingsNavTileState();
}

class _KomiSettingsNavTileState extends State<KomiSettingsNavTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final colors = KomiMenuHighlight.of(context);
    final Color background;
    final Color? foreground;
    if (widget.selected) {
      background = _hover ? colors.selectedHover : colors.selected;
      foreground = colors.onSelected;
    } else if (_hover) {
      background = colors.hover;
      foreground = colors.onHover;
    } else {
      background = Colors.transparent;
      foreground = null;
    }
    const radius = BorderRadius.all(Radius.circular(8));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: MouseRegion(
        onEnter: (_) {
          if (!_hover) setState(() => _hover = true);
        },
        onExit: (_) {
          if (_hover) setState(() => _hover = false);
        },
        child: Material(
          color: background,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            hoverColor: Colors.transparent,
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: widget.onTap,
            child: SizedBox(
              height: 40,
              child: Padding(
                // The old 3px bar is gone; keep the icon on the same x.
                padding: const EdgeInsets.only(left: 13, right: 8),
                child: Row(
                  children: [
                    KomiToolIcon(
                      icon: widget.icon,
                      size: 20,
                      color: foreground,
                      strong: true,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.label,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontWeight: FontWeight.w400,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
