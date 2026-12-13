# 窗跃 1.2.0

窗跃设置面板与上滑启动。适用于 macOS 13 及以上版本的触控板，支持 Apple 芯片和 Intel。

[下载本版](https://github.com/wanyi-LyL/ChuangYue/releases/download/v1.2.0/ChuangYue-1.2.0-macOS-universal.zip) · [更新记录](CHANGELOG.md) · [最新版本](https://github.com/wanyi-LyL/ChuangYue/releases/latest)

## 使用方法

- WindowSwipe 更名为窗跃，更新应用图标和菜单栏图标。
- 未启动的应用可从 Dock 图标上滑启动。已运行的应用支持上滑显示窗口和下滑隐藏。
- 新增六个手势开关。标题栏上滑激活窗口和同时最小化其他窗口可以分别设置，修改后自动保存。

在窗口标题栏双指上滑可激活当前窗口并最小化其他普通窗口，下滑可最小化当前窗口。

<img src="docs/images/settings.png" width="280" alt="窗跃 1.2.0 手势设置">

## 安装

下载下方的 `ChuangYue-1.2.0-macOS-universal.zip`，解压后将 `窗跃.app` 拖入「应用程序」。首次使用时，在「系统设置 → 隐私与安全性 → 辅助功能」中启用 窗跃。升级前请先退出旧版。

应用采用本地临时签名，未经 Apple 公证。macOS 可能会拦截首次打开。若更新后权限失效，请在辅助功能列表中移除旧条目，再添加新版。

## 源码构建

使用带 macOS SDK 的 Xcode 命令行工具运行 `./build.sh`。应用会生成在 `build/窗跃.app`。运行 `./test.sh` 可验证手势识别逻辑。
