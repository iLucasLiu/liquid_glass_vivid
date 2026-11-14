import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

void main() {
  testWidgets('折射硬边纹理经过亚像素采样后保留平滑过渡', (tester) async {
    // 硬边源图不自带灰阶；只有真正的插值才能在折射后的笔画边缘产生过渡像素。
    await tester.runAsync(LiquidGlassShaders.preload);
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: const SizedBox(
                width: 300,
                height: 56,
                child: LiquidGlassSurface(
                  lens: Rect.fromLTWH(95, -3, 110, 62),
                  materialProgress: 1,
                  lensChild: CustomPaint(painter: _HardEdgedInk()),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // 引擎资源加载在真实异步区完成，再推进帧才能覆盖实际着色器路径。
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = boundary.toImageSync();
    final data = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    var intermediate = 0;
    var solid = 0;
    // 只检查透镜内部，避开外壳高光、阴影和裁剪抗锯齿，防止误把材质当成笔画插值。
    for (var y = 12; y < 43; y++) {
      for (var x = 120; x < 180; x++) {
        final offset = (y * image.width + x) * 4;
        final red = data.getUint8(offset);
        if (red > 40 && red < 230) intermediate++;
        if (red > 250) solid++;
      }
    }
    image.dispose();
    expect(solid, greaterThan(30), reason: '笔画内部仍保持清晰实色');
    expect(intermediate, greaterThan(15), reason: '亚像素边缘应有插值，而不是重复最近的整块像素');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}

class _HardEdgedInk extends CustomPainter {
  const _HardEdgedInk();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(140, 13)
      ..lineTo(147, 13)
      ..lineTo(160, 43)
      ..lineTo(153, 43)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_HardEdgedInk oldDelegate) => false;
}
