import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// 兼容背景纹理的质量与资源预算，不改变原生滤镜或图标纹理清晰度。
@immutable
class LiquidGlassCaptureQuality {
  const LiquidGlassCaptureQuality({
    this.pixelRatioLimit = double.infinity,
    this.maxTextureSide = 4096,
    this.maxTexturePixels = 4 * 1024 * 1024,
    this.maxTotalTexturePixels = 8 * 1024 * 1024,
    this.minUpdateInterval = Duration.zero,
  }) : assert(pixelRatioLimit > 0),
       assert(maxTextureSide >= 16),
       assert(maxTexturePixels >= 64),
       assert(maxTotalTexturePixels >= 128);

  /// 默认保持设备像素比与逐帧更新，纹理大小仍受预算限制。
  static const full = LiquidGlassCaptureQuality();

  /// 低功耗场景可主动选用；光学公式不变，仅限制背景分辨率与更新频率。
  static const balanced = LiquidGlassCaptureQuality(
    pixelRatioLimit: 2,
    minUpdateInterval: Duration(milliseconds: 33),
  );

  final double pixelRatioLimit;
  final int maxTextureSide;
  final int maxTexturePixels;

  /// 同一作用域所有实例的常驻原图与磨砂图共享此像素预算。
  /// 在途结果、GPU 中间表面及引擎缓存可能额外占用内存，不等同于显存硬上限。
  final int maxTotalTexturePixels;
  final Duration minUpdateInterval;

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassCaptureQuality &&
      pixelRatioLimit == other.pixelRatioLimit &&
      maxTextureSide == other.maxTextureSide &&
      maxTexturePixels == other.maxTexturePixels &&
      maxTotalTexturePixels == other.maxTotalTexturePixels &&
      minUpdateInterval == other.minUpdateInterval;
  @override
  int get hashCode => Object.hash(
    pixelRatioLimit,
    maxTextureSide,
    maxTexturePixels,
    maxTotalTexturePixels,
    minUpdateInterval,
  );
}

/// 向外取整加浮点误差共预留三个像素，边长和面积同时受限。
double capturePixelRatio({
  required double width,
  required double height,
  required double deviceRatio,
  required LiquidGlassCaptureQuality quality,
  required int clients,
}) {
  final pixels = math.min(
    quality.maxTexturePixels,
    quality.maxTotalTexturePixels ~/ (2 * math.max(1, clients)),
  );
  final sum = (width + height) * 1.5;
  final areaLimit = math.max(1, pixels - 9).toDouble();
  final areaRatio =
      areaLimit / (math.sqrt(sum * sum + width * height * areaLimit) + sum);
  return [
    deviceRatio,
    quality.pixelRatioLimit,
    (quality.maxTextureSide - 3) / math.max(width, height),
    areaRatio,
  ].reduce(math.min);
}
