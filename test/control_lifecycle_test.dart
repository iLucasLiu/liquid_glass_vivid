import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

void main() {
  for (final mode in ['导航按住', '导航拖动', '按钮按住']) {
    final navigation = mode != '按钮按住';
    testWidgets('$mode时移除控件，不访问失效上下文', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: navigation
                ? LiquidGlassNavigation(
                    destinations: const [
                      LiquidGlassDestination(label: '首页', icon: Icons.home),
                      LiquidGlassDestination(label: '发现', icon: Icons.explore),
                    ],
                    selectedIndex: 0,
                    onSelected: (_) => calls++,
                  )
                : LiquidGlassButton(
                    onPressed: () => calls++,
                    child: const Text('操作'),
                  ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(navigation ? '首页' : '操作').first),
      );
      if (mode == '导航拖动') await gesture.moveBy(const Offset(24, 0));
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pumpWidget(const SizedBox());
      await gesture.cancel();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(calls, 0, reason: '控件销毁不能提交未完成的操作');
    });
  }

  for (final navigation in [true, false]) {
    testWidgets('${navigation ? '导航' : '按钮'}按住时移到新父级，状态保留且取消旧操作', (
      tester,
    ) async {
      final key = GlobalKey();
      var calls = 0;
      final control = navigation
          ? LiquidGlassNavigation(
              key: key,
              destinations: const [
                LiquidGlassDestination(label: '首页', icon: Icons.home),
                LiquidGlassDestination(label: '发现', icon: Icons.explore),
              ],
              selectedIndex: 0,
              onSelected: (_) => calls++,
            )
          : LiquidGlassButton(
              key: key,
              onPressed: () => calls++,
              child: const Text('操作'),
            );
      Widget scene(bool right) => MaterialApp(
        home: Row(
          children: [
            Expanded(child: right ? const SizedBox() : control),
            Expanded(child: right ? control : const SizedBox()),
          ],
        ),
      );
      await tester.pumpWidget(scene(false));
      await tester.pumpAndSettle();
      final state = key.currentState;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
      );
      await tester.pump(const Duration(milliseconds: 160));
      await tester.pumpWidget(scene(true));
      await tester.pumpAndSettle();
      expect(key.currentState, same(state));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(calls, 0);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
