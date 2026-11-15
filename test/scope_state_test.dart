import 'dart:ui' show ImageFilter;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';
import 'package:liquid_glass_vivid/src/backdrop_source.dart'
    show GlassBackdropSourceBox;

void main() {
  testWidgets('缓存页面隐藏时关闭捕获，再显示不会丢失图层', (tester) async {
    final options = ValueNotifier((index: 0, enabled: true, contrast: false));
    addTearDown(options.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: options,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: value.contrast),
            child: IndexedStack(
              index: value.index,
              children: [
                for (var i = 0; i < 3; i++)
                  RepaintBoundary(
                    child: ColoredBox(
                      color: Colors.white,
                      child: LiquidGlassBackdropScope(
                        enabled: value.enabled,
                        forceTexture: true,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: LiquidGlassBackdrop(
                                child: Stack(
                                  children: [
                                    const Positioned.fill(
                                      child: ColoredBox(color: Colors.blue),
                                    ),
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      height: 60,
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(
                                          sigmaX: 3,
                                          sigmaY: 3,
                                        ),
                                        child: const SizedBox.expand(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Text('页面 $i'),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    // 先让每个缓存页真实绘制过，才能覆盖关闭材质后的旧图层回收路径。
    for (final index in [1, 2, 0]) {
      options.value = (index: index, enabled: true, contrast: false);
      await tester.pump();
    }
    final sources = tester.allRenderObjects
        .whereType<GlassBackdropSourceBox>()
        .toSet();
    final layers = {for (final source in sources) source: source.debugLayer};
    expect(sources, hasLength(3));
    expect(layers.values, everyElement(isNotNull));
    for (var cycle = 0; cycle < 3; cycle++) {
      for (final enabled in [false, true]) {
        options.value = (index: 2, enabled: enabled, contrast: false);
        await tester.pump();
        // 包括当前未显示的页面，关闭材质不能让已绘制的图层失去归属。
        for (final source in sources) {
          expect(source.debugLayer, same(layers[source]));
          expect(source.isRepaintBoundary, isTrue);
          expect(source.controller != null, enabled);
        }
        for (final index in [0, 1, 2]) {
          options.value = (index: index, enabled: enabled, contrast: false);
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('材质开关和高对比度切换保留页面状态及已启用的合成节点', (tester) async {
    final options = ValueNotifier((enabled: false, contrast: false));
    addTearDown(options.dispose);
    var created = 0;
    var disposed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder(
          valueListenable: options,
          builder: (context, value, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(highContrast: value.contrast),
            child: LiquidGlassBackdropScope(
              enabled: value.enabled,
              forceTexture: true,
              child: LiquidGlassBackdrop(
                child: _Page(
                  onCreate: () => created++,
                  onDispose: () => disposed++,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final state = tester.state<_PageState>(find.byType(_Page));
    final source = tester.allRenderObjects
        .whereType<GlassBackdropSourceBox>()
        .toSet()
        .single;
    // 从未启用纹理的页面不额外创建重绘边界。
    expect(source.isRepaintBoundary, isFalse);
    expect(source.debugLayer, isNull);
    state.scroll.jumpTo(120);
    state.text.text = '保留输入';
    Object? captureLayer;
    for (final value in [
      (enabled: true, contrast: false),
      (enabled: false, contrast: false),
      (enabled: true, contrast: false),
      (enabled: true, contrast: true),
      (enabled: true, contrast: false),
    ]) {
      options.value = value;
      await tester.pump();
      expect(tester.state(find.byType(_Page)), same(state));
      expect(state.scroll.offset, 120);
      expect(state.text.text, '保留输入');
      expect(created, 1);
      expect(disposed, 0);
      captureLayer ??= source.debugLayer;
      expect(source.isRepaintBoundary, isTrue);
      expect(source.debugLayer, same(captureLayer));
      expect(source.controller != null, value.enabled && !value.contrast);
      if (!value.enabled || value.contrast) {
        expect(source.capture(const Rect.fromLTWH(0, 0, 10, 10), 1), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox());
    expect(disposed, 1);
    expect(tester.takeException(), isNull);
  });
}

class _Page extends StatefulWidget {
  const _Page({required this.onCreate, required this.onDispose});
  final VoidCallback onCreate;
  final VoidCallback onDispose;
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final scroll = ScrollController();
  final text = TextEditingController();
  @override
  void initState() {
    super.initState();
    widget.onCreate();
  }

  @override
  void dispose() {
    widget.onDispose();
    scroll.dispose();
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: scroll,
    itemExtent: 60,
    itemCount: 100,
    itemBuilder: (_, index) => Text('第 $index 行'),
  );
}
