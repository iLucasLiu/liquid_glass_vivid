# 发布检查

1. 核对包名、版本、MIT 许可证和中英文 README。
2. 执行 `bash tool/check.sh --web`，核对官方 SDK CI 和原生示例构建。
3. 确认示例使用通用应用标识，不含签名凭据、本机配置或宿主业务代码。
4. 执行 `flutter pub publish --dry-run`，审查文件清单，处理全部错误和警告。
5. 从已验收的版本提交执行 `flutter pub publish`，确认 pub.dev 返回的版本。
6. 为同一提交创建版本 tag 与 GitHub Release；每次更新递增版本号。

公开源码、示例、测试、高清静态截图与 MIT 许可证会随组件分发。README 动图从公开仓库加载；`site/`、GIF 和完整 MP4 不进入 pub 包，现有素材文件保留。
主页和仓库地址在 pubspec 中维护；上线状态与验证范围见 doc/validation.md。
