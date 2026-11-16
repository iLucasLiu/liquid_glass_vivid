# 开发与发布

组件源码、示例、测试、文档和主页在本仓库维护。Git 推送、GitHub Pages 部署和 pub.dev 发布是三个独立操作。

## 本地开发与检查

使用符合 [pubspec.yaml](../pubspec.yaml) 约束的 Flutter SDK，不替换宿主项目固定的工具链。
从组件仓库根目录执行：

```bash
bash tool/check.sh --web
```

此脚本解析依赖、分析组件与示例、运行两者测试并构建示例 Web Release。
需要指定 Flutter 时：

```bash
FLUTTER_BIN=/absolute/path/to/flutter bash tool/check.sh --web
```

这里也可以指定宿主的 Flutter 包装脚本。后续 `dart` 命令使用同一 Flutter SDK 的 Dart。
涉及光学、手势或平台行为时，还应按 [验收范围](validation.md) 检查对应设备；构建与 Widget 测试不代替设备效果或 Profile 测量。

## 准备版本并推送

以下以 `0.1.0-dev.4` 为示例，实际发布前确认使用尚未发布的版本。命令中的尖括号内容需替换为实际文件路径或提交 SHA。

1. 修改组件 `pubspec.yaml` 的 `version`，更新 `CHANGELOG.md`；需要时同步双语 README 和 `site/index.html` 的安装版本。
2. 执行上述检查，再执行发布预检：

```bash
dart pub publish --dry-run
```

3. 查看文件清单，处理错误并逐项核对警告；确认示例标识通用，不包含宿主业务、签名凭据、本机配置、缓存或日志。
4. 审阅改动后提交并推送：

```bash
git status
git diff
git add <本次确认的文件或目录>
git commit -m "Release 0.1.0-dev.4"
git push origin main
```

5. 等待 [Package checks](https://github.com/iLucasLiu/liquid_glass_vivid/actions/workflows/verify.yml) 通过。工作流使用官方 Flutter 3.41.0 和 stable，覆盖分析、组件／示例测试、Web、Android 及 iOS 模拟器构建。

组件源码、测试、示例、pubspec 或工作流等匹配路径的改动会触发检查；仅修改根 README、CHANGELOG 或 `doc/` 不会匹配当前检查触发路径。需要复核时可在 Actions 页面手动运行。CI 负责检查，不自动发布 pub.dev。

文档和截图统一使用官方建议的 `doc/`。官方规范或发布预检给出约束、警告时，优先按官方建议修正；发布前处理全部错误和警告。未提交修改及删除文件产生的工作区提示应在提交后重新检查。

## 发布 pub.dev

提交后再次执行 `dart pub publish --dry-run`，确认警告已处理、`git status --short` 无输出，再在组件根目录执行：

```bash
dart pub publish
```

按终端提示确认上传；如要求授权，使用有该包发布权限的 Google 账号登录。
CLI 自动打包并上传组件源码，不需要手工生成 ZIP、APK 或 HAP。
确认返回的包名和版本，并打开 [pub.dev 版本列表](https://pub.dev/packages/liquid_glass_vivid/versions) 核对。
刚上传后索引可能需要时间同步，消费者暂时找不到版本时等待后再解析依赖。

发布文件由根目录和 [.pubignore](../.pubignore) 决定：源码、示例、测试、许可证及高清静态截图公开；`site/`、README GIF、完整 MP4、本机配置和构建缓存不进入 pub 包。动图从公开仓库加载，原素材保留。

已发布版本不能覆盖。修正代码或希望更新 pub.dev 上该版本的 README 等内容，需要增加版本；只改 GitHub 文档无需发布新包。
官方命令和规则见 [Dart 发布指南](https://dart.dev/tools/pub/publishing)。

## 标签和 GitHub Release

为实际发布的同一源码提交打注释标签：

```bash
git tag -a v0.1.0-dev.4 <发布提交SHA> -m "Liquid Glass Vivid 0.1.0-dev.4"
git push origin v0.1.0-dev.4
```

在 [GitHub Releases](https://github.com/iLucasLiu/liquid_glass_vivid/releases) 选择该标签创建 Release，填写本版本交付与验证范围；`dev` 版本勾选 Pre-release。
不要移动已发布版本的标签。GitHub Release 不会代替 pub.dev 上传。

## 宿主更新

发布后在使用该组件的项目中，将依赖切回正式版本，例如：

```yaml
dependencies:
  liquid_glass_vivid: ^0.1.0-dev.4
```

执行宿主约定的 `pub get`、分析及相关测试。应用项目一般同时提交 `pubspec.yaml` 和 `pubspec.lock`，确认锁文件来源为 `hosted`，没有遗留临时 `path`。
宿主的源码提交与组件仓库分别推送，组件发布不会自动更新宿主。

## 主页部署

现有 [Component website](https://github.com/iLucasLiu/liquid_glass_vivid/actions/workflows/pages.yml) 在 `main` 上的 `site/` 或该工作流变更时部署，也可手动触发。
仅修改 README 或 `doc/` 不会自动部署主页。配置和本地预览见 [主页维护](../site/README.md)。
