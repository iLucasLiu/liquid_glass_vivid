import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'material_compat.dart';
import 'content_texture_cache.dart';
import 'shader_programs.dart';
import 'navigation_metrics.dart';
import 'backdrop_source.dart';

/// 外壳采样页面，透镜另行折射强调色内容；两者均不使用原生平台视图。
class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    required this.lens,
    this.active = false,
    this.lensChild,
    this.contentRevision,
    this.materialProgress,
    this.tint = .25,
    this.lensItemCount = 0,
    this.lensHasLabels = true,
    this.lensIconExtent = 20,
  }) : assert(tint >= 0 && tint <= 1);

  final Widget child;
  final Rect lens;

  /// 0 为清透，1 为更着色、磨砂的底板；透镜独立保持清透。
  final double tint;
  final bool active;

  /// 导航用同一材质进度协调移动和收尾，避免先出现磨砂目标再滑动。
  final double? materialProgress;

  /// 与按钮布局一致的纯绘制副本，不承载点击或语义。
  final Widget? lensChild;

  /// 自定义绘制内容原地变化时递增；省略时按 lensChild 身份判断。
  /// 这是纯绘制副本，不支持自动捕获任意 StatefulWidget 的内部动画。
  final Object? contentRevision;

  /// 导航内容按项校正取景位置，零表示普通内容，沿用整体折射。
  final int lensItemCount;

  /// 与导航字形布局保持一致，确定每项图标的取景锚点。
  final bool lensHasLabels;

  /// 图标的逻辑尺寸，用于将显露时机统一到实际覆盖比例。
  final double lensIconExtent;

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface>
    with SingleTickerProviderStateMixin {
  double get _tint => widget.tint.isFinite ? widget.tint.clamp(0.0, 1.0) : .25;
  ui.FragmentShader? _backgroundShader;
  GlassBackdropController? _backdropController;
  GlassBackdropClient? _backdropClient;
  ui.FragmentShader? _edgeShader;
  ui.FragmentShader? _contentShader;
  // 两种互补材质共用绘制前的页面，防止后层再次折射前层已经变形的影像。
  final _backdropKey = BackdropKey();
  late final AnimationController _press;
  final _sourceKey = GlobalKey();
  late final ContentTextureCache<ui.Image> _contentCache;
  bool _loadingContent = false;
  bool get _needsContent => !widget.lens.isEmpty && widget.lensChild != null;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(vsync: this, value: widget.active ? 1 : 0);
    _contentCache = ContentTextureCache<ui.Image>(
      schedule: (capture) {
        WidgetsBinding.instance.addPostFrameCallback((_) => capture());
        // 从帧尾请求重试时也要有下一帧；隐藏边界最多补一帧，不持续刷新。
        WidgetsBinding.instance.ensureVisualUpdate();
      },
      capture: (pixelRatio) {
        final boundary = _sourceKey.currentContext?.findRenderObject();
        if (boundary is! RenderRepaintBoundary || !boundary.hasSize) {
          return null;
        }
        var needsPaint = false;
        // 此调试属性在 Release 中未初始化，只能在断言内读取。
        assert(() {
          needsPaint = boundary.debugNeedsPaint;
          return true;
        }());
        if (needsPaint) return null;
        return boundary.toImageSync(pixelRatio: pixelRatio);
      },
      onChanged: () {
        if (mounted) setState(() {});
      },
      release: (image) => image.dispose(),
      onError: (error, _) => debugPrint('液态玻璃内容纹理生成失败：$error'),
    );
    if (_needsContent) _loadContentShader();
    _loadBackgroundShader();
  }

  /// 背景滤镜失败不能使本来可用的前景折射一起失效。
  Future<void> _loadBackgroundShader() async {
    try {
      final program = await LiquidGlassShaders.loadBackground();
      if (!mounted) return;
      setState(() {
        _backgroundShader ??= program.fragmentShader();
        // 普通按钮没有导航透镜，不创建窄边专用的着色器实例。
        if (!widget.lens.isEmpty) _edgeShader ??= program.fragmentShader();
      });
    } catch (error) {
      debugPrint('液态玻璃背景加载失败，使用磨砂回退：$error');
    }
  }

  Future<void> _loadContentShader() async {
    if (_loadingContent || _contentShader != null) return;
    _loadingContent = true;
    try {
      final program = await LiquidGlassShaders.loadContent();
      if (!mounted) return;
      setState(() => _contentShader = program.fragmentShader());
    } catch (error) {
      debugPrint('液态玻璃前景加载失败，使用缩放回退：$error');
    } finally {
      _loadingContent = false;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = glassBackdropControllerOf(context);
    if (controller != _backdropController) {
      _backdropClient?.dispose();
      _backdropController = controller;
      _backdropClient = controller?.createClient();
    }
  }

  @override
  void didUpdateWidget(LiquidGlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 自定义表面可以在运行中增加透镜，按需补齐资源而不重建页面状态。
    if (_needsContent) _loadContentShader();
    if (!widget.lens.isEmpty && oldWidget.lens.isEmpty) {
      _loadBackgroundShader();
    }
    if (widget.materialProgress == null && widget.active != oldWidget.active) {
      // 松手后短暂保留亮边，再褪去色散，避免突然切回灰色底板。
      _press.animateTo(
        widget.active ? 1 : 0,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Duration(milliseconds: widget.active ? 150 : 440),
        curve: widget.active
            ? Curves.easeOutCubic
            : const Interval(.20, 1, curve: Curves.easeOutCubic),
      );
    }
  }

  @override
  void dispose() {
    _press.dispose();
    _contentCache.dispose();
    _backdropClient?.dispose();
    _backgroundShader?.dispose();
    _edgeShader?.dispose();
    _contentShader?.dispose();
    super.dispose();
  }

  /// 两层共用原始输入，清透层铺底、磨砂层按壳边渐入，通透感只传给底板。
  Widget _backdropLayer({
    required CustomClipper<Path> clipper,
    required ui.FragmentShader? shader,
    required double pixelRatio,
    required double blurSigma,
    required Color color,
  }) {
    final blur = ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma);
    final client = _backdropClient;
    final texture = shader != null && client != null;
    final filter = shader == null || texture
        ? blur
        : blurSigma == 0
        ? ui.ImageFilter.shader(shader)
        : ui.ImageFilter.compose(
            outer: ui.ImageFilter.shader(shader),
            inner: blur,
          );
    Widget layer = BackdropFilter(
      backdropGroupKey: _backdropKey,
      filter: filter,
      child: ColoredBox(color: color),
    );
    if (texture) {
      layer = TextureGlassLayer(
        client: client,
        shader: shader,
        lens: widget.lens,
        strength: MediaQuery.highContrastOf(context)
            ? 0
            : (widget.materialProgress ?? _press.value),
        dark: Theme.of(context).brightness == Brightness.dark,
        tint: _tint,
        clear: blurSigma == 0,
        pixelRatio: pixelRatio,
        child: layer,
      );
    } else {
      layer = _GlassCoordinates(
        shader: shader,
        inset: 16,
        pixelRatio: pixelRatio,
        child: layer,
      );
    }
    return Positioned(
      left: -16,
      right: -16,
      top: -16,
      bottom: -16,
      child: ClipPath(clipper: clipper, child: layer),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    return AnimatedBuilder(
      animation: _press,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          if (!constraints.hasBoundedWidth ||
              !constraints.hasBoundedHeight ||
              constraints.maxWidth <= 0 ||
              constraints.maxHeight <= 0) {
            return const SizedBox.shrink();
          }
          final size = constraints.biggest;
          final strength = highContrast
              ? 0.0
              : (widget.materialProgress ?? _press.value);
          final backgroundAvailable =
              ui.ImageFilter.isShaderFilterSupported || _backdropClient != null;
          final background = highContrast || !backgroundAvailable
              ? null
              : _backgroundShader;
          final content = highContrast ? null : _contentShader;
          if (content != null && widget.lensChild != null) {
            _contentCache.request((
              widget.contentRevision ?? widget.lensChild!,
              size,
              MediaQuery.textScalerOf(context),
              MediaQuery.boldTextOf(context),
              Theme.of(context),
              DefaultTextStyle.of(context).style,
              IconTheme.of(context),
              Directionality.of(context),
              Localizations.maybeLocaleOf(context),
            ), MediaQuery.devicePixelRatioOf(context));
          }
          final edge = highContrast || !backgroundAvailable
              ? null
              : _edgeShader;
          final vertical = size.height > size.width;
          final crossSize = vertical ? widget.lens.width : widget.lens.height;
          // 壳边内侧留出少量采样余量，避免清透与磨砂的拼接正好切开折射轮廓。
          final edgeWidth = highContrast
              ? 0.0
              : (crossSize - size.shortestSide).clamp(0.0, 8.0) +
                    1.5 * size.shortestSide / 64 * strength;
          for (final shader in [background, edge]) {
            if (shader == null) continue;
            shader
              ..setFloat(6, widget.lens.center.dx / size.width)
              ..setFloat(7, widget.lens.center.dy / size.height)
              ..setFloat(8, widget.lens.width / size.width)
              ..setFloat(9, widget.lens.height / size.height)
              ..setFloat(10, strength)
              ..setFloat(11, dark ? 1 : 0)
              ..setFloat(12, identical(shader, edge) ? 0 : _tint)
              ..setFloat(13, identical(shader, edge) ? 1 : 0);
          }
          final scale = 1 + .13 * strength;
          final magnification = Matrix4.diagonal3Values(scale, scale, 1)
            ..setTranslationRaw(
              widget.lens.center.dx * (1 - scale),
              widget.lens.center.dy * (1 - scale),
              0,
            );
          final radius = BorderRadius.circular(size.shortestSide / 2);
          const overflow = 16.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? .12 : .055),
                  blurRadius: 22,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                // 清透折射先铺底；磨砂底板随后沿真实内收壳边渐入，避免裁出内层卡片。
                if (edgeWidth > 0)
                  _backdropLayer(
                    clipper: edge != null
                        ? _GlassSilhouette(widget.lens, overflow)
                        : _ClearEdgeClipper(widget.lens, edgeWidth, vertical),
                    shader: edge,
                    pixelRatio: MediaQuery.devicePixelRatioOf(context),
                    blurSigma: 0,
                    color: Colors.transparent,
                  ),
                _backdropLayer(
                  clipper: background != null
                      ? _GlassSilhouette(widget.lens, overflow)
                      : _GlassSilhouette(
                          widget.lens,
                          overflow,
                          edgeWidth: edgeWidth,
                          vertical: vertical,
                        ),
                  shader: background,
                  pixelRatio: MediaQuery.devicePixelRatioOf(context),
                  blurSigma: .8 + 14 * _tint * _tint,
                  color: scheme.surface.withValues(
                    alpha: highContrast
                        ? .96
                        : (background == null ? .025 + .65 * _tint * _tint : 0),
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: _GlassHighlights(
                      lens: widget.lens,
                      strength: strength,
                      dark: dark,
                      highContrast: highContrast,
                      sampledBorder: background != null,
                    ),
                  ),
                ),
                if (widget.lensChild == null)
                  widget.child
                else ...[
                  // 仅裁剪绘制，不裁剪命中区域；按在透镜上仍能开始拖动。
                  _OutsideLens(lens: widget.lens, child: widget.child),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: ClipPath(
                          clipper: _LensClipper(widget.lens),
                          child:
                              content != null &&
                                  _contentCache.value != null &&
                                  strength > 0
                              ? CustomPaint(
                                  painter: _GlassLensPainter(
                                    shader: content,
                                    image: _contentCache.value!,
                                    lens: widget.lens,
                                    strength: strength,
                                    dark: dark,
                                    itemCount: widget.lensItemCount,
                                    hasLabels: widget.lensHasLabels,
                                    iconExtent: widget.lensIconExtent,
                                  ),
                                )
                              : Transform(
                                  transform: magnification,
                                  child: widget.lensChild!,
                                ),
                        ),
                      ),
                    ),
                  ),
                ],
                if (content != null && widget.lensChild != null)
                  Positioned(
                    left: -10000,
                    top: -10000,
                    width: size.width,
                    height: size.height,
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: RepaintBoundary(
                          key: _sourceKey,
                          child: widget.lensChild!,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 用完整纹理直接绘制透镜，输入坐标固定，拖动不会依赖局部滤镜裁剪。
class _GlassLensPainter extends CustomPainter {
  const _GlassLensPainter({
    required this.shader,
    required this.image,
    required this.lens,
    required this.strength,
    required this.dark,
    required this.itemCount,
    required this.hasLabels,
    required this.iconExtent,
  });
  final ui.FragmentShader shader;
  final ui.Image image;
  final Rect lens;
  final double strength;
  final bool dark;
  final int itemCount;
  final bool hasLabels;
  final double iconExtent;
  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, 0)
      ..setFloat(3, 0)
      ..setFloat(4, size.width)
      ..setFloat(5, size.height)
      ..setFloat(6, lens.center.dx / size.width)
      ..setFloat(7, lens.center.dy / size.height)
      ..setFloat(8, lens.width / size.width)
      ..setFloat(9, lens.height / size.height)
      ..setFloat(10, strength)
      ..setFloat(11, dark ? 1 : 0)
      ..setFloat(12, itemCount.toDouble())
      ..setFloat(13, hasLabels ? 1 : 0)
      ..setFloat(14, iconExtent)
      ..setFloat(15, NavigationMetrics.inset)
      ..setFloat(16, NavigationMetrics.iconLabelOffset)
      // 折射后的坐标通常落在像素之间，线性插值避免最近邻把笔画拉成台阶。
      ..setImageSampler(0, image, filterQuality: ui.FilterQuality.low);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_GlassLensPainter old) =>
      image != old.image ||
      lens != old.lens ||
      strength != old.strength ||
      dark != old.dark ||
      itemCount != old.itemCount ||
      hasLabels != old.hasLabels ||
      iconExtent != old.iconExtent ||
      shader != old.shader;
}

