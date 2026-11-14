import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';
import 'package:liquid_glass_vivid/src/backdrop_source.dart'
    show GlassBackdropSourceBox;

void main() {
  testWidgets('材质开关和高对比度切换保留页面状态，关闭捕获时不保留离屏层', (tester) async {
    final options = ValueNotifier((enabled: true, contrast: false));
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
    state.scroll.jumpTo(120);
    state.text.text = '保留输入';
    for (final value in [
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
      final source = tester.allRenderObjects
          .whereType<GlassBackdropSourceBox>()
          .toSet()
          .single;
      expect(source.isRepaintBoundary, value.enabled && !value.contrast);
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
