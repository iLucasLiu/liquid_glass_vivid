/// 字形布局与着色器锚点共用逻辑尺寸，避免单独调整文字后取景错位。
abstract final class NavigationMetrics {
  static const inset = 4.0;
  static const iconExtent = 20.0;
  static const labelGap = 2.0;
  static const labelHeight = 14.0;
  static const labelFontSize = 10.0;
  static const iconLabelOffset = (labelGap + labelHeight) / 2;
}
