import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'material_compat.dart';
import 'capture_quality.dart';
import 'capture_retry_policy.dart';

/// 为不支持背景着色器的后端提供页面纹理；导航应与页面共用此作用域。
///
/// 支持原生背景滤镜时默认不增加捕获层。forceTexture 用于跨后端对照测试。
class LiquidGlassBackdropScope extends StatefulWidget {
  const LiquidGlassBackdropScope({
    super.key,
    required this.child,
    this.enabled = true,
    this.forceTexture = false,
    this.quality = LiquidGlassCaptureQuality.full,
    this.onError,
  });

  final Widget child;
  final bool enabled;
  final bool forceTexture;
  final LiquidGlassCaptureQuality quality;

  /// 纹理或接入异常回调；省略时输出一次诊断日志，并保留可用的材质回退。
  final ValueChanged<FlutterErrorDetails>? onError;

  @override
  State<LiquidGlassBackdropScope> createState() => _BackdropScopeState();
}

class _BackdropScopeState extends State<LiquidGlassBackdropScope>
    with WidgetsBindingObserver {
  final _controller = GlassBackdropController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    didChangeAppLifecycleState(
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.active =
        state != AppLifecycleState.paused &&
        state != AppLifecycleState.hidden &&
        state != AppLifecycleState.detached;
  }

  @override
  Widget build(BuildContext context) {
    _controller.configure(widget.quality, widget.onError);
    final useTexture =
        widget.enabled &&
        MediaQuery.maybeOf(context)?.highContrast != true &&
        (widget.forceTexture || !ui.ImageFilter.isShaderFilterSupported);
    // 作用域层级始终保留，切换材质和辅助功能不能销毁页面 State。
    return _BackdropScope(
      controller: useTexture ? _controller : null,
      child: widget.child,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }
}

class _BackdropScope extends InheritedWidget {
  const _BackdropScope({required this.controller, required super.child});
  final GlassBackdropController? controller;

  @override
  bool updateShouldNotify(_BackdropScope oldWidget) =>
      controller != oldWidget.controller;
}

/// 仅供包内部查找，控制器不成为对外接入协议的一部分。
GlassBackdropController? glassBackdropControllerOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_BackdropScope>()?.controller;

/// 仅包装页面内容；导航、浮层放在此节点之外，避免递归采到玻璃自身。
class LiquidGlassBackdrop extends StatelessWidget {
  const LiquidGlassBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = glassBackdropControllerOf(context);
    return _BackdropSource(
      controller: controller,
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    );
  }
}

class _BackdropSource extends SingleChildRenderObjectWidget {
  const _BackdropSource({
    required this.controller,
    required this.color,
    required super.child,
  });
  final GlassBackdropController? controller;
  final Color color;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      GlassBackdropSourceBox(controller, color);

  @override
  void updateRenderObject(
    BuildContext context,
    GlassBackdropSourceBox renderObject,
  ) {
    renderObject
      ..controller = controller
      ..color = color;
  }
}

class GlassBackdropSourceBox extends RenderProxyBox {
  GlassBackdropSourceBox(this._controller, this._color)
    : _hasCaptureLayer = _controller != null;
  GlassBackdropController? _controller;
  GlassBackdropController? get controller => _controller;
  // 缓存页隐藏时可能跳过绘制。首次启用后保留重绘边界，避免反复切换材质
  // 时旧边界与 OffsetLayer 的生命周期错位，导致再次显示时中断页面绘制。
  // 关闭捕获仍会注销页面源并释放客户端纹理；保留的只是合成节点。
  bool _hasCaptureLayer;
  @override
  bool get isRepaintBoundary => _hasCaptureLayer;
  @override
  bool get alwaysNeedsCompositing => isRepaintBoundary;

  set controller(GlassBackdropController? value) {
    if (identical(value, _controller)) return;
    if (_controller?.source == this) _controller?.source = null;
    _controller = value;
    if (value != null && !_hasCaptureLayer) {
      _hasCaptureLayer = true;
      markNeedsCompositingBitsUpdate();
    }
    // 隐藏页不一定立即重绘，也必须立即解除旧控制器的回调引用。
    final currentLayer = layer;
    if (currentLayer is _BackdropSourceLayer) {
      currentLayer.onChanged = value?.changed;
    }
    if (attached) _register();
    markNeedsPaint();
  }

