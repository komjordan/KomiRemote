import 'dart:convert';
import 'dart:io';

import 'package:flutter_hbb/desktop/komi_connection_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('komi_log_');
  });

  tearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  KomiConnectionLog open() => KomiConnectionLog(directory: dir);

  test('missing file reads as an empty journal', () async {
    final log = open();
    await log.load();
    expect(log.entries, isEmpty);
  });

  test('corrupt file reads as an empty journal', () async {
    await File('${dir.path}/$kKomiConnectionLogFileName')
        .writeAsString('{not json');
    final log = open();
    await log.load();
    expect(log.entries, isEmpty);
    await File('${dir.path}/$kKomiConnectionLogFileName')
        .writeAsString('[]');
    await log.load();
    expect(log.entries, isEmpty);
  });

  test('round trip keeps direction, peer and skips a bad row', () async {
    final log = open();
    final entry = await log.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '123 456 789',
      peerName: 'Poste salon',
    );
    expect(entry, isNotNull);
    final raw = jsonDecode(await File('${dir.path}/$kKomiConnectionLogFileName')
        .readAsString()) as Map<String, dynamic>;
    final rows = (raw['entries'] as List).cast<Map<String, dynamic>>();
    rows.add(<String, dynamic>{'direction': 'nope'});
    rows.add(<String, dynamic>{
      'id': 'in-1',
      'direction': 'incoming',
      'peerId': '999',
      'peerName': 'Bureau',
      'startedAt': '2026-06-01T10:00:00.000Z',
      'password': 'secret-must-not-survive',
      'connId': 7,
    });
    await File('${dir.path}/$kKomiConnectionLogFileName')
        .writeAsString(jsonEncode(raw));
    final reloaded = open();
    await reloaded.load();
    expect(reloaded.entries, hasLength(2));
    final incoming =
        reloaded.entries.firstWhere((entry) => entry.peerId == '999');
    expect(incoming.direction, KomiConnectionDirection.incoming);
    expect(incoming.connId, 7);
    expect(
        reloaded.entries.any((entry) => entry.peerId == '123 456 789'),
        isTrue);
    final encoded = jsonEncode(incoming.toJson());
    expect(encoded.contains('password'), isFalse);
    expect(encoded.contains('secret-must-not-survive'), isFalse);
  });

  test('control characters are stripped and length is capped', () async {
    final log = open();
    final entry = await log.begin(
      direction: KomiConnectionDirection.incoming,
      peerId: 'ab\nc\x00d',
      peerName: 'n' * 400,
    );
    expect(entry!.peerId, 'abcd');
    expect(entry.peerName.length, 160);
  });

  test('empty peer id is not stored', () async {
    final log = open();
    final entry = await log.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: ' \n\t',
      peerName: 'x',
    );
    expect(entry, isNull);
    expect(log.entries, isEmpty);
    expect(await File('${dir.path}/$kKomiConnectionLogFileName').exists(),
        isFalse);
  });

  test('end records duration and a second end is ignored', () async {
    final log = open();
    final entry = await log.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '42',
      peerName: 'Cam',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await log.end(entry!.id);
    final closed = log.entries.single;
    expect(closed.endedAt, isNotNull);
    expect(closed.durationSeconds, isNotNull);
    expect(closed.durationSeconds! >= 0, isTrue);
    final frozen = closed.durationSeconds;
    await log.end(entry.id);
    expect(log.entries.single.durationSeconds, frozen);
    await log.end('missing');
    expect(log.entries, hasLength(1));
  });

  test('journal is capped at 500 and drops the oldest', () async {
    final log = open();
    for (var i = 0; i < kKomiConnectionLogLimit + 3; i++) {
      await log.begin(
        direction: KomiConnectionDirection.incoming,
        peerId: 'p$i',
        peerName: 'n$i',
      );
    }
    expect(log.entries, hasLength(kKomiConnectionLogLimit));
    expect(log.entries.first.peerId, 'p3');
    expect(log.entries.last.peerId, 'p${kKomiConnectionLogLimit + 2}');
  });

  test('write is atomic and leaves no temp file', () async {
    final log = open();
    await log.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '7',
      peerName: 'A',
    );
    expect(await File('${dir.path}/$kKomiConnectionLogFileName').exists(),
        isTrue);
    expect(
        await File('${dir.path}/$kKomiConnectionLogFileName.tmp').exists(),
        isFalse);
    final text =
        await File('${dir.path}/$kKomiConnectionLogFileName').readAsString();
    expect(text.contains('password'), isFalse);
    expect(jsonDecode(text), isA<Map>());
  });

  test('filters and notifier follow new entries', () async {
    final log = open();
    var notices = 0;
    log.addListener(() => notices++);
    await log.begin(
      direction: KomiConnectionDirection.incoming,
      peerId: '1',
      peerName: 'In',
    );
    await log.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '2',
      peerName: 'Out',
    );
    expect(log.filtered(KomiConnectionLogFilter.all), hasLength(2));
    expect(log.filtered(KomiConnectionLogFilter.incoming).single.peerId, '1');
    expect(log.filtered(KomiConnectionLogFilter.outgoing).single.peerId, '2');
    expect(log.filtered(KomiConnectionLogFilter.all).first.peerId, '2');
    expect(notices, greaterThanOrEqualTo(2));
  });

  test('reload sees a file written by another instance', () async {
    final writer = open();
    await writer.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '55',
      peerName: 'Autre fenêtre',
    );
    final reader = open();
    await reader.load();
    expect(reader.entries.single.peerName, 'Autre fenêtre');
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await writer.begin(
      direction: KomiConnectionDirection.incoming,
      peerId: '56',
      peerName: 'Suite',
    );
    await reader.reloadIfChanged();
    expect(reader.entries, hasLength(2));
  });

  test('linux config directory follows the Rust project path', () {
    if (!Platform.isLinux) return;
    expect(komiDefaultConfigDirectory().path, endsWith('/komiremote'));
  });

  test('polling timer stops after stopPolling and dispose', () async {
    final shared = open();
    void listener() {}
    shared.addListener(listener);
    shared.startPolling();
    shared.startPolling();
    await shared.load();
    expect(shared.debugPollingActive, isTrue);
    shared.stopPolling();
    expect(shared.debugPollingActive, isTrue);
    shared.stopPolling();
    expect(shared.debugPollingActive, isFalse);
    shared.removeListener(listener);
    shared.dispose();

    final owned = open();
    owned.addListener(listener);
    owned.startPolling();
    await owned.load();
    expect(owned.debugPollingActive, isTrue);
    owned.dispose();
    expect(owned.debugPollingActive, isFalse);

    final listened = open();
    listened.addListener(listener);
    listened.startPolling();
    await listened.load();
    expect(listened.debugPollingActive, isTrue);
    listened.removeListener(listener);
    expect(listened.debugPollingActive, isFalse);
    listened.dispose();
  });

  test('a normal close records the end and leaves another owner open',
      () async {
    final owner = open();
    final other = open();
    final mine = await owner.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '295013346',
      peerName: 'kj-lab-win2',
    );
    final theirs = await other.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '292829280',
      peerName: 'lab-win01',
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await owner.endOwnedSessions();
    final closed = owner.entries.singleWhere((entry) => entry.id == mine!.id);
    expect(closed.endedAt, isNotNull);
    expect(closed.interrupted, isFalse);
    expect(closed.durationSeconds, isNotNull);
    final stillOpen =
        owner.entries.singleWhere((entry) => entry.id == theirs!.id);
    expect(stillOpen.inProgress, isTrue);
    expect(stillOpen.ownerToken, other.ownerToken);
  });

  test('restart marks an abandoned session interrupted without a duration',
      () async {
    final owner = open();
    final entry = await owner.begin(
      direction: KomiConnectionDirection.outgoing,
      peerId: '295013346',
      peerName: 'kj-lab-win2',
    );
    expect(entry!.ownerToken, owner.ownerToken);
    owner.dispose();

    // macOS arm64 used to create this file as mode 000. A later open then
    // failed and the probe treated the dead owner as still alive.
    if (!Platform.isWindows) {
      final owners = Directory('${dir.path}/komi_connection_owners');
      final locks = owners.listSync().whereType<File>().toList();
      expect(locks, isNotEmpty);
      for (final lock in locks) {
        final result = await Process.run('chmod', ['000', lock.path]);
        expect(result.exitCode, 0, reason: result.stderr.toString());
      }
    }

    final restarted = open();
    await restarted.load();
    final abandoned = restarted.entries.single;
    expect(abandoned.id, entry.id);
    expect(abandoned.interrupted, isTrue);
    expect(abandoned.inProgress, isFalse);
    expect(abandoned.endedAt, isNull);
    expect(abandoned.durationSeconds, isNull);
    final raw = jsonDecode(await File('${dir.path}/$kKomiConnectionLogFileName')
        .readAsString()) as Map<String, dynamic>;
    final row = (raw['entries'] as List).cast<Map<String, dynamic>>().single;
    expect(row['interrupted'], isTrue);
    expect(row.containsKey('endedAt'), isFalse);
    expect(row.containsKey('durationSeconds'), isFalse);
    expect(row.containsKey('password'), isFalse);
  });

  test('a session still owned by another window stays in progress', () async {
    final window = open();
    final entry = await window.begin(
      direction: KomiConnectionDirection.incoming,
      peerId: '295013346',
      peerName: 'kj-lab-win2',
    );
    final main = open();
    await main.load();
    final live = main.entries.single;
    expect(live.id, entry!.id);
    expect(live.inProgress, isTrue);
    expect(live.interrupted, isFalse);

    final legacy = File('${dir.path}/$kKomiConnectionLogFileName');
    final raw = jsonDecode(await legacy.readAsString()) as Map<String, dynamic>;
    final rows = (raw['entries'] as List).cast<Map<String, dynamic>>();
    rows.add(<String, dynamic>{
      'id': 'old-open',
      'direction': 'outgoing',
      'peerId': '295013346',
      'peerName': 'kj-lab-win2',
      'startedAt': '2027-01-02T10:24:50.000Z',
    });
    await legacy.writeAsString(jsonEncode(raw));
    await main.load();
    final kept = main.entries.singleWhere((item) => item.id == entry.id);
    final old = main.entries.singleWhere((item) => item.id == 'old-open');
    expect(kept.inProgress, isTrue);
    expect(old.interrupted, isTrue);
    expect(old.endedAt, isNull);
    expect(old.durationSeconds, isNull);
    window.dispose();
  });
}
