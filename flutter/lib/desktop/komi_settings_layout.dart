import 'package:flutter/material.dart';

/// Cap for a settings or about card on a wide desktop window.
/// A 1400 px window leaves about 1200 px beside the tab rail. 880 px
/// keeps lines readable and still uses most of that width.
const double kKomiSettingsCardMaxWidth = 880;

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

class KomiSettingsCardSlot extends StatelessWidget {
  final Widget child;

  const KomiSettingsCardSlot({Key? key, required this.child}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: komiSettingsCardWidth(constraints.maxWidth),
            child: child,
          ),
        );
      },
    );
  }
}
