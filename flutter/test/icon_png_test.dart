import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// zlib CINFO of the first IDAT. PNG requires 7, a 32 KiB window.
int _zlibWindow(Uint8List png) {
  var i = 8;
  while (i + 8 <= png.length) {
    final len =
        (png[i] << 24) | (png[i + 1] << 16) | (png[i + 2] << 8) | png[i + 3];
    final type = String.fromCharCodes(png.sublist(i + 4, i + 8));
    if (type == 'IDAT') {
      return png[i + 8] >> 4;
    }
    i += 12 + len;
    if (type == 'IEND') break;
  }
  fail('png has no IDAT');
}

int _crc(List<int> data) {
  var c = 0xffffffff;
  for (final b in data) {
    c ^= b;
    for (var i = 0; i < 8; i++) {
      c = (c & 1) != 0 ? (0xedb88320 ^ (c >> 1)) : (c >> 1);
    }
  }
  return c ^ 0xffffffff;
}

void main() {
  test('icon.png uses a 32 KiB zlib window and keeps the cursor pixels', () {
    final bytes = File('assets/icon.png').readAsBytesSync();
    expect(_zlibWindow(Uint8List.fromList(bytes)), 7);
    final image = img.decodePng(bytes)!;
    expect(image.width, 32);
    expect(image.height, 32);
    final rgba = image.getBytes(order: img.ChannelOrder.rgba);
    // Pixels of the cursor logo before the zlib window was corrected.
    expect(_crc(rgba), 1557388773);
  });

  test('mdpi launcher icons use a 32 KiB zlib window', () {
    // Indexed PNG. The image package expands it to this RGBA CRC.
    // Pillow reports a different number for the same pixels. The value
    // matches the launcher before the zlib window was corrected.
    const rgbaCrc = 1283721501;
    for (final name in const [
      'ic_launcher.png',
      'ic_launcher_foreground.png',
      'ic_launcher_round.png',
    ]) {
      final bytes =
          File('android/app/src/main/res/mipmap-mdpi/$name').readAsBytesSync();
      expect(_zlibWindow(Uint8List.fromList(bytes)), 7, reason: name);
      final image = img.decodePng(bytes)!;
      expect(image.width, 48, reason: name);
      expect(image.height, 48, reason: name);
      expect(
        _crc(image.getBytes(order: img.ChannelOrder.rgba)),
        rgbaCrc,
        reason: name,
      );
    }
  });

  test('the mobile logo fallback is the cursor svg', () {
    final chrome =
        File('lib/mobile/komi_mobile_chrome.dart').readAsStringSync();
    expect(chrome.contains("'assets/icon.png'"), isTrue);
    expect(chrome.contains("'assets/icon.svg'"), isTrue);
    expect(chrome.contains('Icons.desktop_windows'), isFalse);
    final about =
        File('lib/mobile/pages/komi_mobile_about_page.dart').readAsStringSync();
    expect(about.contains('komiMobileBrandLogo'), isTrue);
    expect(about.contains('Icons.desktop_windows'), isFalse);
    final settings =
        File('lib/mobile/pages/settings_page.dart').readAsStringSync();
    expect(settings.contains('komiMobileBrandLogo'), isTrue);
    final panel =
        File('lib/desktop/widgets/komi_left_panel.dart').readAsStringSync();
    expect(panel.contains("'assets/icon.svg'"), isTrue);
    expect(panel.contains('Icons.desktop_windows'), isFalse);
  });
}
