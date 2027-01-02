import 'dart:async';

/// Runs [call] and reports failures to [onError].
///
/// Both a synchronous throw and a rejected future are caught. The returned
/// future is observed, so a missing platform service cannot surface as an
/// unhandled asynchronous exception when the caller does not await it.
void scheduleGuardedCall(
  Future<void> Function() call,
  void Function(Object error) onError,
) {
  final pending = () async {
    try {
      await call();
    } catch (error) {
      onError(error);
    }
  }();
  unawaited(pending.catchError((Object error, StackTrace _) {
    onError(error);
  }));
}
