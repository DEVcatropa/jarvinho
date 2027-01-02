/// Cooperative cancellation shared by LLM calls, task runner and process
/// executor. Executors register a kill callback with [onCancel];
/// cancelling therefore terminates the underlying process, unlike
/// Future.timeout, which only stops waiting for it.
class CancellationToken {
  bool _cancelled = false;
  final _callbacks = <void Function()>[];
  bool get isCancelled => _cancelled;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    for (final cb in List.of(_callbacks)) {
      try {
        cb();
      } catch (_) {
        /* cleanup must never mask cancellation */
      }
    }
    _callbacks.clear();
  }

  /// Registers [cb]; runs it immediately if already cancelled.
  /// Returns an unregister function for resource cleanup.
  void Function() onCancel(void Function() cb) {
    if (_cancelled) {
      cb();
      return () {};
    }
    _callbacks.add(cb);
    return () => _callbacks.remove(cb);
  }
}

/// Thrown when a cancellable operation observes cancellation.
class CancelledException implements Exception {
  const CancelledException();
  @override
  String toString() => 'cancelled';
}
