/// 内容版本只在纹理生成成功后提交；同一帧的请求合并为最新一份。
///
/// 调度由宿主接入帧回调，失败最多自动补一帧，隐藏内容不会持续空转。
class ContentTextureCache<T extends Object> {
  ContentTextureCache({
    required this.schedule,
    required this.capture,
    required this.onChanged,
    required this.release,
    required this.onError,
  });

  final void Function(void Function()) schedule;
  final T? Function(double pixelRatio) capture;
  final void Function() onChanged;
  final void Function(T) release;
  final void Function(Object, StackTrace) onError;
  (Object, double)? _requested;
  (Object, double)? _completed;
  T? _value;
  bool _pending = false;
  bool _disposed = false;
  int _retries = 0;
  bool _blocked = false;
  bool _reportedError = false;

  T? get value => _value;

  void request(Object revision, double pixelRatio) {
    if (_disposed) return;
    final request = (revision, pixelRatio);
    if (_requested != request) {
      _retries = 0;
      _blocked = false;
      _reportedError = false;
    }
    _requested = request;
    if (_completed != request && !_blocked) _enqueue();
  }

  void _enqueue() {
    if (_pending || _disposed) return;
    _pending = true;
    schedule(_capture);
  }

  void _capture() {
    _pending = false;
    if (_disposed) return;
    final request = _requested!;
    T? next;
    var failed = false;
    try {
      next = capture(request.$2);
    } catch (error, stack) {
      failed = true;
      if (!_reportedError) {
        _reportedError = true;
        onError(error, stack);
      }
    }
    if (_disposed || request != _requested) {
      if (next != null) release(next);
      if (!_disposed) _enqueue();
      return;
    }
    if (next == null) {
      if (_retries++ == 0) {
        _enqueue();
      } else if (failed) {
        // 确定异常不可在每个动画帧无限重试；内容或环境变化后重新尝试。
        _blocked = true;
      }
      return;
    }
    final previous = _value;
    _value = next;
    _completed = request;
    _retries = 0;
    onChanged();
    if (previous != null) release(previous);
  }

  void dispose() {
    _disposed = true;
    final previous = _value;
    _value = null;
    if (previous != null) release(previous);
  }
}
