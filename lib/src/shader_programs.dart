import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;

/// 成功的程序与并发加载共用；失败项移除，后续实例可以重新加载。
class ShaderProgramCache<T> {
  ShaderProgramCache(this.load);
  final Future<T> Function(String) load;
  final Map<String, Future<T>> _entries = {};

  Future<T> get(String asset) => _entries.putIfAbsent(asset, () {
    return Future<T>.sync(() => load(asset)).then(
      (program) => program,
      onError: (Object error, StackTrace stack) {
        _entries.remove(asset);
        Error.throwWithStackTrace(error, stack);
      },
    );
  });
}

/// 可在首屏显示前预热程序；每个组件仍独立持有可变的着色器实例。
abstract final class LiquidGlassShaders {
  static final _cache = ShaderProgramCache(ui.FragmentProgram.fromAsset);
  static var _prefix = 'packages/liquid_glass_vivid/shaders/';

  static Future<ui.FragmentProgram> loadBackground() =>
      _cache.get('${_prefix}liquid_glass.frag');

  static Future<ui.FragmentProgram> loadContent() =>
      _cache.get('${_prefix}liquid_glass_content.frag');

  /// 背景程序也可作为 Canvas shader 使用，预热不再取决于背景滤镜能力。
  static Future<void> preload() async {
    await Future.wait([loadContent(), loadBackground()]);
  }
}

/// 独立包测试的 shader 位于自身资源根目录；宿主应用继续使用包前缀。
@visibleForTesting
void useLocalShaderAssetsForTesting() {
  assert(() {
    LiquidGlassShaders._prefix = 'shaders/';
    return true;
  }());
}