/// 外壳上下同色同细，圆弧从最淡接头渐变至略深尖端；透镜只保留内缘细光。
class _GlassHighlights extends CustomPainter {
  const _GlassHighlights({
    required this.lens,
    required this.strength,
    required this.dark,
    required this.highContrast,
    required this.sampledBorder,
  });
  final Rect lens;
  final double strength;
  final bool dark;
  final bool highContrast;
  final bool sampledBorder;

  void _paintShell(Canvas canvas, Size size, {double opacity = 1}) {
    final radius = size.height / 2;
    final outline = dark ? Colors.white : const Color(0xFF616860);
    final faint = outline.withValues(
      alpha: (highContrast ? .23 : .085) * opacity,
    );
    final normal = outline.withValues(
      alpha: (highContrast ? .35 : .125) * opacity,
    );
    final tip = outline.withValues(alpha: (highContrast ? .42 : .16) * opacity);
    final straight = Rect.fromLTRB(radius, 0, size.width - radius, size.height);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .55;
    if (straight.width > 0) {
      paint.shader = LinearGradient(
        // 加长接头两侧渐变，并让接头处保持相同透明度，避免突然变细。
        colors: [faint, faint, normal, normal, faint, faint],
        stops: const [0, .025, .18, .82, .975, 1],
      ).createShader(straight);
      canvas.drawLine(
        Offset(radius, .5),
        Offset(size.width - radius, .5),
        paint,
      );
      canvas.drawLine(
        Offset(radius, size.height - .5),
        Offset(size.width - radius, size.height - .5),
        paint,
      );
    }
    final left = Rect.fromLTWH(.5, .5, size.height - 1, size.height - 1);
    final right = left.shift(Offset(size.width - size.height, 0));
    paint.shader = SweepGradient(
      startAngle: 0,
      endAngle: math.pi,
      transform: const GradientRotation(math.pi / 2),
      colors: [faint, faint, tip, faint, faint],
      stops: const [0, .08, .5, .92, 1],
    ).createShader(left);
    canvas.drawArc(left, math.pi / 2, math.pi, false, paint);
    paint.shader = SweepGradient(
      startAngle: 0,
      endAngle: math.pi,
      transform: const GradientRotation(-math.pi / 2),
      colors: [faint, faint, tip, faint, faint],
      stops: const [0, .08, .5, .92, 1],
    ).createShader(right);
    canvas.drawArc(right, -math.pi / 2, math.pi, false, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    void shell({double opacity = 1}) {
      if (size.height > size.width) {
        canvas.save();
        canvas.translate(size.width, 0);
        canvas.rotate(math.pi / 2);
        _paintShell(canvas, Size(size.height, size.width), opacity: opacity);
        canvas.restore();
      } else {
        _paintShell(canvas, size, opacity: opacity);
      }
    }

    // 透镜内的真实壳边逐渐让位给 shader 的收窄映像，不留下原位置的双线。
    final lensPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(lens, Radius.circular(lens.shortestSide / 2)),
      );
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect((Offset.zero & size).inflate(20)),
        lensPath,
      ),
    );
    shell();
    canvas.restore();
    if (strength < 1) {
      canvas.save();
      canvas.clipPath(lensPath);
      shell(opacity: 1 - strength);
      canvas.restore();
    }
    final bubble = RRect.fromRectAndRadius(
      lens,
      Radius.circular(lens.shortestSide / 2),
    );
    final paint = Paint();
    if (strength > 0) {
      canvas.drawShadow(
        Path()..addRRect(bubble),
        Colors.black.withValues(alpha: .09 * strength),
        3,
        false,
      );
    }
    // 静态保留灰色选中底板；按压随材质进度褪去，松手后连续恢复。
    canvas.drawRRect(
      bubble,
      paint
        ..color = (dark ? Colors.white : Colors.black).withValues(
          alpha: highContrast ? .20 : .081 * (1 - strength),
        ),
    );
    if (strength > 0) {
      // 支持着色器时主要轮廓来自真实内容，仅叠少量白色柔光；其余后端保留白边回退。
      canvas.drawRRect(
        bubble.deflate(.65),
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = .85
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .35)
          ..color = Colors.white.withValues(
            alpha: (sampledBorder ? .10 : .45) * strength,
          ),
      );
      if (!sampledBorder) {
        canvas.drawRRect(
          bubble.deflate(1.45),
          paint
            ..strokeWidth = .7
            ..color = Colors.white.withValues(alpha: .24 * strength),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GlassHighlights oldDelegate) =>
      lens != oldDelegate.lens ||
      strength != oldDelegate.strength ||
      dark != oldDelegate.dark ||
      sampledBorder != oldDelegate.sampledBorder ||
      highContrast != oldDelegate.highContrast;
}

