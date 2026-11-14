import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';
import 'package:liquid_glass_vivid/src/material_compat.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final vertical in [false, true]) {
    test('清透外壳窄边保留一次反像，直边圆弧与中心取景正确 vertical=$vertical', () async {
      final width = vertical ? 56 : 300;
      final height = vertical ? 300 : 56;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final paint = Paint()..isAntiAlias = false;
      // 红绿分别编码背景横纵坐标，边缘取景是否移动与折返可直接从像素判断。
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          paint.color = Color.fromARGB(
            255,
            32 + (188 * x / width).round(),
            32 + (188 * y / height).round(),
            32,
          );
          canvas.drawRect(
            Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
            paint,
          );
        }
      }
      final picture = recorder.endRecording();
      final input = await picture.toImage(width, height);
      picture.dispose();
      final original = (await input.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final program = await LiquidGlassShaders.loadBackground();
      final shader = program.fragmentShader();
      for (final pressed in [0.0, 1.0]) {
        shader
          ..setFloat(0, width.toDouble())
          ..setFloat(1, height.toDouble())
          ..setFloat(2, 0)
          ..setFloat(3, 0)
          ..setFloat(4, width.toDouble())
          ..setFloat(5, height.toDouble())
          ..setFloat(6, .5)
          ..setFloat(7, .5)
          ..setFloat(8, (vertical ? 62 : 110) / width)
          ..setFloat(9, (vertical ? 110 : 62) / height)
          ..setFloat(10, pressed)
          ..setFloat(11, 0)
          ..setFloat(12, 0)
          ..setFloat(13, 1)
          ..setImageSampler(0, input, filterQuality: ui.FilterQuality.low);
        final outputRecorder = ui.PictureRecorder();
        Canvas(outputRecorder).drawRect(
          Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
          Paint()..shader = shader,
        );
        final outputPicture = outputRecorder.endRecording();
        final output = await outputPicture.toImage(width, height);
        outputPicture.dispose();
        final pixels = (await output.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        int channel(int x, int y, int channel) =>
            pixels.getUint8((y * width + x) * 4 + channel);
        int source(int x, int y, int channel) =>
            original.getUint8((y * width + x) * 4 + channel);
        final main = vertical ? 28 : 60;
        final cross = vertical ? 60 : 28;
        expect(
          channel(main, 1, 1),
          greaterThan(source(main, 1, 1)),
          reason: '上缘向内取景，包含圆弧端头',
        );
        expect(
          channel(main, height - 2, 1),
          lessThan(source(main, height - 2, 1)),
          reason: '下缘向内取景',
        );
        expect(
          channel(1, cross, 0),
          greaterThan(source(1, cross, 0)),
          reason: '左缘向内取景',
        );
        expect(
          channel(width - 2, cross, 0),
          lessThan(source(width - 2, cross, 0)),
          reason: '右缘向内取景',
        );
        // 历史需求允许窄边有意折返；限制为一次方向切换，不能误把反像当成重影清除。
        // 深处仍回到正向单像，不能把整张导航背景叠加复制。
        for (final values in [
          [for (var i = 0; i < 16; i++) channel(main, i, 1)],
          [for (var i = 0; i < 16; i++) channel(i, cross, 0)],
        ]) {
          final directions = [
            for (var i = 1; i < values.length; i++)
              if (values[i] != values[i - 1]) (values[i] - values[i - 1]).sign,
          ];
          expect(directions.first, -1, reason: '边缘须形成反像取景');
          expect(directions.last, 1, reason: '离开窄边后恢复正向取景');
          final turns = [
            for (var i = 1; i < directions.length; i++)
              if (directions[i] != directions[i - 1]) i,
          ];
          expect(turns, hasLength(1), reason: '只允许窄边一次折返，不反复复制背景文字');
        }
        expect(channel(main, cross, 0), closeTo(source(main, cross, 0), 1));
        expect(channel(main, cross, 1), closeTo(source(main, cross, 1), 1));
        output.dispose();
      }
      shader.dispose();
      input.dispose();
    });
  }
}
