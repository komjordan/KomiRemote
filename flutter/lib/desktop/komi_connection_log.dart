// Persistent connection journal for KomiRemote.
//
// Stored as JSON in the Rust config directory (same folder as KomiRemote.toml).
// Passwords, tokens and other secrets are never written. A missing or corrupt
// file reads as an empty journal. Writes are serialized and atomic.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

const int kKomiConnectionLogLimit = 500;
const String kKomiConnectionLogFileName = 'komi_connection_log.json';

enum KomiConnectionDirection { incoming, outgoing }

enum KomiConnectionLogFilter { all, incoming, outgoing }

/// One real remote session. [endedAt] stays null while the session is open.
class KomiConnectionLogEntry {
  final String id;
  final KomiConnectionDirection direction;
  final String peerId;
  final String peerName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int? durationSeconds;
  final int? connId;

  const KomiConnectionLogEntry({
    required this.id,
    required this.direction,
    required this.peerId,
    required this.peerName,
    required this.startedAt,
    this.endedAt,
    this.durationSeconds,
    this.connId,
  });

  bool get inProgress => endedAt == null;

  KomiConnectionLogEntry copyWith({
    DateTime? endedAt,
    int? durationSeconds,
  }) {
    return KomiConnectionLogEntry(
      id: id,
      direction: direction,
      peerId: peerId,
      peerName: peerName,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      connId: connId,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'direction': direction.name,
      'peerId': peerId,
      'peerName': peerName,
      'startedAt': startedAt.toUtc().toIso8601String(),
      if (endedAt != null) 'endedAt': endedAt!.toUtc().toIso8601String(),
      if (durationSeconds != null) 'durationSeconds': durationSeconds,
      if (connId != null) 'connId': connId,
    };
  }

  static KomiConnectionLogEntry? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final id = json['id'];
    final directionName = json['direction'];
    final peerId = json['peerId'];
    final peerName = json['peerName'];
    final startedRaw = json['startedAt'];
    if (id is! String || id.isEmpty) return null;
    if (peerId is! String || peerName is! String || startedRaw is! String) {
      return null;
    }
    final direction = directionName == 'incoming'
        ? KomiConnectionDirection.incoming
        : directionName == 'outgoing'
            ? KomiConnectionDirection.outgoing
            : null;
    if (direction == null) return null;
    final startedAt = DateTime.tryParse(startedRaw)?.toUtc();
    if (startedAt == null) return null;
    DateTime? endedAt;
    final endedRaw = json['endedAt'];
    if (endedRaw != null) {
      if (endedRaw is! String) return null;
      endedAt = DateTime.tryParse(endedRaw)?.toUtc();
      if (endedAt == null) return null;
    }
    int? durationSeconds;
    final durationRaw = json['durationSeconds'];
    if (durationRaw != null) {
      if (durationRaw is! int || durationRaw < 0) return null;
      durationSeconds = durationRaw;
    }
    int? connId;
    final connRaw = json['connId'];
    if (connRaw != null) {
      if (connRaw is! int) return null;
      connId = connRaw;
    }
    return KomiConnectionLogEntry(
      id: id,
      direction: direction,
      peerId: peerId,
      peerName: peerName,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSeconds: durationSeconds,
      connId: connId,
    );
  }
}

/// Rust `ProjectDirs` config directory for APP_NAME KomiRemote.
/// Linux: `$XDG_CONFIG_HOME/komiremote` or `~/.config/komiremote`.
/// Windows: `%APPDATA%\KomiRemote\config`.
/// macOS: `~/Library/Application Support/com.carriez.KomiRemote`.
Directory komiDefaultConfigDirectory() {
  if (Platform.isWindows) {
    final appData = Platform.environment['APPDATA'] ?? '';
    return Directory('$appData\\KomiRemote\\config');
  }
  if (Platform.isMacOS) {
    final home = Platform.environment['HOME'] ?? '';
    return Directory(
        '$home/Library/Application Support/com.carriez.KomiRemote');
  }
  final xdg = Platform.environment['XDG_CONFIG_HOME'];
  final home = Platform.environment['HOME'] ?? '';
  final base = (xdg != null && xdg.isNotEmpty) ? xdg : '$home/.config';
  return Directory('$base/komiremote');
}

