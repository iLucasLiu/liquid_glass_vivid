/// 捕获异常按指数退避；同一份静止请求最多自动补两次，页面变化后允许恢复。
class CaptureRetryPolicy {
  int _failures = 0;
  Object? _failedKey;
  Duration _retryAt = Duration.zero;
  Duration? _lastStarted;

  bool allows(Object key) => _failures < 3 || key != _failedKey;

  Duration delay(Duration now, Duration minInterval) {
    final earliest = _lastStarted == null
        ? _retryAt
        : _max(_retryAt, _lastStarted! + minInterval);
    return earliest > now ? earliest - now : Duration.zero;
  }

  void started(Duration now) => _lastStarted = now;

  void failed(Object key, Duration now) {
    _failedKey = key;
    _failures++;
    final exponent = (_failures - 1).clamp(0, 4);
    _retryAt = now + Duration(milliseconds: 100 * (1 << exponent));
  }

  void succeeded() {
    _failures = 0;
    _failedKey = null;
    _retryAt = Duration.zero;
  }

  Duration _max(Duration a, Duration b) => a > b ? a : b;
}
