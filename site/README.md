# 静态展示页

本目录是可部署到 GitHub Pages 的静态站点，不需要 Node、数据库或付费服务。

## 本地预览

在本目录执行 `python3 -m http.server 8873`，打开 `http://localhost:8873`。
基础 HTTP 服务可查看页面和顺序播放视频；章节跳转需要支持 HTTP Range 的静态服务。

`media/` 使用 Android 真机主页面和专注页的截图、原始触控录屏；图标与页面没有用网页重绘。
README 动图从同一视频截取导航区域；MP4 先展示主页面透镜拖动，再展示专注页上下滚动。均不包含音频或设备序列号元数据。

## 仓库组织

组件可与其他应用共同开发，不要求独立仓库。对外维护时建议使用独立公开仓库：
只导出组件目录的源码、示例、测试、许可证、公开文档和本展示页，不复制宿主仓库的 Git 历史、配置或业务目录。
宿主仍可在原有私有仓库中通过 path 依赖开发。

GitHub Free 的免费 Pages 适用于公开仓库。不要为了展示组件而公开整个宿主应用仓库。

## 部署

1. 将整理好的组件文件放在公开组件仓库根目录，保留 `site/` 子目录。
2. 将 `pages.example.yml` 复制为该仓库的 `.github/workflows/pages.yml`。
3. 仓库 Settings → Pages → Source 选择 GitHub Actions。
4. 推送到 `main` 后等待 Pages 任务完成，使用它返回的真实地址。
5. 把已生效的地址填入 `homepage`，组件公开仓库地址填入 `repository`，再执行发布预检。

`pages.example.yml` 在本目录中不会触发任何部署。只有复制进目标仓库的工作流目录后才会运行。
公开仓库：https://github.com/iLucasLiu/liquid_glass_vivid

主页：https://ilucasliu.github.io/liquid_glass_vivid/

站点资源使用相对路径，兼容项目站点的子路径；仅部署 `site/`，不上传整个源码目录。
站点目录与 MP4 由 `.pubignore` 排除，组件包保留高清截图和 README 动图。

参考：[GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages)、
[pubspec 地址字段](https://dart.dev/tools/pub/pubspec)。
