# Liquid Glass Vivid 示例

演示底栏、侧栏、深浅主题、RTL、标签、减少动态、材质调节和节能采样。

点击「按钮示例」打开独立的返回／收藏／禁用按钮与横向分类示例。
完整接入代码见 [button_demo.dart](lib/button_demo.dart)：正文是唯一背景源，
标题和按钮放在源外；分类行预留按压绘制空间，不需要宿主的路由或状态管理库。

Web / iOS 在本目录执行：

```bash
flutter pub get
flutter run -d chrome
flutter run -d <ios-device-id>
```

Android 推荐从组件根目录执行：

```bash
flutter pub get
dart run tool/android_example.dart -d <android-device-id>
# 只构建 Debug APK：
dart run tool/android_example.dart --build --debug
```

启动脚本使用调用者的 Flutter SDK，在 example/build 下生成对应版本的 Android 宿主，
再接入同一份示例代码与本地组件。不同 SDK 的 Gradle、AGP 和 Kotlin 要求不会覆盖源工程。
使用包装脚本时可设置 `FLUTTER_BIN`；生成目录不能用于维护手工原生修改。

原生工程使用通用的 `com.example` 应用标识。iOS 示例部署目标为 iOS 15+，
真机运行时在 Xcode 中选择自己的签名团队；分发应用前配置自己的标识和签名。
组件本身的系统最低版本由宿主的 Flutter SDK 决定。

验证方式见[验收范围](../doc/validation.md)。

原生 Profile 自动滚动场景：

```bash
dart run tool/android_example.dart --profile --target lib/benchmark.dart -d <android-device-id>
# 节能采样，或改变同时显示的按钮数量：
dart run tool/android_example.dart --profile --target lib/benchmark.dart -d <android-device-id> --dart-define=GLASS_PROFILE_BALANCED=true --dart-define=GLASS_PROFILE_BUTTONS=8
```

解锁并保持设备亮屏，预热两秒后自动往返滚动十二秒，日志输出单行 `GLASS_PROFILE` JSON。
报告包含 UI／栅格 P50/P95/P99、超过 60/120Hz 单线程预算的帧数和进程 RSS。
RSS 包含整个示例进程，不能当作组件显存或内存泄漏结论；测试入口仅用于原生平台。
