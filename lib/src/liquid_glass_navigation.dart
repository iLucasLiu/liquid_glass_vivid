import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'material_compat.dart';
import 'liquid_glass_surface.dart';
import 'navigation_metrics.dart';

// 字形和取景共用尺寸，显露时机按图标覆盖比例计算。
const double _destinationIconExtent = NavigationMetrics.iconExtent;

/// 无业务依赖的导航数据，保留双图标参数以兼容已有调用。
class LiquidGlassDestination {
  const LiquidGlassDestination({
    required this.label,
    required this.icon,
    this.selectedIcon,
  });
  final String label;
  final IconData icon;
  final IconData? selectedIcon;

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassDestination &&
      label == other.label &&
      icon == other.icon &&
      selectedIcon == other.selectedIcon;

  @override
  int get hashCode => Object.hash(label, icon, selectedIcon);
}

/// 拖动仅预览，松手提交；首次到位即恢复磨砂，与弹性收尾并行。
class LiquidGlassNavigation extends StatefulWidget {
  const LiquidGlassNavigation({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    this.axis = Axis.horizontal,
    this.showLabels = true,
    this.tint = .25,
    this.selectionColor,
    this.unselectedColor,
    this.labelStyle,
    this.enableFeedback = true,
  }) : assert(tint >= 0 && tint <= 1),
       assert(destinations.length > 1),
       assert(selectedIndex >= 0 && selectedIndex < destinations.length);
  final List<LiquidGlassDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// 0 为清透，1 为更着色、磨砂的底板；透镜独立保持清透。
  final double tint;
  final Axis axis;
  final bool showLabels;

  /// 默认使用主题强调色；宿主可显式传入品牌色。
  final Color? selectionColor;

  /// 省略时沿用当前深浅主题默认颜色。
  final Color? unselectedColor;

  /// 文字样式与两份绘制内容同步，颜色由选中与未选中颜色控制。
  final TextStyle? labelStyle;
  final bool enableFeedback;

  @override
  State<LiquidGlassNavigation> createState() => _LiquidGlassNavigationState();
}

