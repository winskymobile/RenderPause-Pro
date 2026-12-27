<p align="center">
  <img src="docs/images/app-icon.png" width="112" height="112" alt="RenderPause Pro 的叠窗与时钟图标">
</p>

<h1 align="center">RenderPause Pro</h1>

<p align="center">自动隐藏被其他窗口挡住的应用，切回时恢复。</p>

<p align="center">
  <a href="https://github.com/winskymobile/RenderPause-Pro/releases/download/v1.2.0/RenderPausePro-v1.2.0-macOS-arm64.zip"><strong>下载 v1.2.0</strong></a>
  · <a href="https://github.com/winskymobile/RenderPause-Pro/releases/tag/v1.2.0">发行说明</a>
  · <a href="docs/USER-GUIDE.md">使用指南</a>
</p>

<p align="center">macOS 26 及以上 · Apple Silicon · 菜单栏应用</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/preferences-dark.png">
  <img src="docs/images/preferences.png" width="740" alt="林间版偏好设置，左侧是应用名单，右侧是触发时间、软件更新和最近活动">
</picture>

## 什么时候用

切去写代码后，留在后台的设计工具有时仍在刷新画布。你可以先按 `⌘H` 隐藏它，观察「活动监视器」里的 GPU 占用。如果手动隐藏有帮助，RenderPause Pro 可以替你重复这一步。

**只管理你勾选的应用。** 默认等待 30 秒，确认应用处于后台且主要窗口被完全遮挡后，再通过 macOS 隐藏整个应用。切回时窗口重新出现。前台应用、仍有明显可见区域的窗口和检测到的分屏搭档会受到保护。

## 安装与升级

1. [下载 Apple Silicon 版 ZIP](https://github.com/winskymobile/RenderPause-Pro/releases/download/v1.2.0/RenderPausePro-v1.2.0-macOS-arm64.zip) 并解压。已有旧版时，先从菜单栏选择 **退出**。
2. 将 `RenderPausePro.app` 拖到「应用程序」。升级时选择 **替换**，原有应用名单和设置会保留。
3. 从「应用程序」打开 RenderPause Pro。它常驻屏幕顶部的菜单栏，Dock 中没有常驻图标。

发布包采用临时签名（ad hoc），未经 Apple 公证。[下载 SHA-256 校验文件](https://github.com/winskymobile/RenderPause-Pro/releases/download/v1.2.0/RenderPausePro-v1.2.0-macOS-arm64.zip.sha256) · [查看校验步骤](docs/USER-GUIDE.md#安装与升级)

## 第一次使用

1. 打开想管理的应用，从菜单栏选择 **添加应用**，选中它并按回车。
2. 选择 **打开 RenderPause Pro**，确认顶部显示 **监控中**。右侧可将触发时间设为 5 到 600 秒。
3. 用其他应用的窗口完整盖住目标窗口，等待达到触发时间。查看 **最近活动**，再用 `⌘Tab` 切回目标应用。

## 林间界面

v1.2.0 使用蓝色叠窗与时钟作为应用图标。偏好设置和菜单栏里的森林随系统外观切换日夜，暂停时狐狸会闭上眼睛。

<img src="docs/images/menubar-menu.png" width="288" alt="深色菜单栏，包含暂停监控、应用名单、添加应用、打开偏好设置和退出">

- **临时暂停**　从菜单栏选择 **暂停监控**。已勾选的名单保持原样，恢复监控后继续生效。
- **调整名单**　菜单栏显示前 8 个应用。打开偏好设置可浏览全部名单、取消勾选或移除应用。
- **查看状态**　「监控中」「已隐藏」「未运行」「已关闭」分别表示每个应用的状态。全局开关以顶部状态为准。
- **检查更新**　在偏好设置右侧检查并下载新版。校验完成后，点击 **在访达中显示** 即可找到安装包。

[查看完整指南、权限说明与常见问题](docs/USER-GUIDE.md)

## 工作范围

- 使用系统的应用隐藏与恢复能力，无需为自动隐藏授予辅助功能权限。
- 应用进程继续运行。实际 GPU 变化取决于目标应用隐藏后的行为，后台计算仍可能占用资源。
- 名单、设置和最近活动保存在本机。检查更新时访问本项目的 GitHub Releases。
- 遮挡判定基于窗口位置和大小。多个桌面、台前调度和特殊浮窗可能影响判定。

## 从源码构建

在装有 Xcode 26 或更新版本的 Apple Silicon Mac 上进入仓库根目录，执行以下命令。仓库包含 Xcode 工程，修改 `project.yml` 后可用 `xcodegen generate` 重新生成。

```bash
xcodebuild -project RenderPausePro.xcodeproj -scheme RenderPausePro \
  -destination 'platform=macOS,arch=arm64' -configuration Debug test

xcodebuild -project RenderPausePro.xcodeproj -scheme RenderPausePro \
  -destination 'platform=macOS,arch=arm64' -configuration Release \
  -derivedDataPath build/ReleaseBuild CODE_SIGN_IDENTITY=- build
```

生成的应用位于 `build/ReleaseBuild/Build/Products/Release/RenderPausePro.app`。本地调试时，请先退出其他正在运行的 RenderPause Pro 实例。

---

Copyright © 2026 · [GitHub](https://github.com/winskymobile/RenderPause-Pro)
