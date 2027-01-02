import 'package:flutter_hbb/common/launch_args.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('masks the value after --password and drops the secret', () {
    final redacted = redactLaunchArgs(<String>['--password', 'secret123']);
    expect(redacted, <String>['--password', '<redacted>']);
    expect(redacted.join(' '), isNot(contains('secret123')));
  });

  test('masks --password=value', () {
    final redacted = redactLaunchArgs(<String>['--password=secret123']);
    expect(redacted, <String>['--password=<redacted>']);
    expect(redacted.join(' '), isNot(contains('secret123')));
  });

  test('masks --token and --key', () {
    expect(
      redactLaunchArgs(<String>['--token', 'tok-1']).join(' '),
      isNot(contains('tok-1')),
    );
    expect(
      redactLaunchArgs(<String>['--key', 'abc']).join(' '),
      isNot(contains('abc')),
    );
    expect(
      redactLaunchArgs(<String>['--token=tok-1', '--Key=abc']).join(' '),
      isNot(contains('tok-1')),
    );
    expect(
      redactLaunchArgs(<String>['--token=tok-1', '--Key=abc']).join(' '),
      isNot(contains('abc')),
    );
  });

  test('keeps the id and --view-camera', () {
    final redacted = redactLaunchArgs(<String>[
      '--connect',
      '123456',
      '--password',
      'secret123',
      '--view-camera',
    ]);
    expect(redacted, <String>[
      '--connect',
      '123456',
      '--password',
      '<redacted>',
      '--view-camera',
    ]);
    expect(redacted.join(' '), isNot(contains('secret123')));
  });

  test('keeps benign flags and a positional lookalike', () {
    expect(
      redactLaunchArgs(<String>[
        '--connect',
        '42',
        '--port-forward',
        '5900',
        '--play',
        '--file-transfer',
        '99',
      ]),
      <String>[
        '--connect',
        '42',
        '--port-forward',
        '5900',
        '--play',
        '--file-transfer',
        '99',
      ],
    );
    expect(
      redactLaunchArgs(
          <String>['--keyboard-mode', 'map', '--connect', 'password']),
      <String>['--keyboard-mode', 'map', '--connect', 'password'],
    );
  });

  test('masks short flags, config, and case variants', () {
    for (final args in <List<String>>[
      <String>['-p', 'secret123'],
      <String>['-P', 'secret123'],
      <String>['--config', 'lic-secret'],
      <String>['--set-password', 'secret123'],
      <String>['--PASSWORD', 'secret123'],
      <String>['--address_book_password', 'secret123'],
    ]) {
      expect(redactLaunchArgs(args).join(' '), isNot(contains('secret123')));
      expect(redactLaunchArgs(args).join(' '), isNot(contains('lic-secret')));
    }
  });

  test('masks a password query and a json payload without hiding the id', () {
    final uri = redactLaunchArgs(<String>[
      'komiremote://connect/123456?password=secret123&relay=true',
    ]).join(' ');
    expect(uri, contains('123456'));
    expect(uri, contains('relay=true'));
    expect(uri, isNot(contains('secret123')));

    final json = redactLaunchArgs(<String>[
      '{"id":"123456","password":"secret123","connToken":"sess-9"}',
    ]).join(' ');
    expect(json, contains('123456'));
    expect(json, isNot(contains('secret123')));
    expect(json, isNot(contains('sess-9')));
  });

  test('redacts password fields in a logged argument map', () {
    final logged = redactLoggedArguments(<String, Object?>{
      'id': '123456',
      'password': 'secret123',
      'connToken': 'sess-9',
      'view-camera': true,
    });
    expect(logged, contains('123456'));
    expect(logged, contains('view-camera'));
    expect(logged, isNot(contains('secret123')));
    expect(logged, isNot(contains('sess-9')));
  });
}
