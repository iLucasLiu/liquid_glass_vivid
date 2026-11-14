import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

const destinations = [
  LiquidGlassDestination(label: '首页', icon: Icons.home),
  LiquidGlassDestination(label: '时钟', icon: Icons.timer),
  LiquidGlassDestination(label: '设置', icon: Icons.settings),
];

void main() {
  testWidgets('默认尺寸可直接放进 Column 或 Row，强调色跟随主题', (tester) async {
    const color = Colors.purple;
    for (final axis in Axis.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: color,
            ).copyWith(primary: color),
          ),
          home: Scaffold(
            body: axis == Axis.horizontal
                ? Column(
                    children: [
                      LiquidGlassNavigation(
                        destinations: destinations,
                        selectedIndex: 0,
                        onSelected: (_) {},
                      ),
                    ],
                  )
                : Row(
                    children: [
                      LiquidGlassNavigation(
                        axis: axis,
                        destinations: destinations,
                        selectedIndex: 0,
                        onSelected: (_) {},
                      ),
                    ],
                  ),
          ),
        ),
      );
      final size = tester.getSize(find.byType(LiquidGlassSurface));
      expect(
        size,
        axis == Axis.horizontal ? const Size(360, 56) : const Size(56, 224),
      );
      expect(
        tester
            .widgetList<Icon>(find.byIcon(Icons.home))
            .any((icon) => icon.color == color),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  for (final simultaneous in [false, true]) {
    testWidgets('第二根手指不改变透镜起点、不结束第一根拖动 同帧=$simultaneous', (tester) async {
      var selected = 0;
      var commits = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                height: 56,
                child: StatefulBuilder(
                  builder: (_, update) => LiquidGlassNavigation(
                    destinations: destinations,
                    selectedIndex: selected,
                    onSelected: (index) => update(() {
                      selected = index;
                      commits++;
                    }),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final start = tester.getCenter(find.text('首页').first);
      final primary = await tester.startGesture(start, pointer: 1);
      if (!simultaneous) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 180));
      }
      final secondary = await tester.startGesture(
        tester.getCenter(find.text('设置').first),
        pointer: 2,
      );
      await tester.pump();
      await secondary.moveBy(const Offset(-80, 0));
      await tester.pump();
      await secondary.up();
      await tester.pump();
      expect(selected, 0);
      expect(commits, 0);
      expect(
        tester
            .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
            .active,
        isTrue,
      );
      await primary.moveBy(const Offset(240, 0));
      await tester.pump();
      await primary.up();
      await tester.pumpAndSettle();
      expect(selected, 2);
      expect(commits, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('动画帧复用按钮子树，取消后仍可再次点击', (tester) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (_, update) => LiquidGlassNavigation(
                destinations: destinations,
                selectedIndex: selected,
                onSelected: (index) => update(() => selected = index),
              ),
            ),
          ),
        ),
      ),
    );
    final button = tester.widget<TextButton>(find.byType(TextButton).first);
    final primary = await tester.startGesture(
      tester.getCenter(find.text('首页').first),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await primary.moveBy(const Offset(7, 0));
    await tester.pump();
    expect(
      tester.widget<TextButton>(find.byType(TextButton).first),
      same(button),
    );
    await primary.cancel();
    await tester.pumpAndSettle();
    await tester.tap(find.text('设置').first);
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(tester.takeException(), isNull);
  });
}
