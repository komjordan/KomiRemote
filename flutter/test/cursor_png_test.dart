import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_hbb/models/model.dart';

/// zlib CINFO of the first IDAT. PNG requires 7, a 32 KiB window.
int _zlibWindow(Uint8List png) {
  var i = 8;
  while (i + 8 <= png.length) {
    final len = (png[i] << 24) |
        (png[i + 1] << 16) |
        (png[i + 2] << 8) |
        png[i + 3];
    final type = String.fromCharCodes(png.sublist(i + 4, i + 8));
    if (type == 'IDAT') {
      return png[i + 8] >> 4;
    }
    i += 12 + len;
    if (type == 'IEND') break;
  }
  fail('cursor png has no IDAT');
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

List<int> _chunk(String type, List<int> data) {
  final body = <int>[...type.codeUnits, ...data];
  final c = _crc(body);
  return [
    (data.length >> 24) & 0xff,
    (data.length >> 16) & 0xff,
    (data.length >> 8) & 0xff,
    data.length & 0xff,
    ...body,
    (c >> 24) & 0xff,
    (c >> 16) & 0xff,
    (c >> 8) & 0xff,
    c & 0xff,
  ];
}

/// A PNG the inflater refuses. `decodePng` then crashes on the null image.
Uint8List _rejectedPng() {
  return Uint8List.fromList([
    137, 80, 78, 71, 13, 10, 26, 10,
    ..._chunk('IHDR', [0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0]),
    ..._chunk('IDAT', [1, 2, 3, 4, 5, 6, 7, 8]),
    ..._chunk('IEND', const []),
  ]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the default cursor is a real PNG with a 32 KiB zlib window', () {
    final bytes = base64Decode(preDefaultCursor.png);
    expect(_zlibWindow(bytes), 7);
    final image = img.decodePng(bytes)!;
    expect(image.width, 32);
    expect(image.height, 32);
    final rgba = image.getBytes(order: img.ChannelOrder.rgba);
    // Pixels of the cursor that shipped before the window was corrected.
    expect(_crc(rgba), 2371083693);
  });

  test('the forbidden cursor png decodes', () {
    final bytes = base64Decode(preForbiddenCursor.png);
    expect(_zlibWindow(bytes), 7);
    final image = img.decodePng(bytes)!;
    expect(image.width, 32);
    expect(image.height, 32);
  });

  test('a cursor the inflater rejects does not stop startup', () {
    expect(
        () => PredefinedCursor(png: base64Encode(_rejectedPng()), id: 'bad'),
        returnsNormally);
    expect(() => PredefinedCursor(png: '***', id: 'bad'), returnsNormally);
  });
}
