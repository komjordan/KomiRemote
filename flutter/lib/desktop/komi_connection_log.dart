// Persistent connection journal for KomiRemote.
//
// Stored as JSON in the Rust config directory (same folder as KomiRemote.toml).
// Passwords, tokens and other secrets are never written. A missing or corrupt
// file reads as an empty journal. Writes are serialized and atomic.
import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:math';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';

const int kKomiConnectionLogLimit = 500;
const String kKomiConnectionLogFileName = 'komi_connection_log.json';
const String _kKomiConnectionLogLockName = 'komi_connection_log.lock';
const String _kKomiConnectionOwnerDirName = 'komi_connection_owners';

// Linux and macOS flock(2). Dart's File.lock uses fcntl, which does not
// share state with flock, so the journal uses flock for both sides.
const int _kLockEx = 2;
const int _kLockNb = 4;
const int _kLockUn = 8;

enum KomiConnectionDirection { incoming, outgoing }

enum KomiConnectionLogFilter { all, incoming, outgoing }

/// One real remote session.
///
/// [endedAt] stays null while the session is open. [interrupted] is set when
/// the owning process disappeared without a normal close: no end time and no
/// duration are invented. [ownerToken] identifies the process that opened the
/// session so another live window is left untouched.
class KomiConnectionLogEntry {
  final String id;
  final KomiConnectionDirection direction;
  final String peerId;
  final String peerName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int? durationSeconds;
  final int? connId;
  final bool interrupted;
  final String? ownerToken;

  const KomiConnectionLogEntry({
    required this.id,
    required this.direction,
    required this.peerId,
    required this.peerName,
    required this.startedAt,
    this.endedAt,
    this.durationSeconds,
    this.connId,
    this.interrupted = false,
    this.ownerToken,
  });

  bool get inProgress => endedAt == null && !interrupted;

  KomiConnectionLogEntry copyWith({
    DateTime? endedAt,
    int? durationSeconds,
    bool? interrupted,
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
      interrupted: interrupted ?? this.interrupted,
      ownerToken: ownerToken,
    );
  }