  Color _color;
  Color get color => _color;
  set color(Color value) {
    if (_color == value) return;
    _color = value;
    markNeedsPaint();
  }

  void _register() {
    final owner = controller;
    if (owner == null) return;
    if (owner.source != null && owner.source != this) {
      throw FlutterError(
        '同一个 LiquidGlassBackdropScope 只能有一个页面源。'
        '多个页面请分别使用作用域，或使用 LiquidGlassLayout 自动组织层级。',
      );
    }
    owner.source = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _register();
  }

  @override
  void detach() {
    if (controller?.source == this) controller?.source = null;
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (controller != null) {
      context.canvas.drawRect(offset & size, Paint()..color = color);
    }
    super.paint(context, offset);
  }

  @override
  OffsetLayer updateCompositedLayer({required OffsetLayer? oldLayer}) =>
      ((oldLayer as _BackdropSourceLayer?) ?? _BackdropSourceLayer())
        ..onChanged = controller?.changed;

  Future<ui.Image>? capture(Rect bounds, double ratio) {
    final snapshotLayer = layer;
    if (controller == null ||
        !attached ||
        snapshotLayer is! _BackdropSourceLayer ||
        !hasSize) {
      return null;
    }
    var dirty = false;
    assert(() {
      dirty = debugNeedsPaint;
      return true;
    }());
    if (dirty) return null;
    return snapshotLayer.capture(bounds, ratio);
  }
}

/// 子页面可能独立重绘，外层 RenderObject.paint 不一定执行。
/// 图层被保留时不通知，子树实际重新合成时才使背景版本失效。
class _BackdropSourceLayer extends OffsetLayer {
  VoidCallback? onChanged;
  bool _capturing = false;

  @override
  void addToScene(ui.SceneBuilder builder) {
    super.addToScene(builder);
    if (!_capturing) onChanged?.call();
  }

  Future<ui.Image> capture(Rect bounds, double ratio) {
    _capturing = true;
    try {
      // toImage 在返回 Future 前同步组装场景；此过程不能被当成新的页面变化。
      return toImage(bounds, pixelRatio: ratio);
    } finally {
      _capturing = false;
    }
  }
}

/// 合并同帧的页面重绘与导航请求；没有读者时不调度捕获。
class GlassBackdropController {
  GlassBackdropSourceBox? source;
  final _clients = <GlassBackdropClient>{};
  final _clock = Stopwatch()..start();
  var _revision = 0;
  var _scheduled = false;
  var _disposed = false;
  var _active = true;
  var _missingSourceReported = false;
  LiquidGlassCaptureQuality quality = LiquidGlassCaptureQuality.full;
  ValueChanged<FlutterErrorDetails>? _onError;

  /// 仅供失败与过期结果测试注入，不导出到公共组件 API。
  @visibleForTesting
  Future<ui.Image>? Function(GlassBackdropSourceBox, Rect, double)?
  captureOverride;

  set active(bool value) {
    if (_active == value) return;
    _active = value;
    if (value) {
      changed();
    } else {
      for (final client in _clients) {
        client._cancelWake();
      }
    }
  }

  void configure(
    LiquidGlassCaptureQuality value,
    ValueChanged<FlutterErrorDetails>? onError,
  ) {
    assert(!value.minUpdateInterval.isNegative);
    _onError = onError;
    if (quality == value) return;
    quality = value;
    for (final client in _clients) {
      client._invalidateGeometry();
    }
    schedule();
  }

  void report(Object error, [StackTrace? stack]) {
    final details = FlutterErrorDetails(
      exception: error,
      stack: stack,
      library: 'liquid_glass_vivid',
      context: ErrorDescription('生成液态玻璃背景纹理'),
    );
    if (_onError != null) {
      _onError!(details);
    } else {
      debugPrint('液态玻璃使用材质回退：$error');
    }
  }

  GlassBackdropClient createClient() {
    final client = GlassBackdropClient._(this);
    _clients.add(client);
    // 多实例共享常驻像素预算，重新计算各自的纹理分辨率。
    for (final existing in _clients) {
      existing._invalidateGeometry();
    }
    return client;
  }

