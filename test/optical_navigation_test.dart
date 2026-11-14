import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

void main() {
  test('独立包着色器通过宿主资源前缀加载并可重复预热', () async {
    await LiquidGlassShaders.preload();
    await LiquidGlassShaders.preload();
  });

  testWidgets('点击先液态滑至目标再变磨砂，首尾透镜覆盖圆弧端头', (tester) async {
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
                  selectedIndex: selected,
                  onSelected: (v) => update(() {
                    selected = v;
                    commits++;
                  }),
                  destinations: const [
                    LiquidGlassDestination(
                      label: '一',
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home,
                    ),
                    LiquidGlassDestination(
                      label: '二',
                      icon: Icons.timer_outlined,
                      selectedIcon: Icons.timer,
                    ),
                    LiquidGlassDestination(
                      label: '三',
                      icon: Icons.settings_outlined,
                      selectedIcon: Icons.settings,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.home_outlined), findsNothing);
    final initial = tester
        .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
        .lens
        .center
        .dx;
    // 按住其他项不松手时就应滑向触点，页面仍保持旧项；取消后恢复。
    final hold = await tester.startGesture(
      tester.getCenter(find.text('三').first),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(
      tester
          .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
          .lens
          .center
          .dx,
      greaterThan(initial + 150),
    );
    expect(selected, 0);
    expect(commits, 0);
    await hold.cancel();
    await tester.pumpAndSettle();
    await tester.tap(find.text('三').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    final travelling = tester.widget<LiquidGlassSurface>(
      find.byType(LiquidGlassSurface),
    );
    expect(travelling.materialProgress, greaterThan(.8));
    expect(travelling.lens.center.dx, greaterThan(initial));
    // 首次抵达后应马上开始磨砂渐入，不能等待弹性尾段结束。
    await tester.pump(const Duration(milliseconds: 65));
    await tester.pump(const Duration(milliseconds: 35));
    expect(
      tester
          .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
          .materialProgress,
      lessThan(.9),
    );
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 17));
      final surface = tester.widget<LiquidGlassSurface>(
        find.byType(LiquidGlassSurface),
      );
      expect(surface.lens.left, greaterThanOrEqualTo(-3.001));
      expect(surface.lens.right, lessThanOrEqualTo(363.001));
      expect(surface.lens.top, greaterThanOrEqualTo(-3.001));
      expect(surface.lens.bottom, lessThanOrEqualTo(59.001));
    }
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
          .materialProgress,
      0,
    );
    expect(selected, 2);
    expect(commits, 1);
    // 快速连续切换，每次抵达都应开始磨砂，不能因反复接手一直保持全液态。
    for (final label in ['二', '一', '三']) {
      await tester.tap(find.text(label).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 145));
      await tester.pump(const Duration(milliseconds: 45));
      expect(
        tester
            .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
            .materialProgress,
        lessThan(.85),
      );
    }
    await tester.pumpAndSettle();
    expect(commits, 4);
    expect(find.byIcon(Icons.home_outlined), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('偏离中心按住后微移立即跟手，跨过拖动阈值不跳且只在松手提交', (tester) async {
    for (final vertical in [false, true]) {
      for (final rtl in [false, true]) {
        var selected = 1;
        var commits = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: SizedBox(
                    width: vertical ? 56 : 360,
                    height: vertical ? 200 : 56,
                    child: StatefulBuilder(
                      builder: (_, update) => LiquidGlassNavigation(
                        axis: vertical ? Axis.vertical : Axis.horizontal,
                        showLabels: !vertical,
                        selectedIndex: selected,
                        onSelected: (index) => update(() {
                          selected = index;
                          commits++;
                        }),
                        destinations: const [
                          LiquidGlassDestination(
                            label: '一',
                            icon: Icons.home,
                            selectedIcon: Icons.home,
                          ),
                          LiquidGlassDestination(
                            label: '二',
                            icon: Icons.timer,
                            selectedIcon: Icons.timer,
                          ),
                          LiquidGlassDestination(
                            label: '三',
                            icon: Icons.grid_view,
                            selectedIcon: Icons.grid_view,
                          ),
                          LiquidGlassDestination(
                            label: '四',
                            icon: Icons.settings,
                            selectedIcon: Icons.settings,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final dragArea = find.byWidgetPredicate(
          (widget) =>
              widget is GestureDetector &&
              (vertical
                  ? widget.onVerticalDragUpdate != null
                  : widget.onHorizontalDragUpdate != null),
        );
        final box = tester.renderObject<RenderBox>(dragArea);
        final segment = (vertical ? box.size.height : box.size.width) / 4;
        final visual = !vertical && rtl ? 2 : 1;
        final startMain = segment * (visual + .5 + .24);
        final start = box.localToGlobal(
          vertical
              ? Offset(box.size.width / 2, startMain)
              : Offset(startMain, box.size.height / 2),
        );
        final finger = await tester.startGesture(start);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 180));
        double lensCenter() {
          final lens = tester
              .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
              .lens;
          return vertical ? lens.center.dy : lens.center.dx;
        }

        final initial = lensCenter();
        // 先验证识别距离以内的位移，再跨过阈值；偏离中心的抓取点不能被吸到中心。
        for (final distance in [1.0, 15.0, 19.0, 21.0]) {
          await finger.moveTo(
            start + (vertical ? Offset(0, distance) : Offset(distance, 0)),
          );
          await tester.pump();
          expect(lensCenter() - initial, closeTo(distance, .001));
          expect(selected, 1);
          expect(commits, 0);
        }
        await finger.moveTo(
          start +
              (vertical ? Offset(0, segment * .7) : Offset(segment * .7, 0)),
        );
        await tester.pump();
        expect(commits, 0);
        await finger.up();
        await tester.pumpAndSettle();
        expect(selected, !vertical && rtl ? 0 : 2);
        expect(commits, 1);
        expect(tester.takeException(), isNull);
      }
    }
  });
  testWidgets('底栏和Duo侧栏各相邻项中点的透镜尺寸与居中关系一致', (tester) async {
    for (final vertical in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: vertical ? 56 : 360,
                height: vertical ? 200 : 56,
                child: LiquidGlassNavigation(
                  axis: vertical ? Axis.vertical : Axis.horizontal,
                  showLabels: !vertical,
                  selectedIndex: 0,
                  onSelected: (_) {},
                  destinations: const [
                    LiquidGlassDestination(
                      label: '时钟',
                      icon: Icons.access_time_filled_rounded,
                      selectedIcon: Icons.access_time_filled_rounded,
                    ),
                    LiquidGlassDestination(
                      label: '专注',
                      icon: Icons.center_focus_strong,
                      selectedIcon: Icons.center_focus_strong,
                    ),
                    LiquidGlassDestination(
                      label: '工具',
                      icon: Icons.grid_view_rounded,
                      selectedIcon: Icons.grid_view_rounded,
                    ),
                    LiquidGlassDestination(
                      label: '设置',
                      icon: Icons.settings_rounded,
                      selectedIcon: Icons.settings_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final dragArea = find.byWidgetPredicate(
        (widget) =>
            widget is GestureDetector &&
            (vertical
                ? widget.onVerticalDragUpdate != null
                : widget.onHorizontalDragUpdate != null),
      );
      // 手势使用按下瞬间的坐标系，不能随整栏按压放大重新计算目标位置。
      final dragBox = tester.renderObject<RenderBox>(dragArea);
      final origin = dragBox.localToGlobal(Offset.zero);
      final dragSize = dragBox.size;
      Offset point(double fraction) =>
          origin +
          (vertical
              ? Offset(dragSize.width / 2, dragSize.height * fraction)
              : Offset(dragSize.width * fraction, dragSize.height / 2));

      final finger = await tester.startGesture(point(.125));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      Size? firstSize;
      // 同一覆盖程度下，首尾两组不能比中间那组额外拉长或偏向端头。
      for (final fraction in [.25, .5, .75]) {
        await finger.moveTo(point(fraction));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        final surface = tester.widget<LiquidGlassSurface>(
          find.byType(LiquidGlassSurface),
        );
        firstSize ??= surface.lens.size;
        expect(surface.lens.width, closeTo(firstSize.width, .001));
        expect(surface.lens.height, closeTo(firstSize.height, .001));
        final size = tester.getSize(find.byType(LiquidGlassNavigation));
        final extent = vertical ? size.height : size.width;
        expect(
          vertical ? surface.lens.center.dy : surface.lens.center.dx,
          closeTo(4 + (extent - 8) * fraction, .001),
        );
      }
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('按住窄边与底板使用独立采样，通透感只调整底板', (tester) async {
    var tint = 0.0;
    var lens = const Rect.fromLTWH(-3, -3, 92, 62);
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 360,
              height: 56,
              child: StatefulBuilder(
                builder: (_, set) {
                  update = set;
                  return LiquidGlassSurface(
                    tint: tint,
                    materialProgress: 1,
                    lens: lens,
                    child: const SizedBox(),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final initial = tester
        .widgetList<BackdropFilter>(find.byType(BackdropFilter))
        .toList();
    expect(initial, hasLength(2));
    // 圆弧外缘到内收壳边之间应全由清透层覆盖，中央仍由磨砂底板覆盖。
    final edgeClip = find
        .ancestor(
          of: find.byWidget(initial.first),
          matching: find.byType(ClipPath),
        )
        .first;
    final baseClip = find
        .ancestor(
          of: find.byWidget(initial.last),
          matching: find.byType(ClipPath),
        )
        .first;
    final edgePath = tester
        .widget<ClipPath>(edgeClip)
        .clipper!
        .getClip(tester.getSize(edgeClip));
    final basePath = tester
        .widget<ClipPath>(baseClip)
        .clipper!
        .getClip(tester.getSize(baseClip));
    expect(edgePath.contains(const Offset(17, 44)), isTrue);
    expect(basePath.contains(const Offset(17, 44)), isFalse);
    expect(edgePath.contains(const Offset(59, 44)), isFalse);
    expect(basePath.contains(const Offset(59, 44)), isTrue);
    // 两层只能读取同一份原始页面，不能把先绘制的折射结果再次作为输入。
    expect(initial.first.backdropGroupKey, isNotNull);
    expect(initial.last.backdropGroupKey, same(initial.first.backdropGroupKey));
    update(() {
      tint = 1;
      lens = const Rect.fromLTWH(134, -3, 92, 62);
    });
    await tester.pump();
    final changed = tester
        .widgetList<BackdropFilter>(find.byType(BackdropFilter))
        .toList();
    expect(changed.first.filter, initial.first.filter);
    expect(changed.last.filter, isNot(initial.last.filter));
    expect(
      changed.first.backdropGroupKey,
      same(initial.first.backdropGroupKey),
    );
    expect(changed.last.backdropGroupKey, same(initial.first.backdropGroupKey));
    final middleEdgeClip = find
        .ancestor(
          of: find.byWidget(changed.first),
          matching: find.byType(ClipPath),
        )
        .first;
    final middleBaseClip = find
        .ancestor(
          of: find.byWidget(changed.last),
          matching: find.byType(ClipPath),
        )
        .first;
    final middleEdge = tester
        .widget<ClipPath>(middleEdgeClip)
        .clipper!
        .getClip(tester.getSize(middleEdgeClip));
    final middleBase = tester
        .widget<ClipPath>(middleBaseClip)
        .clipper!
        .getClip(tester.getSize(middleBaseClip));
    // 中间项两侧仍有导航底板贯穿，不能被清透圆环切出一张小白卡片。
    expect(middleEdge.contains(const Offset(154, 44)), isFalse);
    expect(middleBase.contains(const Offset(154, 44)), isTrue);
    expect(middleBase.contains(const Offset(238, 44)), isTrue);
    // 高亮轮廓即使贴近滑块圆弧，也必须保留其下方的导航磨砂，不能另开清透环。
    expect(middleEdge.contains(const Offset(150.5, 44)), isFalse);
    expect(middleBase.contains(const Offset(150.5, 44)), isTrue);
    expect(middleBase.contains(const Offset(241.5, 44)), isTrue);
    expect(tester.takeException(), isNull);
  });
  for (final axis in Axis.values) {
    for (final rtl in [false, true]) {
      testWidgets('玻璃导航拖动松手提交、取消恢复 $axis RTL=$rtl', (tester) async {
        var selected = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: Directionality(
                  textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                  child: SizedBox(
                    width: axis == Axis.horizontal ? 320 : 64,
                    height: axis == Axis.horizontal ? 64 : 224,
                    child: StatefulBuilder(
                      builder: (_, update) => LiquidGlassNavigation(
                        axis: axis,
                        selectedIndex: selected,
                        onSelected: (value) => update(() => selected = value),
                        destinations: const [
                          LiquidGlassDestination(
                            label: '一',
                            icon: Icons.home,
                            selectedIcon: Icons.home,
                          ),
                          LiquidGlassDestination(
                            label: '二',
                            icon: Icons.timer,
                            selectedIcon: Icons.timer,
                          ),
                          LiquidGlassDestination(
                            label: '三',
                            icon: Icons.settings,
                            selectedIcon: Icons.settings,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final first = tester.getCenter(find.text('一').first);
        final last = tester.getCenter(find.text('三').first);
        final gesture = await tester.startGesture(first);
        await tester.pump();
        // 先按住再慢滑，确认提示不会先赢得长按手势并截断导航拖动。
        await tester.pump(const Duration(milliseconds: 650));
        await gesture.moveTo(last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(selected, 0);
        final moving = tester.widget<LiquidGlassSurface>(
          find.byType(LiquidGlassSurface),
        );
        final size = tester.getSize(find.byType(LiquidGlassNavigation));
        if (axis == Axis.horizontal) {
          expect(
            rtl ? moving.lens.left : moving.lens.right,
            rtl ? closeTo(-3, .001) : closeTo(size.width + 3, .001),
          );
          expect(moving.lens.top, lessThan(0));
          expect(moving.lens.bottom, greaterThan(size.height));
          expect(moving.lens.width, greaterThan((size.width - 8) / 3 * 1.035));
        } else {
          expect(moving.lens.bottom, closeTo(size.height + 3, .001));
          expect(moving.lens.left, lessThan(0));
          expect(moving.lens.right, greaterThan(size.width));
          expect(
            moving.lens.height,
            greaterThan((size.height - 8) / 3 * 1.035),
          );
        }
        expect(
          tester
              .widget<AnimatedScale>(
                find.byKey(const ValueKey('liquid-nav-scale')),
              )
              .scale,
          greaterThan(1),
        );
        final translation = tester
            .widget<Transform>(
              find.byKey(const ValueKey('liquid-nav-translation')),
            )
            .transform
            .getTranslation();
        if (axis == Axis.horizontal) {
          expect(translation.x * (rtl ? -1 : 1), greaterThan(0));
        } else {
          expect(translation.y, greaterThan(0));
        }
        // 透镜副本不能增加可操作按钮或读屏入口。
        expect(find.byType(TextButton), findsNWidgets(3));
        await gesture.up();
        await tester.pump();
        // 整栏已经开始缩回，不能等透镜吸附结束才启动。
        expect(
          tester
              .widget<AnimatedScale>(
                find.byKey(const ValueKey('liquid-nav-scale')),
              )
              .scale,
          1,
        );
        await tester.pump(const Duration(milliseconds: 50));
        final scale = tester
            .widget<ScaleTransition>(
              find.descendant(
                of: find.byKey(const ValueKey('liquid-nav-scale')),
                matching: find.byType(ScaleTransition),
              ),
            )
            .scale
            .value;
        expect(scale, lessThan(1.015));
        expect(scale, greaterThan(1));
        // 已拖到目标时，松手立即渐入磨砂，同时仍保留一部分液态过渡。
        expect(
          tester
              .widget<LiquidGlassSurface>(find.byType(LiquidGlassSurface))
              .materialProgress,
          allOf(greaterThan(.3), lessThan(.7)),
        );
        await tester.pumpAndSettle();
        expect(selected, 2);
        expect(
          tester
              .widget<AnimatedScale>(
                find.byKey(const ValueKey('liquid-nav-scale')),
              )
              .scale,
          1,
        );
        expect(
          tester
              .widget<Transform>(
                find.byKey(const ValueKey('liquid-nav-translation')),
              )
              .transform
              .getTranslation()
              .length,
          closeTo(0, .001),
        );
        final cancelled = await tester.startGesture(last);
        await cancelled.moveTo(first);
        await tester.pump();
        await cancelled.cancel();
        await tester.pumpAndSettle();
        expect(selected, 2);
        await tester.tap(find.text('二').first);
        await tester.pumpAndSettle();
        expect(selected, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