/// 背景滤镜纹理可能覆盖整屏，uniform 必须使用外壳真实绘制坐标。
class _GlassCoordinates extends SingleChildRenderObjectWidget {
  const _GlassCoordinates({
    required this.shader,
    required this.pixelRatio,
    required this.inset,
    required super.child,
  });
  final ui.FragmentShader? shader;
  final double pixelRatio;
  final double inset;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _GlassCoordinatesBox(shader, pixelRatio, inset);
  @override
  void updateRenderObject(
    BuildContext context,
    _GlassCoordinatesBox renderObject,
  ) {
    renderObject
      ..shader = shader
      ..pixelRatio = pixelRatio
      ..inset = inset
      ..markNeedsPaint();
  }
}

class _GlassCoordinatesBox extends RenderProxyBox {
  _GlassCoordinatesBox(this.shader, this.pixelRatio, this.inset);
  ui.FragmentShader? shader;
  double pixelRatio;
  double inset;
  @override
  void paint(PaintingContext context, Offset offset) {
    final topLeft = localToGlobal(Offset(inset, inset)) * pixelRatio;
    final bottomRight =
        localToGlobal(Offset(size.width - inset, size.height - inset)) *
        pixelRatio;
    final origin = topLeft;
    shader
      ?..setFloat(2, origin.dx)
      ..setFloat(3, origin.dy)
      ..setFloat(4, bottomRight.dx - topLeft.dx)
      ..setFloat(5, bottomRight.dy - topLeft.dy);
    super.paint(context, offset);
  }
}

