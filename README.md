# WindowSwipe 1.1.0

在 Dock 中隐藏和恢复窗口。适用于 macOS 13 及以上版本的触控板，支持 Apple 芯片和 Intel。

[下载本版](https://github.com/wanyi-LyL/ChuangYue/releases/download/v1.1.0/WindowSwipe-1.1.0-macOS-universal.zip) · [更新记录](CHANGELOG.md) · [最新版本](https://github.com/wanyi-LyL/ChuangYue/releases/latest)

## 使用方法

- 在已运行的应用图标上双指下滑隐藏应用，上滑恢复窗口并激活应用，包括已经最小化的窗口。
- 保留标题栏手势。Dock 上滑不收起其他应用，未启动的应用和文件夹不会响应。

在窗口标题栏双指上滑可激活当前窗口并最小化其他普通窗口，下滑可最小化当前窗口。

## 安装

下载下方的 `WindowSwipe-1.1.0-macOS-universal.zip`，解压后将 `WindowSwipe.app` 拖入「应用程序」。首次使用时，在「系统设置 → 隐私与安全性 → 辅助功能」中启用 WindowSwipe。升级前请先退出旧版。

应用采用本地临时签名，未经 Apple 公证。macOS 可能会拦截首次打开。若更新后权限失效，请在辅助功能列表中移除旧条目，再添加新版。

## 源码构建

使用带 macOS SDK 的 Xcode 命令行工具运行 `./build.sh`。应用会生成在 `build/WindowSwipe.app`。运行 `./test.sh` 可验证手势识别逻辑。
