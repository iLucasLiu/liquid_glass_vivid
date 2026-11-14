import 'material_compat.dart';

import 'backdrop_source.dart';
import 'capture_quality.dart';

/// 常用悬浮布局：页面与导航分别绘制，自动组织背景源、边距和导航安全区。
///
/// 放入 Scaffold.body 或其他有限尺寸区域；正文滚动末尾的留白由宿主设置。
/// axis 只控制悬浮位置，导航本身的 axis 应与其保持一致。
class LiquidGlassLayout extends StatelessWidget {
  const LiquidGlassLayout({
    super.key,
    required this.body,
    required this.navigation,
    this.axis = Axis.horizontal,
    this.padding = const EdgeInsets.all(20),
    this.quality = LiquidGlassCaptureQuality.full,
    this.forceTexture = false,
    this.onError,
  });

  final Widget body;
  final Widget navigation;
  final Axis axis;
  final EdgeInsetsGeometry padding;
  final LiquidGlassCaptureQuality quality;
  final bool forceTexture;
  final ValueChanged<FlutterErrorDetails>? onError;

  @override
  Widget build(BuildContext context) => LiquidGlassBackdropScope(
    forceTexture: forceTexture,
    quality: quality,
    onError: onError,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(child: LiquidGlassBackdrop(child: body)),
        Align(
          alignment: axis == Axis.horizontal
              ? Alignment.bottomCenter
              : AlignmentDirectional.centerEnd,
          child: SafeArea(
            minimum: padding.resolve(Directionality.of(context)),
            child: navigation,
          ),
        ),
      ],
    ),
  );
}