  /// Abandoned session. The end time and the duration stay unknown.
  KomiConnectionLogEntry markInterrupted() {
    return KomiConnectionLogEntry(
      id: id,
      direction: direction,
      peerId: peerId,
      peerName: peerName,
      startedAt: startedAt,
      connId: connId,
      interrupted: true,
      ownerToken: ownerToken,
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
      if (interrupted) 'interrupted': true,
      if (ownerToken != null && ownerToken!.isNotEmpty)
        'ownerToken': ownerToken,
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
    final interruptedRaw = json['interrupted'];
    if (interruptedRaw != null && interruptedRaw is! bool) return null;
    final ownerRaw = json['ownerToken'];
    if (ownerRaw != null && ownerRaw is! String) return null;
    return KomiConnectionLogEntry(
      id: id,
      direction: direction,
      peerId: peerId,
      peerName: peerName,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSeconds: durationSeconds,
      connId: connId,
      interrupted: interruptedRaw == true,
      ownerToken: ownerRaw,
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
  KomiConnectionLog({Directory? directory, String? ownerToken})
      : _directory = directory ?? komiDefaultConfigDirectory(),
        _ownerToken = (ownerToken == null || ownerToken.isEmpty)
            ? _newId()
            : ownerToken;

  static KomiConnectionLog? _instance;

  static KomiConnectionLog get instance =>
      _instance ??= KomiConnectionLog();

  @visibleForTesting
  static void debugReplaceInstance(KomiConnectionLog? value) {
    _instance = value;
  }

  final Directory _directory;
  final String _ownerToken;
  final List<KomiConnectionLogEntry> _entries = <KomiConnectionLogEntry>[];
  Future<void> _queue = Future<void>.value();
  Timer? _poll;
  int _observers = 0;
  DateTime? _seenModified;
  bool _loaded = false;
  int? _ownerFd;

  Directory get directory => _directory;

  /// Token of this process. Another window has a different token.
  String get ownerToken => _ownerToken;

  File get file => File('${_directory.path}/$kKomiConnectionLogFileName');

  File get _journalLockFile =>
      File('${_directory.path}/$_kKomiConnectionLogLockName');

  Directory get _ownerDirectory =>
      Directory('${_directory.path}/$_kKomiConnectionOwnerDirName');

  File _ownerLockFile(String token) => File('${_ownerDirectory.path}/$token.lock');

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
    _releaseOwnerLock();
    super.dispose();
  }

  Future<void> load() {
    return _serialized(() async {
      await _reconcileHoldingJournalLock();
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
      final stale = _seenModified == null || modified.isAfter(_seenModified!);
      final open = _entries.any((entry) => entry.inProgress);
      if (!stale && !open && _loaded) return;
      await _reconcileHoldingJournalLock();
    });
  }

  /// Records a real end for the sessions this process still has open.
  ///
  /// Called on a normal shutdown, including SIGTERM. Sessions owned by
  /// another process are left as they are.
  Future<void> endOwnedSessions() {
    return _serialized(() async {
      await _withJournalLock(() async {
        final fresh = await _readFile();
        final now = DateTime.now().toUtc();
        var changed = false;
        final next = <KomiConnectionLogEntry>[];
        for (final entry in fresh) {
          if (entry.ownerToken != _ownerToken || !entry.inProgress) {
            next.add(entry);
            continue;
          }
          var seconds = now.difference(entry.startedAt).inSeconds;
          if (seconds < 0) seconds = 0;
          next.add(entry.copyWith(endedAt: now, durationSeconds: seconds));
          changed = true;
        }
        if (changed) {
          await _writeFile(next);
          _seenModified = await _modifiedOrNull();
        }
        _replaceEntries(next, notify: changed);
      });
      _releaseOwnerLock();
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
      // The owner lock is held before the row is visible, so a restart in
      // another process cannot treat this session as abandoned.
      await _holdOwnerLock();
      KomiConnectionLogEntry? created;
      await _withJournalLock(() async {
        _entries
          ..clear()
          ..addAll(await _readFile());
        _loaded = true;
        final entry = KomiConnectionLogEntry(
          id: _newId(),
          direction: direction,
          peerId: cleanId,
          peerName: _sanitize(peerName, 160),
          startedAt: DateTime.now().toUtc(),
          connId: connId,
          ownerToken: _ownerToken,
        );
        _entries.add(entry);
        _capInPlace();
        await _writeFile(_entries);
        _seenModified = await _modifiedOrNull();
        created = _entries.cast<KomiConnectionLogEntry?>().firstWhere(
              (e) => e!.id == entry.id,
              orElse: () => null,
            );
      });
      notifyListeners();
      return created;
    });
  }

  /// Closes a session. Missing or already closed ids are ignored.
  Future<void> end(String id) {
    if (id.isEmpty) return Future<void>.value();
    return _serialized(() async {
      var changed = false;
      await _withJournalLock(() async {
        _entries
          ..clear()
          ..addAll(await _readFile());
        _loaded = true;
        final index = _entries.indexWhere((e) => e.id == id);
        if (index < 0 || !_entries[index].inProgress) {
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
          interrupted: false,
        );
        await _writeFile(_entries);
        _seenModified = await _modifiedOrNull();
        changed = true;
      });
      if (changed) notifyListeners();
    });
  }

  /// Marks open rows whose owner process is gone. A lock still held by another
  /// window keeps that session in progress. Rows without an owner (written
  /// before this lock existed) are abandoned: their process is already gone
  /// or it would have published a lock before the row.
  Future<void> _reconcileHoldingJournalLock() async {
    await _withJournalLock(() async {
      final fresh = await _readFile();
      var changed = false;
      final next = <KomiConnectionLogEntry>[];
      for (final entry in fresh) {
        if (!entry.inProgress) {
          next.add(entry);
          continue;
        }
        if (await _ownerIsAlive(entry.ownerToken)) {
          next.add(entry);
          continue;
        }
        next.add(entry.markInterrupted());
        changed = true;
      }
      if (changed) {
        await _writeFile(next);
      }
      _seenModified = await _modifiedOrNull();
      _replaceEntries(next, notify: changed || !_loaded);
      _loaded = true;
    });
  }

  void _replaceEntries(List<KomiConnectionLogEntry> next,
      {required bool notify}) {
    final previous = List<KomiConnectionLogEntry>.from(_entries);
    _entries
      ..clear()
      ..addAll(next);
    if (notify || !_sameVisible(previous, next)) {
      notifyListeners();
    }
  }

  bool _sameVisible(
      List<KomiConnectionLogEntry> a, List<KomiConnectionLogEntry> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].endedAt != b[i].endedAt ||
          a[i].durationSeconds != b[i].durationSeconds ||
          a[i].interrupted != b[i].interrupted ||
          a[i].inProgress != b[i].inProgress) {
        return false;
      }
    }
    return true;
  }

  Future<void> _withJournalLock(Future<void> Function() action) async {
    if (!await _directory.exists()) {
      await _directory.create(recursive: true);
    }
    final fd = _openLockFile(_journalLockFile.path);
    if (fd < 0 || !_flockBlocking(fd)) {
      if (fd >= 0) _closeFd(fd);
      await action();
      return;
    }
    try {
      await action();
    } finally {
      _flockCall(fd, _kLockUn);
      _closeFd(fd);
    }
  }

  Future<void> _holdOwnerLock() async {
    if (_ownerFd != null) return;
    if (!await _ownerDirectory.exists()) {
      await _ownerDirectory.create(recursive: true);
    }
    final fd = _openLockFile(_ownerLockFile(_ownerToken).path);
    if (fd < 0 || !_flockBlocking(fd)) {
      if (fd >= 0) _closeFd(fd);
      return;
    }
    _ownerFd = fd;
  }

  void _releaseOwnerLock() {
    final held = _ownerFd;
    _ownerFd = null;
    if (held == null) return;
    try {
      _flockCall(held, _kLockUn);
    } catch (_) {}
    try {
      _closeFd(held);
    } catch (_) {}
  }

  /// True while [token]'s process still holds its lock.
  /// An empty token is not alive. A probe that cannot decide stays alive,
  /// so a session in another window is not marked interrupted by mistake.
  Future<bool> _ownerIsAlive(String? token) async {
    if (token == null || token.isEmpty) return false;
    final file = _ownerLockFile(token);
    if (!await file.exists()) return false;
    // flock on a read-only descriptor is rejected on some systems, so the
    // probe opens the same way the owner does. A second descriptor does not
    // share the owner's lock.
    final fd = _openLockFile(file.path);
    if (fd < 0) return true;
    try {
      return _flockIsHeld(fd);
    } catch (_) {
      return true;
    } finally {
      _closeFd(fd);
    }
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

DynamicLibrary? _posixLib;
bool _posixLibFailed = false;
int Function(int, int)? _flockFn;
int Function(Pointer<Utf8>, int)? _openFn;
int Function(Pointer<Utf8>, int)? _chmodFn;
bool _chmodLookupFailed = false;
int Function(int)? _closeFn;

DynamicLibrary? _posixLibrary() {
  if (_posixLibFailed) return null;
  if (_posixLib != null) return _posixLib;
  if (!Platform.isLinux && !Platform.isMacOS) {
    _posixLibFailed = true;
    return null;
  }
  try {
    _posixLib = Platform.isMacOS
        ? DynamicLibrary.open('/usr/lib/libSystem.B.dylib')
        : DynamicLibrary.open('libc.so.6');
    return _posixLib;
  } catch (_) {
    _posixLibFailed = true;
    return null;
  }
}

int Function(int, int)? _lookupFlock() {
  if (_flockFn != null) return _flockFn;
  final library = _posixLibrary();
  if (library == null) return null;
  try {
    _flockFn = library
        .lookupFunction<Int32 Function(Int32, Int32), int Function(int, int)>(
            'flock');
    return _flockFn;
  } catch (_) {
    return null;
  }
}

int Function(Pointer<Utf8>, int)? _lookupOpen() {
  if (_openFn != null) return _openFn;
  final library = _posixLibrary();
  if (library == null) return null;
  try {
    // Only the two fixed arguments. O_CREAT would make open(2) variadic, and
    // on macOS arm64 that mode is passed on the stack, not in a register.
    _openFn = library.lookupFunction<Int32 Function(Pointer<Utf8>, Int32),
        int Function(Pointer<Utf8>, int)>('open');
    return _openFn;
  } catch (_) {
    return null;
  }
}

int Function(Pointer<Utf8>, int)? _lookupChmod() {
  if (_chmodLookupFailed) return null;
  if (_chmodFn != null) return _chmodFn;
  final library = _posixLibrary();
  if (library == null) return null;
  try {
    _chmodFn = library.lookupFunction<Int32 Function(Pointer<Utf8>, Uint32),
        int Function(Pointer<Utf8>, int)>('chmod');
    return _chmodFn;
  } catch (_) {
    _chmodLookupFailed = true;
    return null;
  }
}

int Function(int)? _lookupClose() {
  if (_closeFn != null) return _closeFn;
  final library = _posixLibrary();
  if (library == null) return null;
  try {
    _closeFn =
        library.lookupFunction<Int32 Function(Int32), int Function(int)>(
            'close');
    return _closeFn;
  } catch (_) {
    return null;
  }
}

/// O_RDWR | O_CLOEXEC. The file already exists, so open(2) stays non-variadic.
///
/// O_CREAT needs a mode argument. On macOS arm64 that argument is variadic and
/// is passed on the stack. A non-variadic FFI call leaves the mode at 0, so
/// the lock file is created as mode 000. The next open then fails with
/// EACCES, and a failed probe is treated as a live owner. A restart would
/// never mark the abandoned session interrupted.
int _lockOpenFlags() {
  if (Platform.isMacOS) return 2 | 0x1000000;
  return 2 | 0x80000;
}

/// Restores owner read and write when a previous open left the file at
/// mode 000. A normal umask is left untouched.
void _repairUnreadableLock(File file) {
  final chmod = _lookupChmod();
  if (chmod == null) return;
  try {
    final mode = file.statSync().mode & 0x1FF;
    // Owner read and write (0600). Mode 000 cannot be reopened.
    if ((mode & 0x180) == 0x180) return;
  } catch (_) {
    return;
  }
  final modePath = file.path.toNativeUtf8();
  try {
    chmod(modePath, 420);
  } catch (_) {
  } finally {
    malloc.free(modePath);
  }
}

int _openLockFile(String path) {
  final open = _lookupOpen();
  if (open == null) return -1;
  final file = File(path);
  try {
    if (!file.existsSync()) {
      file.createSync(recursive: true);
    }
  } catch (_) {}
  _repairUnreadableLock(file);
  final native = path.toNativeUtf8();
  try {
    return open(native, _lockOpenFlags());
  } finally {
    malloc.free(native);
  }
}

void _closeFd(int fd) {
  if (fd < 0) return;
  final close = _lookupClose();
  if (close == null) return;
  close(fd);
}

int _flockCall(int fd, int operation) {
  final flock = _lookupFlock();
  if (flock == null) return -1;
  return flock(fd, operation);
}

bool _flockBlocking(int fd) {
  for (var attempt = 0; attempt < 8; attempt++) {
    final result = _flockCall(fd, _kLockEx);
    if (result == 0) return true;
  }
  return false;
}

/// True when another open file description already holds the exclusive lock.
/// A failed probe counts as held, so an unknown owner is not interrupted.
bool _flockIsHeld(int fd) {
  final result = _flockCall(fd, _kLockEx | _kLockNb);
  if (result == 0) {
    _flockCall(fd, _kLockUn);
    return false;
  }
  return true;
}

bool _komiLogShutdownInstalled = false;
bool _komiLogExitStarted = false;

/// On SIGTERM and SIGINT, persist a real end for the sessions this process
/// owns, then exit. A kill that never reaches this hook is closed on the
/// next start as interrupted, without a made-up duration.
void installKomiConnectionLogShutdown() {
  if (_komiLogShutdownInstalled) return;
  _komiLogShutdownInstalled = true;
  void arm(ProcessSignal signal, int code) {
    signal.watch().listen((_) {
      if (_komiLogExitStarted) return;
      _komiLogExitStarted = true;
      unawaited(() async {
        try {
          await KomiConnectionLog.instance
              .endOwnedSessions()
              .timeout(const Duration(seconds: 2));
        } catch (_) {}
        exit(code);
      }());
    });
  }

  arm(ProcessSignal.sigterm, 143);
  arm(ProcessSignal.sigint, 130);
}
