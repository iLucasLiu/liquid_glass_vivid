import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';
import 'package:liquid_glass_vivid/src/backdrop_source.dart'
    show TextureGlassLayer, GlassBackdropClient;

Future<void> _flush(WidgetTester tester, [int frames = 10]) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Widget _scene(
  ValueNotifier<Color> page, {
  ValueNotifier<bool>? visible,
  ValueChanged<FlutterErrorDetails>? onError,
}) => MaterialApp(
  home: Scaffold(
    body: LiquidGlassBackdropScope(
      forceTexture: true,
      onError: onError,
      child: Stack(
        children: [
          Positioned.fill(
            child: LiquidGlassBackdrop(
              child: ValueListenableBuilder(
                valueListenable: page,
                builder: (_, color, _) => ColoredBox(color: color),
              ),
            ),
          ),
          Positioned(
            left: 80,
            bottom: 60,
            width: 300,
            height: 56,
            child: visible == null
                ? const _Surface()
                : ValueListenableBuilder(
                    valueListenable: visible,
                    builder: (_, show, child) => IndexedStack(
                      index: show ? 0 : 1,
                      children: [child!, const SizedBox.expand()],
                    ),
                    child: const _Surface(),
                  ),
          ),
        ],
      ),
    ),
  ),
);

class _Surface extends StatelessWidget {
  const _Surface();
  @override
  Widget build(BuildContext context) => const LiquidGlassSurface(
    lens: Rect.fromLTWH(4, 4, 80, 48),
    materialProgress: 0,
    child: SizedBox.expand(),
  );
}

GlassBackdropClient _client(WidgetTester tester) => tester
    .widget<TextureGlassLayer>(find.byType(TextureGlassLayer).last)
    .client;

void main() {
  testWidgets('持续捕获异常不会逐帧重试，旧纹理保留，背景变化后恢复', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final page = ValueNotifier(Colors.green);
    addTearDown(page.dispose);
    final errors = <FlutterErrorDetails>[];
    await tester.pumpWidget(_scene(page, onError: errors.add));
    await _flush(tester);
    final client = _client(tester);
    final original = client.raw!;
    var calls = 0;
    client.controller.captureOverride = (_, _, _) {
      calls++;
      return Future<ui.Image>.error(StateError('测试捕获失败'));
    };
    page.value = Colors.blue;
    await tester.pump();
    await _flush(tester, 2);
    expect(calls, 1);
    expect(errors, hasLength(1));
    expect(client.raw, same(original));
    // 墙钟与 Timer 都在真实异步区推进，验证实际退避而不依赖虚拟时间巧合。
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 110)),
    );
    await tester.pump(const Duration(milliseconds: 110));
    await _flush(tester, 2);
    expect(calls, 2);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 220)),
    );
    await tester.pump(const Duration(milliseconds: 220));
    await _flush(tester, 2);
    expect(calls, 3);
    await _flush(tester);
    expect(calls, 3, reason: '静止失败请求不能无限补帧');
    client.controller.captureOverride = null;
    page.value = Colors.orange;
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await _flush(tester);
    expect(client.raw, isNot(same(original)));
    expect(errors, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await _flush(tester, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('IndexedStack 隐藏的导航不再捕获，显示后更新', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final page = ValueNotifier(Colors.green);
    final visible = ValueNotifier(true);
    addTearDown(page.dispose);
    addTearDown(visible.dispose);
    await tester.pumpWidget(_scene(page, visible: visible));
    await _flush(tester);
    final client = _client(tester);
    final original = client.raw;
    visible.value = false;
    await tester.pump();
    page.value = Colors.blue;
    await _flush(tester);
    expect(client.raw, same(original));
    visible.value = true;
    await _flush(tester);
    expect(client.raw, isNot(same(original)));
    await tester.pumpWidget(const SizedBox());
    await _flush(tester, 2);
  });

  testWidgets('捕获未完成时销毁组件，迟到结果释放且不再启动材质生成', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final page = ValueNotifier(Colors.green);
    addTearDown(page.dispose);
    await tester.pumpWidget(_scene(page));
    await _flush(tester);
    final client = _client(tester);
    final pending = Completer<ui.Image>();
    client.controller.captureOverride = (_, _, _) => pending.future;
    page.value = Colors.blue;
    await tester.pump();
    await _flush(tester, 2);
    await tester.pumpWidget(const SizedBox());
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
    final picture = recorder.endRecording();
    final lateImage = (await tester.runAsync(() => picture.toImage(4, 4)))!;
    picture.dispose();
    pending.complete(lateImage);
    await _flush(tester, 2);
    expect(lateImage.debugDisposed, isTrue);
    expect(client.raw, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('遗漏背景源提供可定位诊断，仍保留磨砂回退', (tester) async {
    final errors = <FlutterErrorDetails>[];
    await tester.pumpWidget(
      MaterialApp(
        home: LiquidGlassBackdropScope(
          forceTexture: true,
          onError: errors.add,
          child: const Center(
            child: SizedBox(width: 300, height: 56, child: _Surface()),
          ),
        ),
      ),
    );
    await _flush(tester, 2);
    expect(errors, hasLength(1));
    expect(
      errors.single.exceptionAsString(),
      contains('缺少 LiquidGlassBackdrop'),
    );
    await tester.pumpWidget(const SizedBox());
    await _flush(tester, 2);
  });
}