  /// 相邻且同材质的表面共用一次取样和磨砂，图像以独立句柄交给各实例释放。
  /// 只在合并后减少像素总量且不降低原分辨率时合并，远处控件保持局部取样。
  bool _captureTogether(GlassBackdropClient first) {
    if (!first._needsRaw) return false;
    final group = [first];
    var area = first._captureArea;
    var pixels = area.width * area.height;
    double ratioFor(Rect bounds, int count) => capturePixelRatio(
      width: bounds.width,
      height: bounds.height,
      deviceRatio: first._ratio,
      quality: quality,
      clients: count,
    );
    var preservedRatio = ratioFor(area, _clients.length);
    for (final next in _clients) {
      if (identical(next, first) ||
          !next._needsWork ||
          !next._needsRaw ||
          next._ratio != first._ratio ||
          next._sigma != first._sigma ||
          next._maxSigma != first._maxSigma ||
          next._retry.delay(_clock.elapsed, quality.minUpdateInterval) >
              Duration.zero) {
        continue;
      }
      final nextArea = next._captureArea;
      if (!area.overlaps(nextArea)) continue;
      final combined = area.expandToInclude(nextArea);
      final sum = pixels + nextArea.width * nextArea.height;
      final nextRatio = ratioFor(nextArea, _clients.length);
      final requiredRatio = nextRatio > preservedRatio
          ? nextRatio
          : preservedRatio;
      if (combined.width * combined.height > sum ||
          ratioFor(combined, _clients.length - group.length) < requiredRatio) {
        continue;
      }
      group.add(next);
      area = combined;
      pixels = sum;
      preservedRatio = requiredRatio;
    }
    if (group.length == 1) return false;
    unawaited(
      _captureGroup(
        group,
        area,
        ratioFor(area, _clients.length - group.length + 1),
      ),
    );
    return true;
  }

  Future<void> _captureGroup(
    List<GlassBackdropClient> group,
    Rect area,
    double ratio,
  ) async {
    final page = source;
    if (page == null) return;
    final revision = _revision;
    final fillColor = page.color;
    final geometries = {for (final client in group) client: client._geometry};
    final keys = {for (final client in group) client: client._requestKey};
    final sigma = group.first._sigma;
    final bounds = Rect.fromLTRB(
      (area.left * ratio).floor() / ratio,
      (area.top * ratio).floor() / ratio,
      (area.right * ratio).ceil() / ratio,
      (area.bottom * ratio).ceil() / ratio,
    );
    for (final client in group) {
      client._busy = true;
      client._cancelWake();
      client._retry.started(_clock.elapsed);
    }
    ui.Image? raw;
    ui.Image? blurred;
    bool valid(GlassBackdropClient client) =>
        !client._disposed &&
        geometries[client] == client._geometry &&
        source == page &&
        _active;
    try {
      final pending = captureOverride != null
          ? captureOverride!(page, bounds, ratio)
          : page.capture(bounds, ratio);
      if (pending == null) {
        for (final client in group) {
          final key = keys[client]!;
          client._emptyRetries = client._emptyKey == key
              ? client._emptyRetries + 1
              : 1;
          client._emptyKey = key;
        }
        return;
      }
      final captured = await pending;
      try {
        if (!group.any(valid)) return;
        raw = await group.first._filled(captured, fillColor);
      } finally {
        captured.dispose();
      }
      if (!group.any(valid)) return;
      blurred = await group.first._blur(raw, sigma * ratio);
      for (final client in group) {
        if (!valid(client)) continue;
        client._acceptShared(
          raw,
          blurred,
          bounds,
          ratio,
          revision,
          geometries[client]!,
          sigma,
        );
      }
    } catch (error, stack) {
      var reported = false;
      for (final client in group) {
        if (client._disposed) continue;
        client._retry.failed(keys[client]!, _clock.elapsed);
        if (!reported && !client._reportedError) {
          report(error, stack);
          reported = true;
        }
        client._reportedError = true;
      }
    } finally {
      raw?.dispose();
      blurred?.dispose();
      for (final client in group) {
        client._busy = false;
      }
      if (group.any((client) => client._needsWork)) schedule();
    }
  }

