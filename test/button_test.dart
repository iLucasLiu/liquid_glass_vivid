import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

void main() {
  testWidgets('玻璃按钮按下鼓起、松手恢复、支持键盘和禁用', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LiquidGlassButton(
              onPressed: () => calls++,
              tooltip: '操作',
              child: const Icon(Icons.add),
            ),
          ),
        ),
      ),
    );
    final transform = find
        .descendant(
          of: find.byType(LiquidGlassButton),
          matching: find.byType(Transform),
        )
        .first;
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(LiquidGlassButton)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));
    expect(
      tester.widget<Transform>(transform).transform.storage[0],
      greaterThan(1.04),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(tester.widget<Transform>(transform).transform.storage[0], 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(calls, 2);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: LiquidGlassButton(onPressed: null, child: Text('禁用')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('禁用'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('圆形图标与自然宽度 tab 保持有限尺寸，不启用导航透镜', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                LiquidGlassButton(
                  onPressed: () {},
                  child: const Icon(Icons.arrow_back),
                ),
                LiquidGlassButton(
                  onPressed: () {},
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: const Text('全部'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(LiquidGlassButton).first),
      const Size(48, 48),
    );
    expect(
      tester.getSize(find.byType(LiquidGlassButton).last).width,
      greaterThan(32),
    );
    for (final surface in tester.widgetList<LiquidGlassSurface>(
      find.byType(LiquidGlassSurface),
    )) {
      expect(surface.lens, Rect.zero);
      expect(surface.materialProgress, 0);
    }
    expect(tester.takeException(), isNull);
  });
}
