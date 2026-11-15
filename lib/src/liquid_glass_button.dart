import 'liquid_glass_surface.dart';
import 'material_compat.dart';

/// 圆形／胶囊玻璃按钮，复用导航外壳的折射；不生成导航选中透镜。
/// 自然宽度由内容决定，surfaceInset 可分离可见轮廓与较大的触控区域。
class LiquidGlassButton extends StatefulWidget {
  const LiquidGlassButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.tooltip,
    this.minimumSize = const Size(48, 48),
    this.padding = const EdgeInsets.all(12),
    this.surfaceInset = EdgeInsets.zero,
    this.surfaceKey,
    this.tint = .12,
    this.selectedColor,
    this.showShadow = true,
  }) : assert(tint >= 0 && tint <= 1);

  final Widget child;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Size minimumSize;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry surfaceInset;
  final Key? surfaceKey;
  final double tint;
  final Color? selectedColor;

  /// 紧凑排列时可关闭外部投影，避免相邻按钮的阴影叠成连续色带。
  final bool showShadow;

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton>
    with SingleTickerProviderStateMixin {
  late final _press = AnimationController(vsync: this);
  bool _pressed = false;
  bool _focused = false;
  bool _active = true;

  void _setPressed(bool value) {
    if (!mounted || !_active) return;
    // 指针和 InkWell 可能报告同一次按压，不能重复重启过渡。
    if (_pressed == value) return;
    _pressed = value;
    if (MediaQuery.disableAnimationsOf(context)) {
      _press.value = value ? 1 : 0;
    } else {
      _press.animateTo(
        value ? 1 : 0,
        duration: Duration(milliseconds: value ? 120 : 260),
        curve: value ? Curves.easeOutCubic : Curves.easeOutBack,
      );
    }
  }

  @override
  void didUpdateWidget(LiquidGlassButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onPressed == null && oldWidget.onPressed != null) {
      _pressed = false;
      _press.value = 0;
    }
  }

  @override
  void deactivate() {
    // InkWell 的取消／失焦可能晚于父节点停用，关闭回调后再让子树退出。
    _active = false;
    _pressed = false;
    _press.stop();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
    _press.value = 0;
  }

  @override
  void dispose() {
    _active = false;
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    Widget button = Listener(
      onPointerDown: enabled ? (_) => _setPressed(true) : null,
      onPointerUp: enabled ? (_) => _setPressed(false) : null,
      onPointerCancel: enabled ? (_) => _setPressed(false) : null,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onPressed,
          onHighlightChanged: _setPressed,
          onFocusChange: (value) {
            if (mounted && _active) setState(() => _focused = value);
          },
          customBorder: const StadiumBorder(),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          focusColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minimumSize.width,
              minHeight: widget.minimumSize.height,
            ),
            child: Padding(
              padding: widget.surfaceInset,
              child: AnimatedBuilder(
                animation: _press,
                // 按压帧只更新变换与细描边，背景表面及前景子树保持同一实例。
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: widget.showShadow
                            ? Clip.none
                            : Clip.antiAlias,
                        child: LiquidGlassSurface(
                          key: widget.surfaceKey,
                          lens: Rect.zero,
                          materialProgress: 0,
                          tint: widget.tint,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                    if (widget.selectedColor != null)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            shape: const StadiumBorder(),
                            color: widget.selectedColor,
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _press,
                          builder: (context, _) => DecoratedBox(
                            decoration: ShapeDecoration(
                              shape: StadiumBorder(
                                side: BorderSide(
                                  color: _focused
                                      ? Theme.of(context).colorScheme.primary
                                            .withValues(alpha: .6)
                                      : Colors.white.withValues(
                                          alpha:
                                              .20 *
                                              _press.value.clamp(0.0, 1.0),
                                        ),
                                  width: .7,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(padding: widget.padding, child: widget.child),
                  ],
                ),
                builder: (context, child) => Transform.scale(
                  scale: 1 + .055 * _press.value.clamp(0.0, 1.0),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}
