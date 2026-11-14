import 'dart:convert';
import 'dart:io';

/// 按当前 SDK 生成隔离的 Android 宿主，兼容不同 Flutter 的原生工具要求。
/// 示例 Dart 代码和本地组件仍来自源码，生成结果只存放在 example/build 下。
Future<void> main(List<String> arguments) async {
  if (arguments.contains('--help') || arguments.contains('-h')) {
    stdout.writeln('用法：dart run tool/android_example.dart [-d 设备]');
    stdout.writeln('构建：dart run tool/android_example.dart --build --debug');
    stdout.writeln('其余参数传给 flutter run 或 flutter build apk。');
    return;
  }
  try {
    await _launch(arguments);
  } catch (error) {
    stderr.writeln('Android 示例失败：$error');
    exitCode = 1;
  }
}

Future<void> _launch(List<String> arguments) async {
  final root = File.fromUri(Platform.script).parent.parent;
  final flutter = _flutterExecutable();
  final version = await Process.run(flutter, [
    '--version',
    '--machine',
  ], runInShell: Platform.isWindows);
  if (version.exitCode != 0) {
    throw StateError('无法读取所选 Flutter SDK：${version.stderr}');
  }
  final sdk = jsonDecode(version.stdout as String) as Map<String, dynamic>;
  final revision = (sdk['frameworkRevision'] as String).replaceAll(
    RegExp(r'[^a-zA-Z0-9._-]'),
    '_',
  );
  final key = revision.length > 12 ? revision.substring(0, 12) : revision;
  final host = Directory(_join(root.path, 'example/build/android-hosts/$key'));
  final marker = File(_join(host.path, '.liquid_glass_host'));

  // 不覆盖调用者已有的工程；只复用由本工具为同一源码创建的缓存目录。
  if (host.existsSync() &&
      (!marker.existsSync() || marker.readAsStringSync() != root.path)) {
    throw StateError('目标目录不属于本工具，已停止：${host.path}');
  }
  host.createSync(recursive: true);
  marker.writeAsStringSync(root.path);
  if (!File(_join(host.path, 'android/app/build.gradle.kts')).existsSync()) {
    await _run(flutter, [
      'create',
      '--platforms=android',
      '--project-name=liquid_glass_example',
      '--org=com.example',
      '--no-pub',
      host.path,
    ]);
  }

  // 保留 SDK 生成的原生配置与默认依赖，仅注入组件路径并同步示例界面。
  final pubspec = File(_join(host.path, 'pubspec.yaml'));
  var yaml = pubspec.readAsStringSync();
  if (!yaml.contains('\n  liquid_glass_vivid:')) {
    yaml = yaml.replaceFirst(
      '\ndependencies:\n',
      '\ndependencies:\n  liquid_glass_vivid:\n'
          '    path: ${jsonEncode(root.path)}\n',
    );
    pubspec.writeAsStringSync(yaml);
  }
  // 同步真实示例测试，替换模板中仍引用 MyApp 的默认测试。
  for (final folder in ['lib', 'test']) {
    final source = Directory(_join(root.path, 'example/$folder'));
    for (final entity in source.listSync(recursive: true, followLinks: false)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final relative = entity.path.substring(source.path.length + 1);
      final target = File(_join(host.path, '$folder/$relative'));
      target.parent.createSync(recursive: true);
      entity.copySync(target.path);
    }
  }
  stdout.writeln('使用 Flutter ${sdk['frameworkVersion']} 的 Android 宿主。');
  await _run(flutter, ['pub', 'get'], directory: host.path);
  final forwarded = List<String>.of(arguments);
  final build = forwarded.remove('--build');
  await _run(flutter, [
    if (build) ...['build', 'apk'] else 'run',
    '--no-pub',
    ...forwarded,
  ], directory: host.path);
}

/// 优先复用与 Dart 同属的 Flutter SDK，允许宿主显式指定已有包装脚本。
String _flutterExecutable() {
  final configured = Platform.environment['FLUTTER_BIN'];
  if (configured != null && configured.isNotEmpty) return configured;
  final bin = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  final candidate = File(
    _join(bin.path, Platform.isWindows ? 'flutter.bat' : 'flutter'),
  );
  return candidate.existsSync() ? candidate.path : 'flutter';
}

String _join(String base, String relative) =>
    '$base${Platform.pathSeparator}${relative.replaceAll('/', Platform.pathSeparator)}';

/// 保留编译输出和退出状态，原生错误不得被启动脚本吞掉。
Future<void> _run(
  String executable,
  List<String> arguments, {
  String? directory,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    workingDirectory: directory,
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
  );
  final code = await process.exitCode;
  if (code != 0) throw ProcessException(executable, arguments, '命令失败', code);
}
