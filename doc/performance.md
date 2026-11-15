# 性能测量

## Android Profile（2026-11-15）

设备为 Android 14 NIO Phone N2401，Flutter 3.41.10 适配 SDK／Dart 3.11.5，
Impeller Vulkan，保持设备的显示设置；没有强制固定刷新率。
运行独立原生 Profile 示例，8 个普通玻璃按钮加 1 个底栏，强制纹理路径，默认 full 质量。
预热 2 秒，自动往返滚动 12 秒；优化前后各启动独立进程测量 3 次。

下表中的耗时与结束 RSS 均为三次结果的中位数，帧数为三次之和；没有删除第一轮结果。

| 指标 | 本轮优化前 | 本轮优化后 |
| --- | --- | --- |
| 上报帧数 | 1575 | 1580 |
| UI P95 | 4.628 ms | 4.118 ms |
| 栅格 P95 | 2.210 ms | 2.810 ms |
| UI 或栅格超过 16.667 ms 的帧数 | 4 | 0 |
| UI 或栅格超过 8.333 ms 的帧数 | 28 | 1 |
| 结束进程 RSS | 285.6 MiB | 255.2 MiB |

本场景的 UI 耗时与进程内存下降，栅格耗时小幅上升，不能据此宣称所有指标均改善。
RSS 包含整个进程及引擎缓存，不是组件独占内存、显存或泄漏结论。
帧数、UI／栅格预算计数不等于稳定输出帧率，也不能证明固定 60/120fps。
此结果不代表其他 GPU、页面复杂度、平台或长期运行。

普通按钮跳过透镜专用着色器，按压帧保留表面与前景 Widget。
兼容的相邻表面合并背景捕获与磨砂；独立测试中，四个按钮的一次正文更新由四次取样减少到一次，
不同磨砂强度仍分别处理，图像句柄独立释放。合并不得增加取样总面积或降低原有分辨率。

## 复测

从组件根目录运行：

```bash
dart run tool/android_example.dart --profile --target lib/benchmark.dart -d <android-device-id>
```

保持手机解锁、亮屏，查看 `GLASS_PROFILE` 单行 JSON。支持：

- `--dart-define=GLASS_PROFILE_BUTTONS=8`：按钮数量。
- `--dart-define=GLASS_PROFILE_BALANCED=true`：节能背景采样。
- `--dart-define=GLASS_PROFILE_LABEL=current`：结果标记。

入口为 [benchmark.dart](../example/lib/benchmark.dart)，只用于原生性能测量，不进入普通示例或组件运行路径。
比较时保持 SDK、设备、场景、质量、温度及后台负载尽可能一致，并同时记录冷启动与后续轮次。
滚动场景不能代替按压、拖动、长时间挂起／恢复和多页面压力测试。