  void changed() {
    _revision++;
    schedule();
  }

  void schedule() {
    if (_scheduled ||
        _disposed ||
        !_active ||
        !_clients.any((client) => client._hasVisibleReaders)) {
      return;
    }
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_disposed || !_active) return;
      if (source == null) {
        if (!_missingSourceReported) {
          _missingSourceReported = true;
          report(
            FlutterError(
              '缺少 LiquidGlassBackdrop 页面源；'
              '将页面放入 LiquidGlassBackdrop，或使用 LiquidGlassLayout。',
            ),
          );
        }
        return;
      }
      _missingSourceReported = false;
      for (final client in List.of(_clients)) {
        client._queue();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void dispose() {
    _disposed = true;
    _clock.stop();
    for (final client in List.of(_clients)) {
      client.dispose();
    }
    _clients.clear();
  }
}

/// 页面图与材质各自记录成功版本：改变磨砂强度复用原图，不作废进行中的页面捕获。
class GlassBackdropClient extends ChangeNotifier {
  GlassBackdropClient._(this.controller);
  final GlassBackdropController controller;
  final _retry = CaptureRetryPolicy();
  Rect? _requested;
  double _ratio = 1;
  double _sigma = 0;
  double _maxSigma = 14.8;
  double _capturedRatio = 1;
  int _geometry = 0;
  int _completedGeometry = -1;
  int _completedRevision = -1;
  double _completedSigma = -1;
  bool _busy = false;
  bool _disposed = false;
  bool _reportedError = false;
  Object? _emptyKey;
  int _emptyRetries = 0;
  Timer? _wake;
  final _readers = <RenderBox>{};
  bool get _hasVisibleReaders => _readers.any((reader) {
    RenderObject? node = reader;
    while (node != null) {
      if (node is RenderOffstage && node.offstage) return false;
      if (node is RenderOpacity && node.opacity == 0) return false;
      if (node is RenderAnimatedOpacity && node.opacity.value == 0) {
        return false;
      }
      final parent = node.parent;
      if (parent is RenderIndexedStack) {
        RenderBox? selected = parent.firstChild;
        for (var i = 0; i < (parent.index ?? -1) && selected != null; i++) {
          selected = (selected.parentData! as StackParentData).nextSibling;
        }
        if (parent.index == null || !identical(selected, node)) return false;
      }
      node = parent;
    }
    return reader.attached;
  });
  ui.Image? raw;
  ui.Image? blurred;
  Rect bounds = Rect.zero;

  Rect get _captureArea => _requested!.inflate(8 + _maxSigma * 3);

  /// 结果状态与通知由实例自行提交；共享图像只增加句柄，不复制底层像素。
  void _acceptShared(
    ui.Image nextRaw,
    ui.Image nextBlurred,
    Rect region,
    double ratio,
    int revision,
    int geometry,
    double sigma,
  ) {
    final oldRaw = raw;
    final oldBlurred = blurred;
    raw = nextRaw.clone();
    blurred = nextBlurred.clone();
    bounds = region;
    _capturedRatio = ratio;
    _completedRevision = revision;
    _completedGeometry = geometry;
    _completedSigma = sigma;
    _reportedError = false;
    _emptyRetries = 0;
    _emptyKey = null;
    _retry.succeeded();
    notifyListeners();
    oldRaw?.dispose();
    oldBlurred?.dispose();
  }

  Object get _requestKey => (controller._revision, _geometry, _sigma);
  bool get _needsRaw =>
      raw == null ||
      _completedRevision != controller._revision ||
      _completedGeometry != _geometry;
  bool get _needsWork =>
      !_disposed &&
      !_busy &&
      controller._active &&
      _requested != null &&
      _hasVisibleReaders &&
      (_needsRaw || blurred == null || _completedSigma != _sigma) &&
      _retry.allows(_requestKey) &&
      !(_emptyKey == _requestKey && _emptyRetries >= 2);

  void _invalidateGeometry() {
    _geometry++;
  }

