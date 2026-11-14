# Liquid Glass Vivid 示例

演示底栏、侧栏、深浅主题、RTL、标签、减少动态、材质调节和节能采样。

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
