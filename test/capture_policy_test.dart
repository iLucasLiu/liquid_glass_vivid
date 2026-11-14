import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/src/capture_quality.dart';
import 'package:liquid_glass_vivid/src/capture_retry_policy.dart';

void main() {
  test('默认质量不降低普通导航 DPR，长边、面积和多实例常驻预算均受限', () {
    const full = LiquidGlassCaptureQuality.full;
    expect(
      capturePixelRatio(
        width: 460,
        height: 220,
        deviceRatio: 3,
        quality: full,
        clients: 1,
      ),
      3,
    );
    const limit = LiquidGlassCaptureQuality(
      maxTextureSide: 512,
      maxTexturePixels: 64000,
      maxTotalTexturePixels: 96000,
    );
    for (final size in [(8000.0, 150.0), (150.0, 8000.0), (1200.0, 1200.0)]) {
      for (final clients in [1, 2, 4]) {
        final r = capturePixelRatio(
          width: size.$1,
          height: size.$2,
          deviceRatio: 4,
          quality: limit,
          clients: clients,
        );
        final w = (size.$1 * r + 2).ceil();
        final h = (size.$2 * r + 2).ceil();
        expect(math.max(w, h), lessThanOrEqualTo(512));
        // 捕获实际向外取整至多额外两个像素，连续尺寸公式的上界包含这份余量。
        expect(
          (size.$1 * r + 2) * (size.$2 * r + 2),
          lessThanOrEqualTo(96000 / (2 * clients) + .01),
        );
        expect(r, greaterThan(0));
      }
    }
  });

  test('截图错误指数退避，同一静止请求最多两次自动补试，新请求和成功后可恢复', () {
    final policy = CaptureRetryPolicy();
    var now = Duration.zero;
    for (var attempt = 0; attempt < 3; attempt++) {
      expect(policy.allows('页面一'), isTrue);
      policy.started(now);
      policy.failed('页面一', now);
      expect(
        policy.delay(now, Duration.zero),
        Duration(milliseconds: 100 * (1 << attempt)),
      );
      now += policy.delay(now, Duration.zero);
    }
    expect(policy.allows('页面一'), isFalse);
    expect(policy.allows('页面二'), isTrue);
    policy.succeeded();
    expect(policy.allows('页面一'), isTrue);
    expect(policy.delay(now, Duration.zero), Duration.zero);
  });

  test('采样节流按开始时间计，不因每个页面重绘重新推迟截止时间', () {
    final policy = CaptureRetryPolicy();
    policy.started(const Duration(milliseconds: 10));
    expect(
      policy.delay(
        const Duration(milliseconds: 20),
        const Duration(milliseconds: 33),
      ),
      const Duration(milliseconds: 23),
    );
    expect(
      policy.delay(
        const Duration(milliseconds: 43),
        const Duration(milliseconds: 33),
      ),
      Duration.zero,
    );
  });
}
