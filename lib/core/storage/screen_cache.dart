/// In-memory, session-only cache of the last successful `AsyncView` payload
/// for a route. Keeps the previous page content visible while it revalidates,
/// including the first frame after navigating back to a page. Never persisted;
/// [clear] is called whenever the active account changes.
class ScreenCache {
  ScreenCache._();

  static final ScreenCache instance = ScreenCache._();

  final Map<String, Object?> _values = {};
  final Map<String, DateTime> _writtenAt = {};

  T? read<T>(String key) {
    final value = _values[key];
    return value is T ? value : null;
  }

  /// True when [key] was written less than [ttl] ago. A zero/negative TTL is
  /// always stale, which lets callers opt out of skipping the network.
  bool isFresh(String key, Duration ttl) {
    if (ttl <= Duration.zero) return false;
    final at = _writtenAt[key];
    if (at == null) return false;
    return DateTime.now().difference(at) < ttl;
  }

  void write<T>(String key, T value) {
    _values[key] = value;
    _writtenAt[key] = DateTime.now();
  }

  void remove(String key) {
    _values.remove(key);
    _writtenAt.remove(key);
  }

  void removeWhere(bool Function(String key) test) {
    _values.removeWhere((key, _) => test(key));
    _writtenAt.removeWhere((key, _) => test(key));
  }

  void clear() {
    _values.clear();
    _writtenAt.clear();
  }
}
