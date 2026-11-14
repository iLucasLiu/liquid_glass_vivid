import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';
import 'package:liquid_glass_vivid/src/backdrop_source.dart'
    show TextureGlassLayer;

Future<void> finishCapture(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

void main() {
  testWidgets('纹理背景局部捕获、对齐页面、排除导航，静止与透镜移动复用，页面重绘更新', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(LiquidGlassShaders.preload);
    final color = ValueNotifier<Color>(Colors.green);
    final lens = ValueNotifier<Rect>(const Rect.fromLTWH(4, 4, 80, 48));
    final hidden = ValueNotifier<bool>(false);
    final tint = ValueNotifier<double>(0);
    addTearDown(tint.dispose);
    addTearDown(hidden.dispose);
    addTearDown(color.dispose);
    addTearDown(lens.dispose);
    var paints = 0;
    final link = LayerLink();
    final captureKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: captureKey,
            child: LiquidGlassBackdropScope(
              forceTexture: true,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: LiquidGlassBackdrop(
                      child: CompositedTransformTarget(
                        link: link,
                        child: RepaintBoundary(
                          child: ValueListenableBuilder<Color>(
                            valueListenable: color,
                            builder: (_, value, _) => CustomPaint(
                              painter: _Page(value, () => paints++),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 100,
                    top: 120,
                    width: 300,
                    height: 56,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: hidden,
                      builder: (_, value, child) =>
                          Offstage(offstage: value, child: child),
                      child: ValueListenableBuilder<Rect>(
                        valueListenable: lens,
                        builder: (_, value, _) =>
                            ValueListenableBuilder<double>(
                              valueListenable: tint,
                              builder: (_, material, _) => LiquidGlassSurface(
                                lens: value,
                                tint: material,
                                materialProgress: 0,
                                child: const Align(
                                  alignment: Alignment.centerLeft,
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: ColoredBox(color: Colors.red),
                                  ),
                                ),
                              ),
                            ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await finishCapture(tester);
    final layer = tester.widget<TextureGlassLayer>(
      find.byType(TextureGlassLayer).last,
    );
    final client = layer.client;
    expect(client.raw, isNotNull, reason: 'Skia 下也要获得背景纹理');
    expect(client.raw!.width, lessThan(600), reason: '只捕获导航附近，不能截整屏');
    final raw = client.raw!;
    final rawPixels = (await tester.runAsync(
      () => raw.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    final sampleX = (110 - client.bounds.left).floor();
    final sampleY = (148 - client.bounds.top).floor();
    final index = (sampleY * raw.width + sampleX) * 4;
    expect(
      rawPixels.getUint8(index + 1),
      greaterThan(rawPixels.getUint8(index)),
      reason: '红色导航不能被递归捕入绿色页面纹理',
    );
    final initialPaints = paints;
    await tester.pump(const Duration(seconds: 1));
    await finishCapture(tester);
    expect(client.raw, same(raw));
    expect(paints, initialPaints, reason: '捕获和导航重绘不能引发页面自我刷新');
    lens.value = const Rect.fromLTWH(110, 4, 80, 48);
    await finishCapture(tester);
    expect(client.raw, same(raw), reason: '透镜内部移动不需要重截背景');
    final originalBlur = client.blurred;
    tint.value = .9;
    await finishCapture(tester);
    expect(client.raw, same(raw), reason: '仅改变磨砂强度复用页面原图');
    expect(client.blurred, isNot(same(originalBlur)));
    for (var step = 0; step < 8; step++) {
      tint.value = step / 8;
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
    }
    await finishCapture(tester);
    expect(client.raw, same(raw), reason: '连续调节通透感不能反复作废页面捕获');
    color.value = Colors.blue;
    await finishCapture(tester);
    expect(client.raw, isNot(same(raw)));
    final next = client.raw!;
    final nextPixels = (await tester.runAsync(
      () => next.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    expect(
      nextPixels.getUint8(index + 2),
      greaterThan(nextPixels.getUint8(index + 1)),
      reason: '背景颜色变化后不得停留在旧纹理',
    );
    // 实际合成像素也须来自新页面，避免仅更新缓存却未绘制着色器。
    final boundary =
        captureKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final frame = boundary.toImageSync();
    final pixels = (await tester.runAsync(
      () => frame.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    final pixel = (148 * frame.width + 350) * 4;
    expect(pixels.getUint8(pixel + 2), greaterThan(pixels.getUint8(pixel + 1)));
    frame.dispose();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    color.value = Colors.purple;
    await finishCapture(tester);
    expect(client.raw, same(next), reason: '后台不捕获页面');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await finishCapture(tester);
    final resumed = client.raw;
    expect(resumed, isNot(same(next)), reason: '恢复前台捕获最新背景');
    hidden.value = true;
    await tester.pump();
    color.value = Colors.orange;
    await finishCapture(tester);
    expect(client.raw, same(resumed), reason: '隐藏导航不应持续捕获页面');
    hidden.value = false;
    await finishCapture(tester);
    expect(client.raw, isNot(same(resumed)), reason: '重新显示后补采最新页面');
    await tester.pumpWidget(const SizedBox());
    await finishCapture(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('纹理输入在页面偏移与导航缩放后仍对齐，窄边保留反像折返', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(LiquidGlassShaders.preload);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: key,
            child: LiquidGlassBackdropScope(
              forceTexture: true,
              child: Stack(
                children: [
                  const Positioned.fill(
                    left: 40,
                    top: 20,
                    child: LiquidGlassBackdrop(
                      child: CustomPaint(painter: _Coordinates()),
                    ),
                  ),
                  Positioned(
                    left: 100,
                    top: 120,
                    width: 300,
                    height: 56,
                    child: Transform.scale(
                      scale: 1.1,
                      child: const LiquidGlassSurface(
                        lens: Rect.fromLTWH(4, 4, 80, 48),
                        tint: 0,
                        materialProgress: 0,
                        child: SizedBox.expand(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await finishCapture(tester);
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final frame = boundary.toImageSync();
    final pixels = (await tester.runAsync(
      () => frame.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    int channel(int x, int y, int component) =>
        pixels.getUint8((y * frame.width + x) * 4 + component);
    double expected(int coordinate, int origin, int extent) =>
        (32 + 188 * (coordinate + .5 - origin) / extent) * .975 + 255 * .025;
    expect(
      channel(320, 148, 0),
      closeTo(expected(320, 40, 760), 2),
      reason: '横向坐标不能重复计入页面偏移或导航缩放',
    );
    expect(channel(320, 148, 1), closeTo(expected(148, 20, 580), 2));
    // 上边缘从内部向边界采样先反向再正向，不能退化成普通透明叠层。
    expect(channel(320, 120, 1), greaterThan(channel(320, 124, 1)));
    expect(channel(320, 124, 1), lessThan(channel(320, 132, 1)));
    frame.dispose();
    await tester.pumpWidget(const SizedBox());
    await finishCapture(tester);
    expect(tester.takeException(), isNull);
  });
}

class _Coordinates extends CustomPainter {
  const _Coordinates();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(size.width, 0), [
          const Color(0xFF200020),
          const Color(0xFFDC0020),
        ]),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
          const Color(0xFF002000),
          const Color(0xFF00DC00),
        ]),
    );
  }

  @override
  bool shouldRepaint(_Coordinates oldDelegate) => false;
}

class _Page extends CustomPainter {
  _Page(this.color, this.onPaint);
  final Color color;
  final VoidCallback onPaint;
  @override
  void paint(Canvas canvas, Size size) {
    onPaint();
    canvas.drawColor(color, BlendMode.src);
  }

  @override
  bool shouldRepaint(_Page oldDelegate) => color != oldDelegate.color;
}
