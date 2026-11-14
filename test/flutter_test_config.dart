import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/src/shader_programs.dart';

/// 独立包与宿主的 shader 编译键不同，直接探测实际编译资源，不使用文件读取替代。
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  try {
    await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
    useLocalShaderAssetsForTesting();
  } catch (error) {
    // 宿主只编译带包前缀的资源；其他错误保留，不能把 shader 问题掩盖成路径回退。
    if (!error.toString().contains(
      "Asset 'shaders/liquid_glass.frag' not found",
    )) {
      rethrow;
    }
  }
  await testMain();
}
