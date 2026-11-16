# 验收范围

## 当前公开版本：0.1.0-dev.3

2026-11-16，[对应提交的官方 SDK CI](https://github.com/iLucasLiu/liquid_glass_vivid/actions/runs/43734696036)六项任务全部通过：

| 检查 | Flutter 3.41.0 | Flutter stable |
| --- | --- | --- |
| 静态分析 | 通过 | 通过 |
| 组件测试 45 项 | 通过 | 通过 |
| 示例测试 2 项 | 通过 | 通过 |
| Web Release 构建 | 通过 | 通过 |
| Android 示例构建 | 通过 | 通过 |
| iOS 模拟器构建 | 通过 | 通过 |

本地固定 Flutter 3.41.10 适配 SDK／Dart 3.11.5 的分析、组件 45 项与示例 2 项测试也通过。
覆盖导航手势、松手提交、RTL／侧栏、主题、抗锯齿和背景折射；按钮键盘与禁用；材质切换的状态／合成节点保留；共享纹理、失败退避、迟到结果释放、隐藏／后台恢复和资源预算。
新增 5 项按住／拖动时移除控件及 GlobalKey 重挂载回归。

Android 使用当前 SDK 生成的隔离宿主；iOS 源示例部署目标为 15+。
构建、自动测试、设备效果与性能测量是分别记录的证据，不相互替代。

## 设备与浏览器验证

以下使用本地适配工具链；不是所有 SDK、GPU、浏览器或最低系统版本的兼容认证。

| 平台／后端 | 最近验证与范围 |
| --- | --- |
| Android／Impeller Vulkan | 2026-11-15 真机检查清透、磨砂、按压、背景滚动及按钮；Profile 测量见下文，dev.3 未重新进行 Android 真机验收 |
| macOS／Skia | 2026-11-16 实际宿主流程通过：纹理就绪、侧栏切页、清透滚动、拖动与松手、材质反复切换和分类按压；查看六张 Flutter 渲染图层截图，不是系统窗口截图 |
| Web／CanvasKit | 2026-11-16 实际宿主 Release、390×844 浏览器验收：通透感 0 的边缘折射、滚动、透镜拖动与松手、四页／材质反复切换、分类按压与筛选、全屏按钮；截图无分类上下裁切，控制台无错误或警告 |
| HarmonyOS 模拟器 | 2026-11-14 历史纹理路径、深浅主题、按压及滚动通过；dev.3 的 HarmonyOS 7.0／API 26 Debug HAP 构建通过，但 Flutter 安装与同一 SDK 的 HDC 直接安装重试均在文件传输停滞，未完成新包运行验收 |
| iOS | dev.3 通过官方双 SDK 模拟器构建，未进行新增按钮的真机验收 |
| Windows／Linux | 尚未进行原生窗口构建或设备验收 |

macOS 流程确认 `ImageFilter.isShaderFilterSupported == false` 时背景纹理已就绪，实际走纹理折射路径。
旧设备包、历史验证及其他平台结果不能替代本版本未完成的验收。

## 性能

[Android Profile 测量](performance.md)保留优化前后各三轮、多按钮和底栏同时显示的帧耗时与进程 RSS、复测步骤和限制。
macOS／Web 本次只验证功能，未测量 Profile；不外推 Android 数据，不声明固定 60/120fps、组件显存或长期无泄漏。

## 复核方法

在包目录执行 `bash tool/check.sh --web`；通过 `FLUTTER_BIN` 选择 SDK 或包装脚本。原生示例见 [运行示例](../example/README.md)。
光学复核包含微移跟手、相邻项中点和部分笔画折射、无先压缩后拉伸、无透明缝、窄边倒影压缩与分离、端头连续和到位及时恢复静态；当前规则见 [实现与限制](implementation.md#光学规则与修改约束)。

## 已发布版本与归档

历史版本的功能交付以 [CHANGELOG](../CHANGELOG.md) 为准；对应提交的 CI 保留：

| 版本 | 官方双 SDK CI | 组件／示例测试 |
| --- | --- | --- |
| 0.1.0-dev.1 | [全部通过](https://github.com/iLucasLiu/liquid_glass_vivid/actions/runs/43620052113) | 34／1 |
| 0.1.0-dev.2 | [全部通过](https://github.com/iLucasLiu/liquid_glass_vivid/actions/runs/43729395751) | 40／2 |
| 0.1.0-dev.3 | [全部通过](https://github.com/iLucasLiu/liquid_glass_vivid/actions/runs/43734696036) | 45／2 |

当前 dev.3 发布预检零警告，pub.dev 归档 110 个文件、617911 字节，与发布提交 `fcc453c` 逐字节一致。
归档 SHA-256：`060efb7bd6288be58607e83fd71b742b2ff108af18aa980ff79435f3f576c493`。
完整发布步骤见 [开发与发布](publishing.md)。

## 素材与主页

经授权的 Android 真机主页面与专注页素材展示透镜拖动、四次上下慢滑及文字经过导航边缘。
完整 MP4 为 1080×2376、约 21.6 秒，无音频或设备序列号元数据；README GIF 截取导航区域。
站点、完整 MP4 和 GIF 不进入 pub 包，高清静态截图继续随包保留；素材不声明为生产 assets。

[主页](https://ilucasliu.github.io/liquid_glass_vivid/)已检查桌面与 390px 布局、视频播放／暂停、HTTP Range、章节定位及代码复制，无横向溢出。
展示素材不替代性能证据，站点维护见 [主页文档](../site/README.md)。
