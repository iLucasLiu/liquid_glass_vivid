import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

const _items = [
  LiquidGlassDestination(label: '首页', icon: Icons.home),
  LiquidGlassDestination(label: '时钟', icon: Icons.timer),
  LiquidGlassDestination(label: '设置', icon: Icons.settings),
];

void main() {
  testWidgets('样式更新同步两份字形，反馈开关控制拖动跨项触觉', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final enabled = ValueNotifier(false);
    addTearDown(enabled.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder(
              valueListenable: enabled,
              builder: (_, value, _) => LiquidGlassNavigation(
                destinations: _items,
                selectedIndex: 0,
                onSelected: (_) {},
                selectionColor: Colors.purple,
                unselectedColor: value ? Colors.blue : Colors.red,
                labelStyle: TextStyle(
                  fontWeight: value ? FontWeight.w400 : FontWeight.w800,
                ),
                enableFeedback: value,
              ),
            ),
          ),
        ),
      ),
    );
    for (final flag in [false, true]) {
      enabled.value = flag;
      await tester.pump();
      final labels = tester.widgetList<Text>(find.text('首页')).toList();
      expect(labels, hasLength(2), reason: '正文与透镜副本共用样式');
      expect(
        labels.every(
          (label) =>
              label.style!.fontWeight ==
              (flag ? FontWeight.w400 : FontWeight.w800),
        ),
        isTrue,
      );
      expect(
        labels.map((label) => label.style!.color),
        containsAll([Colors.purple, flag ? Colors.blue : Colors.red]),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('首页').first),
      );
      await tester.pump(const Duration(milliseconds: 180));
      await gesture.moveTo(tester.getCenter(find.text('设置').first));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      if (!flag) expect(calls, isEmpty);
    }
    expect(calls, contains('HapticFeedbackType.selectionClick'));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('便捷布局处理 RTL、安全区和横纵向切换，页面 State 保留', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final axis = ValueNotifier(Axis.horizontal);
    addTearDown(axis.dispose);
    final bodyKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: ValueListenableBuilder(
              valueListenable: axis,
              builder: (context, value, _) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(padding: const EdgeInsets.only(bottom: 34)),
                child: LiquidGlassLayout(
                  forceTexture: true,
                  axis: value,
                  body: _StatefulBody(key: bodyKey),
                  navigation: LiquidGlassNavigation(
                    axis: value,
                    destinations: _items,
                    selectedIndex: 0,
                    onSelected: (_) {},
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final state = bodyKey.currentState;
    var rect = tester.getRect(find.byType(LiquidGlassNavigation));
    expect(rect.bottom, 766);
    expect(rect.left, 20);
    axis.value = Axis.vertical;
    await tester.pump();
    expect(bodyKey.currentState, same(state));
    rect = tester.getRect(find.byType(LiquidGlassNavigation));
    expect(rect.left, 20, reason: 'RTL 侧栏位于方向末端');
    expect(rect.width, 56);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 25)),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

class _StatefulBody extends StatefulWidget {
  const _StatefulBody({super.key});
  @override
  State<_StatefulBody> createState() => _StatefulBodyState();
}

class _StatefulBodyState extends State<_StatefulBody> {
  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.green);
}