  void request(Rect surface, double ratio, double sigma, double maxSigma) {
    final required = surface.inflate(32);
    final covered =
        !bounds.isEmpty &&
        bounds.deflate(maxSigma * 3).contains(required.topLeft) &&
        bounds.deflate(maxSigma * 3).contains(required.bottomRight);
    if (_requested == null || !covered || _ratio != ratio) {
      if (_requested != required || _ratio != ratio) {
        _requested = required;
        _ratio = ratio;
        _maxSigma = maxSigma;
        _geometry++;
      }
    }
    _sigma = sigma;
    if (_needsWork) controller.schedule();
  }

  void _cancelWake() {
    _wake?.cancel();
    _wake = null;
  }

  void _queue() {
    if (!_needsWork) return;
    final delay = _retry.delay(
      controller._clock.elapsed,
      controller.quality.minUpdateInterval,
    );
    if (delay > Duration.zero) {
      _wake ??= Timer(delay, () {
        _wake = null;
        controller.schedule();
      });
    } else {
      _cancelWake();
      if (!controller._captureTogether(this)) unawaited(_capture());
    }
  }

  Future<ui.Image> _filled(ui.Image image, Color color) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawColor(color, BlendMode.src);
    canvas.drawImage(image, Offset.zero, Paint());
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(image.width, image.height);
    } finally {
      picture.dispose();
    }
  }

  Future<ui.Image> _blur(ui.Image image, double sigma) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.saveLayer(
      null,
      Paint()..imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
    );
    canvas.drawImage(image, Offset.zero, Paint());
    canvas.restore();
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(image.width, image.height);
    } finally {
      picture.dispose();
    }
  }

  Future<void> _capture() async {
    final source = controller.source;
    if (!_needsWork || source == null) return;
    _busy = true;
    _retry.started(controller._clock.elapsed);
    final revision = controller._revision;
    final geometry = _geometry;
    final key = _requestKey;
    final needsRaw = _needsRaw;
    // 预留最大磨砂余量，通透感改变时不用重新截取同一份页面。
    final requestedBounds = _captureArea;
    final ratio = needsRaw
        ? capturePixelRatio(
            width: requestedBounds.width,
            height: requestedBounds.height,
            deviceRatio: _ratio,
            quality: controller.quality,
            clients: controller._clients.length,
          )
        : _capturedRatio;
    final captureBounds = needsRaw
        ? Rect.fromLTRB(
            (requestedBounds.left * ratio).floor() / ratio,
            (requestedBounds.top * ratio).floor() / ratio,
            (requestedBounds.right * ratio).ceil() / ratio,
            (requestedBounds.bottom * ratio).ceil() / ratio,
          )
        : bounds;
    final fillColor = source.color;
    ui.Image? nextRaw;
    ui.Image? nextBlurred;
    try {
      if (needsRaw) {
        final pending = controller.captureOverride != null
            ? controller.captureOverride!(source, captureBounds, ratio)
            : source.capture(captureBounds, ratio);
        if (pending == null) {
          _emptyRetries = _emptyKey == key ? _emptyRetries + 1 : 1;
          _emptyKey = key;
          return;
        }
        final captured = await pending;
        try {
          if (_disposed ||
              geometry != _geometry ||
              source != controller.source ||
              !controller._active) {
            return;
          }
          nextRaw = await _filled(captured, fillColor);
        } finally {
          captured.dispose();
        }
      }
      // 使用捕获完成时的最新材质；后续微调不丢弃本次成功结果，接续生成下一份即可。
      if (_disposed ||
          geometry != _geometry ||
          source != controller.source ||
          !controller._active) {
        return;
      }
      final sigma = _sigma;
      nextBlurred = await _blur(nextRaw ?? raw!, sigma * ratio);
      if (_disposed || geometry != _geometry || source != controller.source) {
        return;
      }
      final oldRaw = needsRaw ? raw : null;
      final oldBlurred = blurred;
      if (needsRaw) {
        raw = nextRaw;
        nextRaw = null;
        bounds = captureBounds;
        _capturedRatio = ratio;
        _completedRevision = revision;
        _completedGeometry = geometry;
      }
      blurred = nextBlurred;
      nextBlurred = null;
      _completedSigma = sigma;
      _reportedError = false;
      _emptyRetries = 0;
      _emptyKey = null;
      _retry.succeeded();
      notifyListeners();
      oldRaw?.dispose();
      oldBlurred?.dispose();
    } catch (error, stack) {
      if (!_disposed) {
        _retry.failed(key, controller._clock.elapsed);
        if (!_reportedError) {
          _reportedError = true;
          controller.report(error, stack);
        }
      }
    } finally {
      nextRaw?.dispose();
      nextBlurred?.dispose();
      _busy = false;
      if (_needsWork) controller.schedule();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cancelWake();
    controller._clients.remove(this);
    if (!controller._disposed) {
      for (final other in controller._clients) {
        other._invalidateGeometry();
      }
      controller.schedule();
    }
    raw?.dispose();
    blurred?.dispose();
    raw = null;
    blurred = null;
    super.dispose();
  }
}