String komiFormatLogTime(DateTime instant) {
  final local = instant.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

String komiFormatLogDuration(int seconds) {
  if (seconds < 0) seconds = 0;
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600) ~/ 60;
  final rest = seconds % 60;
  String two(int value) => value.toString().padLeft(2, '0');
  if (hours > 0) return '$hours h ${two(minutes)} min';
  if (minutes > 0) return '$minutes min ${two(rest)} s';
  return '$rest s';
}

class KomiConnectionLog extends ChangeNotifier {
  KomiConnectionLog({Directory? directory})
      : _directory = directory ?? komiDefaultConfigDirectory();

  static KomiConnectionLog? _instance;

  static KomiConnectionLog get instance =>
      _instance ??= KomiConnectionLog();

  @visibleForTesting
  static void debugReplaceInstance(KomiConnectionLog? value) {
    _instance = value;
  }

  final Directory _directory;
  final List<KomiConnectionLogEntry> _entries = <KomiConnectionLogEntry>[];
  Future<void> _queue = Future<void>.value();
  Timer? _poll;
  int _observers = 0;
  DateTime? _seenModified;
  bool _loaded = false;

  Directory get directory => _directory;

  File get file => File('${_directory.path}/$kKomiConnectionLogFileName');

  List<KomiConnectionLogEntry> get entries =>
      List<KomiConnectionLogEntry>.unmodifiable(_entries);

  List<KomiConnectionLogEntry> filtered(KomiConnectionLogFilter filter) {
    final newest = entries.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    switch (filter) {
      case KomiConnectionLogFilter.all:
        return newest;
      case KomiConnectionLogFilter.incoming:
        return newest
            .where((e) => e.direction == KomiConnectionDirection.incoming)
            .toList();
      case KomiConnectionLogFilter.outgoing:
        return newest
            .where((e) => e.direction == KomiConnectionDirection.outgoing)
            .toList();
    }
  }

  /// True while the shared-file poll is scheduled.
  @visibleForTesting
  bool get debugPollingActive => _poll?.isActive ?? false;

  /// Reloads the shared file so another process (session or CM window) is seen.
  ///
  /// Each call is one observer and must be matched by [stopPolling]. The poll
  /// also stops when the last listener is removed, so a disposed view cannot
  /// leave a periodic timer pending.
  void startPolling() {
    _observers += 1;
    _schedulePoll();
    if (!_loaded) {
      unawaited(load());
    }
  }

  /// Drops one observer. Cancels the poll when none remain or nobody listens.
  void stopPolling() {
    if (_observers > 0) {
      _observers -= 1;
    }
    _stopPollIfIdle();
  }

  void _schedulePoll() {
    _poll ??= Timer.periodic(const Duration(seconds: 2), (_) {
      if (_observers == 0 || !hasListeners) {
        _stopPollIfIdle();
        return;
      }
      unawaited(reloadIfChanged());
    });
  }

  void _stopPollIfIdle() {
    if (_observers > 0 && hasListeners) return;
    _observers = 0;
    _poll?.cancel();
    _poll = null;
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    _stopPollIfIdle();
  }

  @override
  void dispose() {
    _observers = 0;
    _poll?.cancel();
    _poll = null;
    super.dispose();
  }

  Future<void> load() {
    return _serialized(() async {
      _entries
        ..clear()
        ..addAll(await _readFile());
      _loaded = true;
      _seenModified = await _modifiedOrNull();
      notifyListeners();
    });
  }

  Future<void> reloadIfChanged() {
    return _serialized(() async {
      final modified = await _modifiedOrNull();
      if (modified == null) {
        if (_entries.isNotEmpty) {
          _entries.clear();
          _loaded = true;
          _seenModified = null;
          notifyListeners();
        }
        return;
      }
      if (_seenModified != null && !modified.isAfter(_seenModified!)) return;
      _entries
        ..clear()
        ..addAll(await _readFile());
      _loaded = true;
      _seenModified = modified;
      notifyListeners();
    });
  }