/// 视觉上挖掉透镜内的灰色字形，命中测试继续交给完整按钮。
class _OutsideLens extends SingleChildRenderObjectWidget {
  const _OutsideLens({required this.lens, required super.child});
  final Rect lens;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _OutsideLensBox(lens);
  @override
  void updateRenderObject(BuildContext context, _OutsideLensBox renderObject) {
    renderObject
      ..lens = lens
      ..markNeedsPaint();
  }
}

class _OutsideLensBox extends RenderProxyBox {
  _OutsideLensBox(this.lens);
  Rect lens;
  @override
  void paint(PaintingContext context, Offset offset) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(
        RRect.fromRectAndRadius(lens, Radius.circular(lens.shortestSide / 2)),
      );
    context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      path,
      super.paint,
    );
  }
}

class _LensClipper extends CustomClipper<Path> {
  const _LensClipper(this.lens);
  final Rect lens;
  @override
  Path getClip(Size size) => Path()
    ..addRRect(
      RRect.fromRectAndRadius(lens, Radius.circular(lens.shortestSide / 2)),
    );
  @override
  bool shouldReclip(_LensClipper oldClipper) => lens != oldClipper.lens;
}

class _GlassSilhouette extends CustomClipper<Path> {
  const _GlassSilhouette(
    this.lens,
    this.inset, {
    this.edgeWidth = 0,
    this.vertical = false,
  });
  final Rect lens;
  final double inset;
  final double edgeWidth;
  final bool vertical;
  @override
  Path getClip(Size size) {
    final shell = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(
        RRect.fromRectAndRadius(shell, Radius.circular(shell.shortestSide / 2)),
      ),
      Path()..addRRect(
        RRect.fromRectAndRadius(
          lens.shift(Offset(inset, inset)),
          Radius.circular(lens.shortestSide / 2),
        ),
      ),
    );
    return edgeWidth > 0
        ? Path.combine(
            PathOperation.difference,
            shape,
            _clearEdgePath(
              lens.shift(Offset(inset, inset)),
              shell,
              edgeWidth,
              vertical,
            ),
          )
        : shape;
  }

  @override
  bool shouldReclip(_GlassSilhouette oldClipper) =>
      lens != oldClipper.lens ||
      inset != oldClipper.inset ||
      edgeWidth != oldClipper.edgeWidth ||
      vertical != oldClipper.vertical;
}

