# Liquid Glass Vivid 示例

演示底栏、侧栏、深浅主题、RTL、标签、减少动态、材质调节和节能采样。

```bash
flutter pub get
flutter run -d chrome
# 也可从 flutter devices 中选择 Android / iOS 设备。
flutter run -d <device-id>
```

原生工程使用通用的 `com.example` 应用标识。iOS 真机运行时，在 Xcode 中选择自己的签名团队；
独立分发示例前，请设置自己的应用标识和签名。示例不包含开发者账户或签名资料。

验证方式见[验收范围](../doc/validation.md)。

iOS 示例的部署目标为 iOS 15+，兼容当前 Xcode 的支持范围；组件本身的系统最低版本由宿主的 Flutter SDK 决定。
