import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_hbb/desktop/komi_device_name.dart';

void main() {
  test('automatic home name uses the sanitized hostname', () {
    expect(komiAutomaticDeviceName('  DESKTOP-KJ01  '), 'DESKTOP-KJ01');
    expect(komiAutomaticDeviceName(' Équipe\n  principale\u0007 '),
        'Équipe principale');
  });

  test('missing hostname uses the same neutral name as the native engine', () {
    for (final hostname in ['', '  ', '\u0000\n\t\u007f']) {
      expect(komiAutomaticDeviceName(hostname), 'Komi Remote');
    }
  });

  test('automatic home name is bounded by Unicode code points', () {
    final hostname = List.filled(80, '😀').join();
    final result = komiAutomaticDeviceName(hostname);
    expect(result, List.filled(64, '😀').join());
    expect(result.runes.length, kMaxKomiDeviceNameCharacters);
  });

  test(
      'visible machine name keeps the real hostname, even if too long for an alias',
      () {
    const hostname = 'grok-bot-vm-529538318';
    expect(hostname.length, greaterThan(16));
    expect(
      komiVisibleMachineName(hostname: '  $hostname\n'),
      hostname,
    );
    expect(
      komiVisibleMachineName(
        hostname: hostname,
        configuredDeviceName: ' \n\t',
      ),
      hostname,
    );
  });

  test('a real configured device name wins over the hostname', () {
    expect(
      komiVisibleMachineName(
        hostname: 'grok-bot-vm-529538318',
        configuredDeviceName: '  Bureau   Axel \n',
      ),
      'Bureau Axel',
    );
  });

  test('missing hostname and configured name use the neutral fallback', () {
    expect(
      komiVisibleMachineName(hostname: '', configuredDeviceName: ''),
      'Komi Remote',
    );
  });
}