/// 仅外壳内收后真正露出的部分独立清透，高亮描边不能在底板上挖洞。
Path _clearEdgePath(Rect lens, Rect shell, double width, bool vertical) {
  final lensPath = Path()
    ..addRRect(
      RRect.fromRectAndRadius(lens, Radius.circular(lens.shortestSide / 2)),
    );
  final bulge = math.max(
    0.0,
    ((vertical ? lens.width : lens.height) - shell.shortestSide) / 2,
  );
  // 回退后端也按整条外壳内收，保留底板贯穿滑块两侧，不能裁成小胶囊。
  final inset = (width - bulge).clamp(0.0, shell.shortestSide / 2 - .5);
  final innerShell = shell.deflate(inset);
  final exposed = Path.combine(
    PathOperation.difference,
    lensPath,
    Path()..addRRect(
      RRect.fromRectAndRadius(
        innerShell,
        Radius.circular(innerShell.shortestSide / 2),
      ),
    ),
  );
  return exposed;
}

class _ClearEdgeClipper extends CustomClipper<Path> {
  const _ClearEdgeClipper(this.lens, this.width, this.vertical);
  final Rect lens;
  final double width;
  final bool vertical;
  @override
  Path getClip(Size size) => _clearEdgePath(
    lens.shift(const Offset(16, 16)),
    Rect.fromLTWH(16, 16, size.width - 32, size.height - 32),
    width,
    vertical,
  );
  @override
  bool shouldReclip(_ClearEdgeClipper old) =>
      lens != old.lens || width != old.width || vertical != old.vertical;
}