class _LiquidGlassNavigationState extends State<LiquidGlassNavigation>
    with TickerProviderStateMixin {
  static const double _inset = NavigationMetrics.inset;
  late final AnimationController _travel;
  late final AnimationController _material;
  double _pointerOffset = 0;
  double? _from;
  double? _to;
  final Map<(LiquidGlassDestination, bool, Color), Widget> _glyphs = {};
  int? _lensContentKey;
  Widget? _lensContent;
  Object? _buttonsKey;
  Widget? _buttons;
  Object? _glyphEnvironment;
  int? _feedbackIndex;
  bool _pressed = false;
  bool _frosting = false;
  double _dragShift = 0;
  Offset? _pointerOrigin;
  int? _activePointer;
  final Set<int> _secondaryPointers = {};
  int? _expectedIndex;
  int _generation = 0;
  bool _pointerCancelled = false;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    _travel = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    )..addListener(_tick);
    _material = AnimationController(vsync: this)..addListener(_tick);
  }

  void _tick() {
    if (mounted && _active) setState(() {});
  }

  @override
  void deactivate() {
    // 子手势识别器会在父 State 停用后才取消，不能再读取该上下文或提交选择。
    _active = false;
    _generation++;
    _travel.stop();
    _material.stop();
    _pressed = false;
    _frosting = false;
    _pointerCancelled = true;
    _activePointer = null;
    _pointerOrigin = null;
    _secondaryPointers.clear();
    _pointerOffset = 0;
    _dragShift = 0;
    _from = null;
    _to = null;
    _expectedIndex = null;
    _material.value = 0;
    _travel.value = 1;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  bool get _rtl =>
      widget.axis == Axis.horizontal &&
      Directionality.of(context) == TextDirection.rtl;
  double _visual(int index) =>
      (_rtl ? widget.destinations.length - 1 - index : index).toDouble();
  double get _currentPosition {
    var position = _visual(widget.selectedIndex);
    if (_from != null && _to != null) {
      final t = Curves.easeOutBack.transform(_travel.value);
      position = (_from! + (_to! - _from!) * t).clamp(
        0.0,
        widget.destinations.length - 1.0,
      );
    }
    // 手指位移叠加在按下动画上，保留抓取点，不能在拖动识别后突然吸到手指中心。
    return (position + _pointerOffset).clamp(
      0.0,
      widget.destinations.length - 1.0,
    );
  }

  /// 新触摸从当前透镜接手，避免动画未结束时跳回旧选中项。
  void _begin(PointerDownEvent event, double segment) {
    if (_activePointer != null) {
      _secondaryPointers.add(event.pointer);
      return;
    }
    _activePointer = event.pointer;
    final position = _currentPosition;
    _generation++;
    _travel.stop();
    _material.stop();
    setState(() {
      // 按下就向触点项目移动，只预览，松手才提交页面。
      final coordinate = widget.axis == Axis.vertical
          ? event.localPosition.dy
          : event.localPosition.dx;
      _pointerOffset = 0;
      _feedbackIndex = position.round();
      _from = position;
      _to = (coordinate / segment)
          .floor()
          .clamp(0, widget.destinations.length - 1)
          .toDouble();
      _expectedIndex = null;
      _pressed = true;
      _frosting = false;
      _pointerCancelled = false;
      _pointerOrigin = event.localPosition;
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      _travel.forward(from: 0);
      _material.animateTo(
        1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
      );
    } else {
      _travel.value = 1;
    }
  }

  /// 点击与松手共用时序：清透滑动 → 首次到位即磨砂渐入；新操作可取消旧收尾。
  Future<void> _settle(int index, {bool commit = true}) async {
    if (!mounted || !_active) return;
    final generation = ++_generation;
    final from = _currentPosition;
    _travel.stop();
    _material.stop();
    final reduce = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _pressed = false;
      _frosting = false;
      _dragShift = 0;
      _pointerOrigin = null;
      _pointerOffset = 0;
      _from = from;
      _to = _visual(index);
      _expectedIndex = index;
    });
    if (commit && index != widget.selectedIndex) widget.onSelected(index);
    if (reduce) {
      _material.value = 0;
      _travel.value = 1;
      setState(() {
        _from = null;
        _to = null;
        _expectedIndex = null;
      });
      return;
    }
    final distance = (_to! - from).abs();
    final travelMs = (210 + distance.clamp(0, 1) * 150).round();
    try {
      if (distance >= .04) {
        _travel.value = 0;
        _material.animateTo(
          1,
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOutCubic,
        );
        // easeOutBack 在约 38% 时已首次到达目标；回弹尾段与磨砂渐入并行。
        await _travel
            .animateTo(
              .38,
              duration: Duration(milliseconds: (travelMs * .38).round()),
            )
            .orCancel;
        if (!mounted || generation != _generation) return;
      } else {
        // 已在目标附近时直接恢复材质，不额外抬亮并停留一段时间。
        _travel.value = 1;
      }
      setState(() => _frosting = true);
      await Future.wait([
        if (distance >= .04)
          _travel
              .animateTo(
                1,
                duration: Duration(milliseconds: (travelMs * .62).round()),
              )
              .orCancel,
        _material
            .animateTo(
              0,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            )
            .orCancel,
      ]);
      if (!mounted || generation != _generation) return;
      setState(() {
        _from = null;
        _to = null;
        _expectedIndex = null;
      });
    } on TickerCanceled {
      // 后来的触摸和页面销毁会撤销旧动画，不能继续改写新状态。
    }
  }

  void _cancel() {
    // 系统取消后仍可能收到拖动结束，必须阻止结束回调误提交预览项。
    _pointerCancelled = true;
    _activePointer = null;
    unawaited(_settle(widget.selectedIndex, commit: false));
  }

  @override
  void didUpdateWidget(LiquidGlassNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.showLabels != widget.showLabels ||
        oldWidget.axis != widget.axis ||
        !listEquals(oldWidget.destinations, widget.destinations)) {
      _glyphs.clear();
    }
    if (oldWidget.axis != widget.axis ||
        oldWidget.destinations.length != widget.destinations.length ||
        (oldWidget.selectedIndex != widget.selectedIndex &&
            widget.selectedIndex != _expectedIndex)) {
      _generation++;
      _travel.stop();
      _material.value = 0;
      _pointerOffset = 0;
      _from = null;
      _to = null;
      _pressed = false;
      _frosting = false;
      _dragShift = 0;
      _pointerOrigin = null;
      _activePointer = null;
    }
  }

  @override
  void dispose() {
    _active = false;
    _generation++;
    _travel.dispose();
    _material.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vertical = widget.axis == Axis.vertical;
    final count = widget.destinations.length;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    final selectionColor = widget.selectionColor ?? scheme.primary;
    final environment = (
      scheme,
      selectionColor,
      widget.unselectedColor,
      widget.labelStyle,
    );
    if (_glyphEnvironment != environment) {
      // 主题动画可能产生大量中间颜色，仅保留当前绘制环境的字形。
      _glyphEnvironment = environment;
      _glyphs.clear();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        // 松约束采用可直接使用的尺寸；紧约束仍尊重宿主的底栏和侧栏布局。
        final size = constraints.constrain(
          Size(
            vertical ? 56 : 360,
            vertical ? count * (widget.showLabels ? 72.0 : 48.0) + 8 : 56,
          ),
        );
        if (size.width <= _inset * 2 || size.height <= _inset * 2) {
          return const SizedBox.shrink();
        }
        final extent = (vertical ? size.height : size.width) - _inset * 2;
        final cross = (vertical ? size.width : size.height) - _inset * 2;
        final segment = extent / count;
        final progress = reduce ? 0.0 : _material.value.clamp(0.0, 1.0);
        // 材质渐隐期间轻微压缩回正；按住时高于外壳，首尾项也需要覆盖圆弧端头。
        final shapeProgress = _frosting
            ? 1 - Curves.easeOutBack.transform(1 - progress)
            : progress;
        // 两轴以相同距离外扩，首尾圆弧自然与壳头同心，各相邻项之间保持同一透镜形状。
        final expansion = (_inset * 2 + 6) * shapeProgress;
        final crossSize = cross + expansion;
        final nominalMain = segment + expansion;
        // Duo 图标项短于凸起宽度时保持圆形，壳头与透镜才能共享圆心并完整覆盖。
        final circularMain = nominalMain < crossSize ? crossSize : nominalMain;
        final maxMain = extent + _inset * 2 + 6;
        final mainSize = circularMain > maxMain ? maxMain : circularMain;
        final main =
            (_inset + _currentPosition * segment - (mainSize - segment) / 2)
                .clamp(-3.0, extent + _inset * 2 + 3 - mainSize);
        final crossStart =
            ((vertical ? size.width : size.height) - crossSize) / 2;
        final lens = vertical
            ? Rect.fromLTWH(crossStart, main, crossSize, mainSize)
            : Rect.fromLTWH(main, crossStart, mainSize, crossSize);

        void update(Offset offset) {
          final origin = _pointerOrigin;
          if (origin == null || _pointerCancelled) return;
          final delta = offset - origin;
          final mainDelta = vertical ? delta.dy : delta.dx;
          final pointerOffset = mainDelta / segment;
          final shift = (mainDelta * .018).clamp(-3.0, 3.0);
          if (pointerOffset == _pointerOffset && shift == _dragShift) return;
          setState(() {
            _pointerOffset = pointerOffset;
            _dragShift = shift;
          });
          final preview = _currentPosition.round();
          if (preview != _feedbackIndex) {
            _feedbackIndex = preview;
            if (widget.enableFeedback) {
              unawaited(HapticFeedback.selectionClick());
            }
          }
        }

        void commit(DragEndDetails _) {
          if (_pointerCancelled) return;
          final visual = _currentPosition.round().clamp(0, count - 1);
          unawaited(_settle(_rtl ? count - 1 - visual : visual));
        }

        Widget glyph(int index, Color color) => _glyphs.putIfAbsent(
          (widget.destinations[index], widget.showLabels, color),
          () => _DestinationGlyph(
            destination: widget.destinations[index],
            showLabel: widget.showLabels,
            color: color,
            labelStyle: widget.labelStyle,
          ),
        );
        // 材质与位置变化不重新录制图标纹理，只有内容、颜色、布局变化才更新。
        final lensContentKey = Object.hash(
          widget.axis,
          widget.showLabels,
          selectionColor,
          widget.labelStyle,
          Object.hashAll(widget.destinations),
        );
        if (_lensContentKey != lensContentKey) {
          _lensContentKey = lensContentKey;
          _lensContent = Padding(
            padding: const EdgeInsets.all(_inset),
            child: Flex(
              direction: widget.axis,
              children: [
                for (var i = 0; i < count; i++)
                  Expanded(child: glyph(i, selectionColor)),
              ],
            ),
          );
        }
        final buttonsKey = (
          widget.axis,
          widget.showLabels,
          widget.selectedIndex,
          Object.hashAll(widget.destinations),
          scheme,
          widget.unselectedColor,
          widget.labelStyle,
          widget.enableFeedback,
        );
        if (_buttonsKey != buttonsKey) {
          _buttonsKey = buttonsKey;
          _buttons = Flex(
            direction: widget.axis,
            children: [
              for (var i = 0; i < count; i++)
                Expanded(
                  child: Semantics(
                    label: widget.showLabels
                        ? null
                        : widget.destinations[i].label,
                    selected: i == widget.selectedIndex,
                    child: Tooltip(
                      message: widget.destinations[i].label,
                      excludeFromSemantics: true,
                      // 按住用于透镜交互，提示不能抢占后续慢滑。
                      triggerMode: TooltipTriggerMode.manual,
                      child: TextButton(
                        style:
                            TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              enableFeedback: widget.enableFeedback,
                              shape: const StadiumBorder(),
                            ).copyWith(
                              splashFactory: NoSplash.splashFactory,
                              overlayColor: WidgetStateProperty.resolveWith(
                                (states) => states.contains(WidgetState.focused)
                                    ? scheme.primary.withValues(alpha: .06)
                                    : Colors.transparent,
                              ),
                            ),
                        onPressed: () {
                          if (_secondaryPointers.isEmpty) {
                            unawaited(_settle(i));
                          }
                        },
                        child: glyph(
                          i,
                          widget.unselectedColor ??
                              (scheme.brightness == Brightness.dark
                                  ? scheme.onSurface
                                  : const Color(0xFF30332F)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        }
        final lensContents = _lensContent!;
        return SizedBox(
          width: size.width,
          height: size.height,
          child: _NavigationMotion(
            // 整栏缩回只取决于手指是否抬起，不等待透镜吸附完成。
            pressed: _pressed,
            reduceMotion: reduce,
            shift: vertical ? Offset(0, _dragShift) : Offset(_dragShift, 0),
            child: LiquidGlassSurface(
              tint: widget.tint,
              lens: lens,
              active: _pressed,
              materialProgress: progress,
              lensChild: lensContents,
              lensItemCount: count,
              lensHasLabels: widget.showLabels,
              lensIconExtent: _destinationIconExtent,
              child: Padding(
                padding: const EdgeInsets.all(_inset),
                child: Listener(
                  onPointerDown: (event) => _begin(event, segment),
                  // 原始指针从首个位移开始预览，不等待拖动识别距离；手势仍负责竞争和松手提交。
                  onPointerMove: (event) {
                    if (event.pointer == _activePointer) {
                      update(event.localPosition);
                    }
                  },
                  onPointerUp: (event) {
                    if (_secondaryPointers.remove(event.pointer)) return;
                    if (event.pointer != _activePointer) return;
                    setState(() {
                      _activePointer = null;
                      _pressed = false;
                      _dragShift = 0;
                      _pointerOrigin = null;
                    });
                  },
                  onPointerCancel: (event) {
                    if (_secondaryPointers.remove(event.pointer)) return;
                    if (event.pointer == _activePointer) _cancel();
                  },
                  // 原指针沿按下时的命中路径继续操作；新指针只到 Listener，不进入按钮与拖动识别。
                  child: IgnorePointer(
                    ignoring: _activePointer != null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onHorizontalDragStart: vertical
                          ? null
                          : (d) => update(d.localPosition),
                      onHorizontalDragUpdate: vertical
                          ? null
                          : (d) => update(d.localPosition),
                      onHorizontalDragEnd: vertical ? null : commit,
                      onHorizontalDragCancel: vertical ? null : _cancel,
                      onVerticalDragStart: vertical
                          ? (d) => update(d.localPosition)
                          : null,
                      onVerticalDragUpdate: vertical
                          ? (d) => update(d.localPosition)
                          : null,
                      onVerticalDragEnd: vertical ? commit : null,
                      onVerticalDragCancel: vertical ? _cancel : null,
                      child: _buttons,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 两份视觉层使用相同尺寸，避免折射前后的文字错位。
class _DestinationGlyph extends StatelessWidget {
  const _DestinationGlyph({
    required this.destination,
    required this.showLabel,
    required this.color,
    this.labelStyle,
  });
  final LiquidGlassDestination destination;
  final bool showLabel;
  final Color color;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          destination.selectedIcon ?? destination.icon,
          size: _destinationIconExtent,
          color: color,
        ),
        if (showLabel) ...[
          const SizedBox(height: NavigationMetrics.labelGap),
          SizedBox(
            height: NavigationMetrics.labelHeight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                destination.label,
                style: const TextStyle(
                  fontSize: NavigationMetrics.labelFontSize,
                  fontWeight: FontWeight.w600,
                ).merge(labelStyle).copyWith(color: color),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 整条玻璃先抬起，再以轻微位移跟随滑动，松手统一回位。
class _NavigationMotion extends StatelessWidget {
  const _NavigationMotion({
    required this.pressed,
    required this.reduceMotion,
    required this.shift,
    required this.child,
  });
  final bool pressed;
  final bool reduceMotion;
  final Offset shift;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(end: reduceMotion ? Offset.zero : shift),
    duration: reduceMotion
        ? Duration.zero
        : Duration(milliseconds: pressed ? 90 : 460),
    curve: pressed ? Curves.easeOutCubic : Curves.easeOutBack,
    builder: (context, offset, child) => Transform.translate(
      key: const ValueKey('liquid-nav-translation'),
      offset: offset,
      child: AnimatedScale(
        key: const ValueKey('liquid-nav-scale'),
        scale: pressed && !reduceMotion ? 1.015 : 1,
        duration: reduceMotion
            ? Duration.zero
            : Duration(milliseconds: pressed ? 140 : 460),
        curve: pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: child,
      ),
    ),
    child: child,
  );
}