  /// Starts a session. Empty [peerId] is ignored and returns null.
  Future<KomiConnectionLogEntry?> begin({
    required KomiConnectionDirection direction,
    required String peerId,
    required String peerName,
    int? connId,
  }) {
    return _serialized(() async {
      final cleanId = _sanitize(peerId, 128);
      if (cleanId.isEmpty) return null;
      if (!_loaded) {
        _entries
          ..clear()
          ..addAll(await _readFile());
        _loaded = true;
      } else {
        _entries
          ..clear()
          ..addAll(await _readFile());
      }
      final entry = KomiConnectionLogEntry(
        id: _newId(),
        direction: direction,
        peerId: cleanId,
        peerName: _sanitize(peerName, 160),
        startedAt: DateTime.now().toUtc(),
        connId: connId,
      );
      _entries.add(entry);
      _capInPlace();
      await _writeFile(_entries);
      _seenModified = await _modifiedOrNull();
      notifyListeners();
      return _entries.cast<KomiConnectionLogEntry?>().firstWhere(
            (e) => e!.id == entry.id,
            orElse: () => null,
          );
    });
  }

  /// Closes a session. Missing or already closed ids are ignored.
  Future<void> end(String id) {
    if (id.isEmpty) return Future<void>.value();
    return _serialized(() async {
      _entries
        ..clear()
        ..addAll(await _readFile());
      _loaded = true;
      final index = _entries.indexWhere((e) => e.id == id);
      if (index < 0 || _entries[index].endedAt != null) {
        _seenModified = await _modifiedOrNull();
        return;
      }
      final current = _entries[index];
      final ended = DateTime.now().toUtc();
      var seconds = ended.difference(current.startedAt).inSeconds;
      if (seconds < 0) seconds = 0;
      _entries[index] = current.copyWith(
        endedAt: ended,
        durationSeconds: seconds,
      );
      await _writeFile(_entries);
      _seenModified = await _modifiedOrNull();
      notifyListeners();
    });
  }

  Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.then((_) {}, onError: (_) {});
    return next;
  }

  void _capInPlace() {
    _entries.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    if (_entries.length > kKomiConnectionLogLimit) {
      _entries.removeRange(0, _entries.length - kKomiConnectionLogLimit);
    }
  }

  Future<List<KomiConnectionLogEntry>> _readFile() async {
    try {
      if (!await file.exists()) return <KomiConnectionLogEntry>[];
      final text = await file.readAsString();
      final data = jsonDecode(text);
      if (data is! Map || data['entries'] is! List) {
        return <KomiConnectionLogEntry>[];
      }
      final parsed = <KomiConnectionLogEntry>[];
      for (final item in data['entries'] as List<dynamic>) {
        final entry = KomiConnectionLogEntry.tryParse(item);
        if (entry != null) parsed.add(entry);
      }
      parsed.sort((a, b) => a.startedAt.compareTo(b.startedAt));
      if (parsed.length > kKomiConnectionLogLimit) {
        return parsed.sublist(parsed.length - kKomiConnectionLogLimit);
      }
      return parsed;
    } catch (_) {
      return <KomiConnectionLogEntry>[];
    }
  }

  Future<void> _writeFile(List<KomiConnectionLogEntry> entries) async {
    if (!await _directory.exists()) {
      await _directory.create(recursive: true);
    }
    final payload = jsonEncode(<String, dynamic>{
      'version': 1,
      'entries': entries.map((e) => e.toJson()).toList(),
    });
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(payload, flush: true);
    try {
      await tmp.rename(file.path);
    } catch (_) {
      if (await file.exists()) {
        await file.delete();
      }
      await tmp.rename(file.path);
    }
  }

  Future<DateTime?> _modifiedOrNull() async {
    try {
      if (!await file.exists()) return null;
      return await file.lastModified();
    } catch (_) {
      return null;
    }
  }
}

String _sanitize(String value, int maxChars) {
  final buffer = StringBuffer();
  var count = 0;
  for (final rune in value.runes) {
    if (rune < 32 || rune == 127) continue;
    buffer.writeCharCode(rune);
    count += 1;
    if (count >= maxChars) break;
  }
  return buffer.toString().trim();
}

String _newId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int value) => value.toRadixString(16).padLeft(2, '0');
  final text = bytes.map(hex).join();
  return '${text.substring(0, 8)}-${text.substring(8, 12)}-${text.substring(12, 16)}-${text.substring(16, 20)}-${text.substring(20)}';
}
