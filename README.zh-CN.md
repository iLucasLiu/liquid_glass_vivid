# Liquid Glass Vivid

[在线演示](https://ilucasliu.github.io/liquid_glass_vivid/) · [pub.dev](https://pub.dev/packages/liquid_glass_vivid) · [English](README.md)

Flutter 液态玻璃组件，提供导航、按钮与玻璃表面，支持底栏、侧栏、拖动透镜和背景折射，以及深浅主题、RTL 和减少动态效果。
只依赖 Flutter SDK，要求 Flutter 3.41+、Dart 3.11+。

![Android 真机：透镜拖动与专注页上下滚动经过玻璃导航栏](https://raw.githubusercontent.com/iLucasLiu/liquid_glass_vivid/main/doc/screenshots/demo.gif)

[静止原图](doc/screenshots/preview.png) · [按住原图](doc/screenshots/held.png) · [页面滚动](doc/screenshots/scroll.png)

开发版新增[液态玻璃按钮](doc/buttons.md)，该接口尚未包含在已发布的 0.1.0-dev.1 中。

## 接入

添加预览版本：

```yaml
dependencies:
  liquid_glass_vivid: ^0.1.0-dev.1
```

导入 `package:liquid_glass_vivid/liquid_glass_vivid.dart`，放入 `Scaffold.body` 等有限尺寸区域。
宿主维护选中项 `selected` 和页面 `pages`：

```dart
LiquidGlassLayout(
  body: pages[selected],
  navigation: LiquidGlassNavigation(
    destinations: const [
      LiquidGlassDestination(label: '首页', icon: Icons.home_rounded),
      LiquidGlassDestination(label: '发现', icon: Icons.explore_rounded),
      LiquidGlassDestination(label: '设置', icon: Icons.settings_rounded),
    ],
    selectedIndex: selected,
    onSelected: (index) => setState(() => selected = index),
  ),
)
```

让滚动内容延伸到导航下方，并为末尾预留留白。拖动时预览，松手提交；点击时透镜滑到目标后提交。

## 常用配置

| 参数 | 用途 |
| --- | --- |
| `axis: Axis.vertical` | 侧栏；布局和导航同时设置 |
| `selectionColor` | 选中色，默认跟随 `ColorScheme.primary` |
| `unselectedColor`、`labelStyle`、`showLabels` | 图标与标签样式 |
| `tint: 0…1` | 背景从清透到磨砂，透镜保持清透 |
| `enableFeedback` | 按钮反馈与跨项触觉反馈 |
| `quality: LiquidGlassCaptureQuality.balanced` | 在布局上启用可选节能背景采样 |

## 测试与性能

- 开发版：固定 Flutter 3.41.10 SDK 分析、组件 40 项测试及示例 2 项测试通过；已做 Android Profile 多按钮滚动对比。
- 默认保持设备像素比；节能模式的背景采样最高 DPR 2，最短更新间隔 33ms。
- [真机测量与复测](doc/performance.md)记录耗时、内存及适用范围，不承诺固定 60/120fps；公开版本的官方双 SDK CI 记录见验收范围。

更多内容见[实现与限制](doc/implementation.md)、[验收范围](doc/validation.md)和[运行示例](example/README.md)。

采用 [MIT 许可证](LICENSE)。
