# 验收范围

## 公开版本自动检查

2026-11-15，[官方 SDK CI](https://github.com/iLucasLiu/liquid_glass_vivid/actions/runs/43620052113)全部通过：

| 检查 | Flutter 3.41.0 | Flutter stable |
| --- | --- | --- |
| 静态分析 | 通过 | 通过 |
| 组件测试 34 项 | 通过 | 通过 |
| 示例测试 1 项 | 通过 | 通过 |
| Web Release 构建 | 通过 | 通过 |
| Android 示例构建 | 通过 | 通过 |
| iOS 模拟器构建 | 通过 | 通过 |

Android 使用当前 SDK 生成的隔离宿主，避免固定旧 Gradle 阻挡新版 SDK；示例界面和组件源代码不变。
iOS 源示例部署目标为 15+。本地固定 Flutter 3.41.10 适配工具链与 Dart 3.11.5 也通过包检查、Web、Android 和 iOS 构建。

覆盖导航手势、松手提交、RTL/侧栏、主题反馈、抗锯齿、背景折射、状态保留、材质更新、隐藏/后台恢复、失败重试和资源预算。
文档与站点调整另做链接、页面和发布预检，未重复运行不受影响的原生检查。

## 历史设备验证

以下在 Flutter 3.41.10 适配工具链与 Dart 3.11.5 下完成，不代表所有 SDK、GPU 或浏览器：

| 平台/后端 | 已验证范围 |
| --- | --- |
| Android / Impeller Vulkan | 清透、磨砂、按住、滚动经过边缘，查看真机截图 |
| macOS / Skia | 页面纹理、深浅主题、侧栏、按压、滚动及材质调节 |
| Web / CanvasKit | Release、滚动、拖动、小屏与控制台检查 |
| HarmonyOS 模拟器 | 纹理路径、深浅主题、侧栏、按压、滚动及材质调节 |
| iOS | 本轮补充官方双 SDK 模拟器构建，未进行新示例真机验收 |
| Windows / Linux | 尚未进行原生窗口构建或设备验收 |

新增的 Android Profile 场景与三轮对比见[性能测量](performance.md)，不据此声明稳定 60/120fps。

## 0.1.0-dev.2 补充验证

0.1.0-dev.2 在固定 Flutter 3.41.10／Dart 3.11.5 下通过分析、组件 40 项及独立示例 2 项测试。
覆盖圆形／胶囊按钮、键盘和禁用、分类切换、共享纹理取样／独立释放、失败退避、迟到结果释放，
以及材质和高对比度切换时缓存页面的状态及合成节点稳定性。上述官方双 SDK CI 表格记录的是公开 dev.1；dev.2 的对应提交检查见[组件工作流](https://github.com/iLucasLiu/liquid_glass_vivid/actions/workflows/verify.yml)。

独立按钮示例已加入完整背景源接入、返回／收藏／禁用操作及可滚动分类行；
原生 Profile 场景覆盖八个按钮与底栏同时显示、正文往返滚动。原始帧耗时与进程 RSS 不是组件显存、长期稳定性或其他平台验收结论。

## 复核方法

在包目录执行 `bash tool/check.sh --web`。特定工具链可用 `FLUTTER_BIN` 指定 Flutter 或包装脚本。
Android 示例见 example/README.md；官方 SDK 与本机固定工具链各自验收，不相互替代。

光学复核包含微移跟手、相邻项中点、部分笔画折射、无先压缩后拉伸、无透明缝、窄边倒影压缩与分离、端头连续、松手及时回到静态。

## 素材与主页

经授权的 Android 真机主页面与专注页素材展示透镜拖动、四次上下慢滑、文字经过导航边缘与栏内。
完整 MP4 为 1080 × 2376、约 21.6 秒，无音频或设备序列号元数据；README 动图截取导航区域。
站点、完整 MP4 与 README 动图不进入当前 pub 包；README 动图从公开仓库加载，高清静态截图随包保留，展示素材均不声明为应用生产 assets。

[主页](https://ilucasliu.github.io/liquid_glass_vivid/)已检查桌面与 390px 手机布局、视频播放/暂停、HTTP Range 与章节定位、代码复制；无横向溢出。
截图与录屏用于外观展示，不替代性能测量。
