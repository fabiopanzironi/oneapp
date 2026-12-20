/// Coalesces concurrent calls, without caching a completed result or error.
class InFlight<T> {
  Future<T>? _pending;

  Future<T>? get pending => _pending;

  Future<T> run(Future<T> Function() action) {
    return _pending ??= Future<T>.microtask(action).whenComplete(() {
      _pending = null;
    });
  }
}
