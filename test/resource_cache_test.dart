import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_vivid/src/content_texture_cache.dart';
import 'package:liquid_glass_vivid/src/shader_programs.dart';

void main() {
  test('未绘制成功不提交版本，补帧成功后才复用纹理', () {
    final frames = <void Function()>[];
    final released = <String>[];
    var attempts = 0;
    var changed = 0;
    final cache = ContentTextureCache<String>(
      schedule: frames.add,
      capture: (_) => ++attempts == 1 ? null : '已绘制',
      onChanged: () => changed++,
      release: released.add,
      onError: (error, _) => fail('$error'),
    );
    cache.request('内容', 2);
    frames.removeAt(0)();
    expect(cache.value, isNull);
    expect(frames, hasLength(1));
    frames.removeAt(0)();
    cache.request('内容', 2);
    expect(cache.value, '已绘制');
    expect(changed, 1);
    expect(frames, isEmpty);
    cache.dispose();
    expect(released, ['已绘制']);
  });

  test('合并等待中的版本与像素比，旧结果不会覆盖新请求', () {
    final frames = <void Function()>[];
    final ratios = <double>[];
    final released = <String>[];
    late ContentTextureCache<String> cache;
    cache = ContentTextureCache<String>(
      schedule: frames.add,
      capture: (ratio) {
        ratios.add(ratio);
        if (ratios.length == 1) cache.request('更新', 3);
        return '$ratio';
      },
      onChanged: () {},
      release: released.add,
      onError: (error, _) => fail('$error'),
    );
    cache.request('初始', 1);
    cache.request('新内容', 2);
    expect(frames, hasLength(1));
    frames.removeAt(0)();
    expect(cache.value, isNull);
    expect(released, ['2.0']);
    frames.removeAt(0)();
    expect(ratios, [2, 3]);
    expect(cache.value, '3.0');
    cache.dispose();
  });

  test('隐藏内容不会无限补帧，同版本再次请求仍可重试，销毁撤销回调', () {
    final frames = <void Function()>[];
    var ready = false;
    var changed = 0;
    final released = <String>[];
    final cache = ContentTextureCache<String>(
      schedule: frames.add,
      capture: (_) => ready ? '纹理' : null,
      onChanged: () => changed++,
      release: released.add,
      onError: (error, _) => fail('$error'),
    );
    cache.request('版本', 1);
    frames.removeAt(0)();
    frames.removeAt(0)();
    expect(frames, isEmpty);
    ready = true;
    cache.request('版本', 1);
    frames.removeAt(0)();
    expect(cache.value, '纹理');
    expect(changed, 1);
    cache.request('下一版', 2);
    cache.dispose();
    frames.removeAt(0)();
    expect(changed, 1);
    expect(released, ['纹理']);
  });

  test('截图异常后保留旧纹理并允许成功重试', () {
    final frames = <void Function()>[];
    var shouldFail = false;
    var errors = 0;
    final cache = ContentTextureCache<String>(
      schedule: frames.add,
      capture: (ratio) {
        if (shouldFail) throw StateError('绘制未就绪');
        return '$ratio';
      },
      onChanged: () {},
      release: (_) {},
      onError: (_, _) => errors++,
    );
    cache.request('旧版', 1);
    frames.removeAt(0)();
    shouldFail = true;
    cache.request('新版', 2);
    frames.removeAt(0)();
    expect(cache.value, '1.0');
    shouldFail = false;
    frames.removeAt(0)();
    expect(cache.value, '2.0');
    expect(errors, 1);
    cache.dispose();
  });

  test('持续截图异常最多重试一次且不在动画帧刷屏，版本变化后恢复', () {
    final frames = <void Function()>[];
    var attempts = 0;
    var errors = 0;
    var ready = false;
    final cache = ContentTextureCache<String>(
      schedule: frames.add,
      capture: (_) {
        attempts++;
        if (!ready) throw StateError('后端暂不支持');
        return '已恢复';
      },
      onChanged: () {},
      release: (_) {},
      onError: (_, _) => errors++,
    );
    cache.request('第一版', 1);
    frames.removeAt(0)();
    frames.removeAt(0)();
    for (var i = 0; i < 30; i++) {
      cache.request('第一版', 1);
    }
    expect(attempts, 2);
    expect(errors, 1);
    expect(frames, isEmpty);
    ready = true;
    cache.request('第二版', 1);
    frames.removeAt(0)();
    expect(cache.value, '已恢复');
    cache.dispose();
  });

  test('着色器并发请求复用，失败后重试，背景失败不影响前景缓存', () async {
    final requests = <String, List<Completer<String>>>{};
    final cache = ShaderProgramCache<String>((asset) {
      final completer = Completer<String>();
      requests.putIfAbsent(asset, () => []).add(completer);
      return completer.future;
    });
    final failed = cache.get('背景');
    expect(cache.get('背景'), same(failed));
    final failure = expectLater(failed, throwsStateError);
    await Future<void>.delayed(Duration.zero);
    requests['背景']!.single.completeError(StateError('资源尚未就绪'));
    await failure;
    final retry = cache.get('背景');
    final content = cache.get('前景');
    await Future<void>.delayed(Duration.zero);
    requests['背景']!.last.complete('背景程序');
    requests['前景']!.single.complete('前景程序');
    expect(await retry, '背景程序');
    expect(await content, '前景程序');
    expect(cache.get('背景'), same(retry));
    expect(cache.get('前景'), same(content));
    expect(requests['背景'], hasLength(2));
    expect(requests['前景'], hasLength(1));
  });
}
