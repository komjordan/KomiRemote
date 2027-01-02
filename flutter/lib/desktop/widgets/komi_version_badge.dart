import 'package:flutter/material.dart';
import 'package:flutter_hbb/desktop/komi_about_logic.dart';
import 'package:flutter_hbb/desktop/komi_about_palette.dart';

/// Pill used on About: "Version 2.0". Colors follow the theme unless overridden.
class KomiVersionBadge extends StatelessWidget {
  final String version;
  final Color? background;
  final Color? foreground;

  const KomiVersionBadge({
    Key? key,
    required this.version,
    this.background,
    this.foreground,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final palette = KomiAboutPalette.of(Theme.of(context).brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: background ?? palette.badgeBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        komiVersionBadgeLabel(version),
        style: TextStyle(
          color: foreground ?? palette.badgeForeground,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          height: 1.2,
        ),
      ),
    );
  }
}
