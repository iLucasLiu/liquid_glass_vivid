import 'package:liquid_glass_example/src/material_compat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_example/main.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';

void main() {
  testWidgets('按钮示例独立运行，收藏与分类切换并保留背景源', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    await tester.pumpWidget(const GlassExample());
    await tester.tap(find.text('按钮示例'));
    await tester.pumpAndSettle();
    expect(find.text('玻璃按钮示例'), findsOneWidget);
    expect(find.byType(LiquidGlassBackdrop), findsOneWidget);
    await tester.tap(find.byTooltip('收藏'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('取消收藏'), findsOneWidget);
    await tester.tap(find.text('照片'));
    await tester.pumpAndSettle();
    expect(find.textContaining('照片 · 第 1 项'), findsOneWidget);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('照片')),
    );
    await tester.pump(const Duration(milliseconds: 140));
    expect(tester.takeException(), isNull);
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('当前页面：首页'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('独立示例使用便捷布局并切换侧栏和采样质量', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    await tester.pumpWidget(const GlassExample());
    expect(find.byType(LiquidGlassLayout), findsOneWidget);
    expect(find.text('当前页面：首页'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, '侧栏'));
    await tester.pump();
    expect(
      tester
          .widget<LiquidGlassNavigation>(find.byType(LiquidGlassNavigation))
          .axis,
      Axis.vertical,
    );
    await tester.tap(find.widgetWithText(FilterChip, '节能采样'));
    await tester.pump();
    expect(
      tester.widget<LiquidGlassLayout>(find.byType(LiquidGlassLayout)).quality,
      LiquidGlassCaptureQuality.balanced,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
