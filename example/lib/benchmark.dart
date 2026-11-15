import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_vivid/liquid_glass_vivid.dart';

import 'src/material_compat.dart';

/// 独立原生 Profile 入口，不进入普通示例或组件运行路径。
/// 先预热两秒，再往返滚动十二秒；日志可与同设备、同 SDK 的修改前结果比较。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LiquidGlassShaders.preload();
  runApp(const MaterialApp(home: _Benchmark()));
}

class _Benchmark extends StatefulWidget {
  const _Benchmark();
  @override
  State<_Benchmark> createState() => _BenchmarkState();
}

class _BenchmarkState extends State<_Benchmark> {
  final _scroll = ScrollController();
  final _frames = <FrameTiming>[];
  final _rss = <int>[];
  Timer? _memory;
  int _start = 0;
  int _end = 0;
  bool _done = false;
  static const _balanced = bool.fromEnvironment('GLASS_PROFILE_BALANCED');
  static const _buttons = int.fromEnvironment(
    'GLASS_PROFILE_BUTTONS',
    defaultValue: 8,
  );

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final frame in timings) {
      final stamp = frame.timestampInMicroseconds(FramePhase.buildStart);
      if (_start != 0 && stamp >= _start && (_end == 0 || stamp <= _end)) {
        _frames.add(frame);
      }
    }
  }

  Future<void> _measure() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    _start = developer.Timeline.now;
    _rss.add(ProcessInfo.currentRss);
    _memory = Timer.periodic(const Duration(seconds: 1), (_) {
      _rss.add(ProcessInfo.currentRss);
    });
    for (var pass = 0; pass < 4 && mounted; pass++) {
      await _scroll.animateTo(
        pass.isEven ? 720 : 0,
        duration: const Duration(seconds: 3),
        curve: Curves.linear,
      );
    }
    if (!mounted) return;
    _end = developer.Timeline.now;
    _memory?.cancel();
    // 引擎按批次上报，等最后一批到达；按时间戳排除冷启动与收尾帧。
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    final ui =
        _frames.map((f) => f.buildDuration.inMicroseconds / 1000).toList()
          ..sort();
    final raster =
        _frames.map((f) => f.rasterDuration.inMicroseconds / 1000).toList()
          ..sort();
    double percentile(List<double> values, double p) =>
        values.isEmpty ? 0 : values[((values.length - 1) * p).ceil()];
    Map<String, double> distribution(List<double> values) => {
      for (final p in [.50, .95, .99])
        'p${(p * 100).round()}': percentile(values, p),
    };
    final report = {
      'label': const String.fromEnvironment(
        'GLASS_PROFILE_LABEL',
        defaultValue: 'current',
      ),
      'profile': kProfileMode,
      'buttons': _buttons,
      'quality': _balanced ? 'balanced' : 'full',
      'frames': _frames.length,
      'ui_ms': distribution(ui),
      'raster_ms': distribution(raster),
      'over_60hz': _frames
          .where(
            (f) =>
                f.buildDuration.inMicroseconds > 16667 ||
                f.rasterDuration.inMicroseconds > 16667,
          )
          .length,
      'over_120hz': _frames
          .where(
            (f) =>
                f.buildDuration.inMicroseconds > 8333 ||
                f.rasterDuration.inMicroseconds > 8333,
          )
          .length,
      'rss_start_bytes': _rss.first,
      'rss_end_bytes': ProcessInfo.currentRss,
      'rss_max_bytes': _rss.reduce((a, b) => a > b ? a : b),
    };
    // 单行 JSON 便于保存原始结果；RSS 包含整个进程，并非组件显存或泄漏判定。
    debugPrint('GLASS_PROFILE ${jsonEncode(report)}');
    setState(() => _done = true);
  }

  @override
  void dispose() {
    _memory?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: LiquidGlassBackdropScope(
      forceTexture: true,
      quality: _balanced
          ? LiquidGlassCaptureQuality.balanced
          : LiquidGlassCaptureQuality.full,
      child: Stack(
        fit: StackFit.expand,
        children: [
          LiquidGlassBackdrop(
            child: ListView.builder(
              controller: _scroll,
              itemExtent: 100,
              itemCount: 50,
              itemBuilder: (_, i) => ColoredBox(
                color: Colors.primaries[i % Colors.primaries.length].withValues(
                  alpha: .3,
                ),
                child: Center(
                  child: Text(
                    '独立玻璃性能场景 · 第 $i 行',
                    style: const TextStyle(fontSize: 24),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: 160,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _buttons; i++)
                  LiquidGlassButton(
                    onPressed: () {},
                    showShadow: false,
                    child: Text('按钮 $i'),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 32,
            child: LiquidGlassNavigation(
              selectedIndex: 0,
              onSelected: (_) {},
              destinations: const [
                LiquidGlassDestination(label: '首页', icon: Icons.home),
                LiquidGlassDestination(label: '发现', icon: Icons.explore),
                LiquidGlassDestination(label: '设置', icon: Icons.settings),
              ],
            ),
          ),
          Positioned(
            top: 60,
            left: 16,
            child: Text(_done ? '测量完成，请查看 GLASS_PROFILE 日志' : 'Profile：自动往返滚动'),
          ),
        ],
      ),
    ),
  );
}
