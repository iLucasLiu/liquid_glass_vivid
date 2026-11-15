import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/backdrop_source.dart'
    show TextureGlassLayer, GlassBackdropClient;
import 'package:liquid_glass_vivid/src/material_compat.dart';

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Widget _scene(
  ValueNotifier<int> count,
  ValueNotifier<Color> color, {
  bool differentTint = false,
}) => MaterialApp(
  home: Scaffold(
    body: LiquidGlassBackdropScope(
      forceTexture: true,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LiquidGlassBackdrop(
            child: ValueListenableBuilder(
              valueListenable: color,
              builder: (_, value, _) => ColoredBox(color: value),
            ),
          ),
          Positioned(
            left: 30,
            top: 60,
            child: ValueListenableBuilder(
              valueListenable: count,
              builder: (_, value, _) => Row(
                children: [
                  for (var i = 0; i < value; i++)
                    LiquidGlassButton(
                      key: ValueKey(i),
                      onPressed: () {},
                      tint: differentTint && i.isOdd ? .8 : .12,
                      child: Text('项 $i'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  ),
);

List<GlassBackdropClient> _clients(WidgetTester tester) => tester
    .widgetList<TextureGlassLayer>(find.byType(TextureGlassLayer))
    .map((layer) => layer.client)
    .toSet()
    .toList();

void main() {
  testWidgets('共享捕获失败保留旧纹理，停止重试后页面变化可恢复', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final count = ValueNotifier(3);
    final color = ValueNotifier<Color>(Colors.red);
    addTearDown(count.dispose);
    addTearDown(color.dispose);
    await tester.pumpWidget(_scene(count, color));
    await _flush(tester);
    final clients = _clients(tester);
    final originals = clients.map((c) => c.raw).toList();
    var failures = 0;
    var reports = 0;
    clients.first.controller.configure(
      LiquidGlassCaptureQuality.full,
      (_) => reports++,
    );
    clients.first.controller.captureOverride = (_, _, _) {
      failures++;
      return Future<ui.Image>.error(StateError('共享捕获失败'));
    };
    color.value = Colors.blue;
    await _flush(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await _flush(tester);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await _flush(tester);
    expect(failures, 3);
    expect(reports, 1);
    for (var i = 0; i < clients.length; i++) {
      expect(clients[i].raw, same(originals[i]));
    }
    clients.first.controller.captureOverride = null;
    color.value = Colors.green;
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 450)),
    );
    await tester.pump(const Duration(milliseconds: 450));
    await _flush(tester);
    expect(clients.every((c) => c.raw != originals.first), isTrue);
    expect(clients.every((c) => c.raw!.isCloneOf(clients.first.raw!)), isTrue);
    await tester.pumpWidget(const SizedBox());
    await _flush(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('相邻同材质按钮一次捕获，独立句柄释放且像素仍取自正文', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final count = ValueNotifier(4);
    final color = ValueNotifier<Color>(Colors.red);
    addTearDown(count.dispose);
    addTearDown(color.dispose);
    await tester.pumpWidget(_scene(count, color));
    await _flush(tester);
    final clients = _clients(tester);
    expect(clients, hasLength(4));
    var captures = 0;
    clients.first.controller.captureOverride = (source, bounds, ratio) {
      captures++;
      return source.capture(bounds, ratio);
    };
    color.value = Colors.blue;
    await _flush(tester);
    expect(captures, 1, reason: '同一次页面更新不应为四个相邻按钮重复取样');
    final raw = clients.first.raw!;
    expect(clients.every((c) => c.raw!.isCloneOf(raw)), isTrue);
    final blurred = clients.first.blurred!;
    expect(clients.every((c) => c.blurred!.isCloneOf(blurred)), isTrue);
    final bytes = (await tester.runAsync(
      () => raw.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    final point = clients.first.bounds.center;
    final index =
        ((point.dy - clients.first.bounds.top).floor() * raw.width +
            (point.dx - clients.first.bounds.left).floor()) *
        4;
    expect(bytes.getUint8(index + 2), greaterThan(bytes.getUint8(index)));
    final removed = clients.last.raw!;
    count.value = 3;
    await _flush(tester);
    expect(removed.debugDisposed, isTrue);
    expect(_clients(tester).every((c) => !c.raw!.debugDisposed), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await _flush(tester);
  });

  testWidgets('不同磨砂强度不共用材质，批量销毁后迟到图像被释放', (tester) async {
    await tester.runAsync(LiquidGlassShaders.preload);
    final count = ValueNotifier(4);
    final color = ValueNotifier<Color>(Colors.red);
    addTearDown(count.dispose);
    addTearDown(color.dispose);
    await tester.pumpWidget(_scene(count, color, differentTint: true));
    await _flush(tester);
    final clients = _clients(tester);
    expect(clients[0].blurred!.isCloneOf(clients[2].blurred!), isTrue);
    expect(clients[0].blurred!.isCloneOf(clients[1].blurred!), isFalse);
    final pending = <Completer<ui.Image>>[];
    clients.first.controller.captureOverride = (_, _, _) {
      final request = Completer<ui.Image>();
      pending.add(request);
      return request.future;
    };
    color.value = Colors.blue;
    await tester.pump();
    await tester.pump();
    expect(pending, hasLength(2));
    await tester.pumpWidget(const SizedBox());
    for (final request in pending) {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
      final picture = recorder.endRecording();
      final image = (await tester.runAsync(() => picture.toImage(4, 4)))!;
      picture.dispose();
      request.complete(image);
      await _flush(tester);
      expect(image.debugDisposed, isTrue);
    }
    expect(clients.every((c) => c.raw == null && c.blurred == null), isTrue);
    expect(tester.takeException(), isNull);
  });
}
