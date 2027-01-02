import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:window_size/window_size.dart' as window_size;

// Default control pill from src/komi_pills.rs, in logical pixels.
// margin 12, row = pad 4 + button 32 + pad 4, expanded width 196.
const double kKomiPillMargin = 12;
const double kKomiPillRow = 40;
const double kKomiPillExpandedWidth = 196;
const double kKomiPillGap = 8;

/// Top-center band occupied by one expanded control pill.
Rect komiControlPillRect(Rect workArea, double scale) {
  final width = kKomiPillExpandedWidth * scale;
  final height = kKomiPillRow * scale;
  final left = workArea.left + (workArea.width - width) / 2;
  final top = workArea.top + kKomiPillMargin * scale;
  return Rect.fromLTWH(left, top, width, height);
}

/// CM window at the top-right of [workArea], dropped below the control pill
/// when that default placement would cover the pill. Coordinates are physical
/// pixels, same space as [workArea].
Rect windowsCmWindowRect({
  required Size logicalSize,
  required double scale,
  required Rect workArea,
}) {
  final width = logicalSize.width * scale;
  final height = logicalSize.height * scale;
  final left = workArea.right - width;
  var top = workArea.top;
  final pill = komiControlPillRect(workArea, scale);
  if (Rect.fromLTWH(left, top, width, height).overlaps(pill)) {
    top = pill.bottom + kKomiPillGap * scale;
    if (top + height > workArea.bottom) {
      top = math.max(workArea.top, workArea.bottom - height);
    }
  }
  return Rect.fromLTWH(left, top, width, height);
}

Future<void> setWindowsCmWindowBounds(Size size) async {
  window_size.PlatformWindow? window;
  try {
    window = await window_size.getWindowInfo();
  } catch (e) {
    debugPrint('Failed to get the CM window screen: $e');
  }
  final screen = window?.screen;
  if (window == null || screen == null) {
    await windowManager.setSizeAlignment(size, Alignment.topRight);
    return;
  }

  // Keep monitor coordinates and window dimensions in physical pixels.
  await windowManager.setBounds(
    windowsCmWindowRect(
      logicalSize: size,
      scale: window.scaleFactor,
      workArea: screen.visibleFrame,
    ),
    ignoreDevicePixelRatio: true,
  );
}
