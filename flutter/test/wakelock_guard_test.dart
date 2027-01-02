import 'dart:async';

import 'package:flutter_hbb/common/guarded_async.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a synchronous ScreenSaver failure does not escape', () async {
    final errors = <Object>[];
    Object? leaked;
    await runZonedGuarded(() async {
      scheduleGuardedCall(() {
        throw StateError('org.freedesktop.DBus.Error.ServiceUnknown');
      }, errors.add);
      await Future<void>.delayed(Duration.zero);
    }, (error, _) {
      leaked = error;
    });
    expect(leaked, isNull);
    expect(errors, hasLength(1));
    expect(errors.single.toString(), contains('ServiceUnknown'));
  });

  test('a rejected wakelock future is not an unhandled exception', () async {
    final errors = <Object>[];
    Object? leaked;
    await runZonedGuarded(() async {
      scheduleGuardedCall(() async {
        await Future<void>.delayed(Duration.zero);
        throw StateError('org.freedesktop.ScreenSaver');
      }, errors.add);
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }, (error, _) {
      leaked = error;
    });
    expect(leaked, isNull);
    expect(errors, hasLength(1));
    expect(errors.single.toString(), contains('ScreenSaver'));
  });

  test('a successful call reports no error', () async {
    var ran = false;
    final errors = <Object>[];
    scheduleGuardedCall(() async {
      ran = true;
    }, errors.add);
    await Future<void>.delayed(Duration.zero);
    expect(ran, isTrue);
    expect(errors, isEmpty);
  });
}