/// 在普通 Canvas 上执行同一背景折射程序，输入取自页面源，不依赖 ImageFilter.shader。
class TextureGlassLayer extends SingleChildRenderObjectWidget {
  const TextureGlassLayer({
    super.key,
    required this.client,
    required this.shader,
    required this.lens,
    required this.strength,
    required this.dark,
    required this.tint,
    required this.clear,
    required this.pixelRatio,
    required super.child,
  });
  final GlassBackdropClient client;
  final ui.FragmentShader shader;
  final Rect lens;
  final double strength;
  final bool dark;
  final double tint;
  final bool clear;
  final double pixelRatio;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      TextureGlassBox(this);

  @override
  void updateRenderObject(BuildContext context, TextureGlassBox renderObject) =>
      renderObject.update(this);
}

class TextureGlassBox extends RenderProxyBox {
  TextureGlassBox(this.config);
  TextureGlassLayer config;

  void update(TextureGlassLayer next) {
    if (attached && config.client != next.client) {
      config.client.removeListener(markNeedsPaint);
      config.client._readers.remove(this);
      next.client.addListener(markNeedsPaint);
      next.client._readers.add(this);
    }
    config = next;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    config.client.addListener(markNeedsPaint);
    config.client._readers.add(this);
  }

  @override
  void detach() {
    config.client.removeListener(markNeedsPaint);
    config.client._readers.remove(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final client = config.client;
    final source = client.controller.source;
    if (source == null || !source.attached || !source.hasSize || size.isEmpty) {
      if (source == null) client.controller.schedule();
      super.paint(context, offset);
      return;
    }
    final toSource = getTransformTo(source);
    final surface = MatrixUtils.transformRect(
      toSource,
      Rect.fromLTWH(16, 16, size.width - 32, size.height - 32),
    );
    final scale = surface.width / (size.width - 32);
    client.request(
      surface,
      config.pixelRatio,
      (.8 + 14 * config.tint * config.tint) * scale,
      14.8 * scale,
    );
    final image = config.clear ? client.raw : client.blurred;
    if (image == null) {
      super.paint(context, offset);
      return;
    }
    final localSurface = surface.shift(-client.bounds.topLeft);
    final localSize = Size(size.width - 32, size.height - 32);
    config.shader
      ..setFloat(0, client.bounds.width)
      ..setFloat(1, client.bounds.height)
      ..setFloat(2, localSurface.left)
      ..setFloat(3, localSurface.top)
      ..setFloat(4, localSurface.width)
      ..setFloat(5, localSurface.height)
      ..setFloat(6, config.lens.center.dx / localSize.width)
      ..setFloat(7, config.lens.center.dy / localSize.height)
      ..setFloat(8, config.lens.width / localSize.width)
      ..setFloat(9, config.lens.height / localSize.height)
      ..setFloat(10, config.strength)
      ..setFloat(11, config.dark ? 1 : 0)
      ..setFloat(12, config.clear ? 0 : config.tint.clamp(0.0, 1.0))
      ..setFloat(13, config.clear ? 1 : 0)
      ..setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
    final canvas = context.canvas;
    canvas.save();
    canvas.translate(offset.dx, offset.dy);
    canvas.transform(source.getTransformTo(this).storage);
    canvas.translate(client.bounds.left, client.bounds.top);
    canvas.drawRect(
      Offset.zero & client.bounds.size,
      Paint()..shader = config.shader,
    );
    canvas.restore();
  }
}
