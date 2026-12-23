# 主页维护

[源码仓库](https://github.com/iLucasLiu/liquid_glass_vivid) · [在线主页](https://ilucasliu.github.io/liquid_glass_vivid/)

本目录是现有 GitHub Pages 静态站点，无需 Node 或数据库。组件源码在独立公开仓库维护，主页只部署 `site/`。

页面支持中英文切换。可用 `?lang=en` 或 `?lang=zh-CN` 分享对应语言。

## 本地预览

在仓库根目录执行：

```bash
python3 tool/preview_site.py
```

打开 `http://127.0.0.1:8878/`。本地预览禁用 HTTP 缓存，避免页面与脚本使用旧版本。此服务可预览页面和顺序播放视频；章节跳转需要支持 HTTP Range 的静态服务。
资源使用相对路径，兼容项目站点子路径。

## 修改和部署

- 页面、样式与交互分别维护在 `index.html`、`styles.css` 和 `site.js`；发布新组件时按需同步安装版本。
- 现有部署配置为 [pages.yml](../.github/workflows/pages.yml)，仓库 Settings → Pages → Source 使用 GitHub Actions。
- 推送到 `main` 且修改 `site/` 或部署工作流时自动上线，也可在 [Component website](https://github.com/iLucasLiu/liquid_glass_vivid/actions/workflows/pages.yml) 手动运行；检查任务返回的部署地址和状态。
- 仅修改 `site/` 之外的组件源码或 Markdown 时，不会自动部署主页。主页部署也不会发布 pub.dev，完整流程见 [开发与发布](../doc/publishing.md)。

## 素材

应用截图、录屏和设备框保持正视，保留界面原比例。适配尺寸时仅等比例缩放或裁切。

`media/` 保留已授权的 Android 真机截图和无音频触控录屏；先展示透镜拖动，再展示页面上下滚动。
README GIF 从同一视频截取导航区域，由公开仓库加载。
`site/`、完整 MP4 与 GIF 由 [.pubignore](../.pubignore) 排除；高清静态截图继续分发。
