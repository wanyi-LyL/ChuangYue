# WindowSwipe 1.0.3

标题栏双指手势与滚轮过滤。适用于 macOS 13 及以上版本的触控板，支持 Apple 芯片和 Intel。

[下载本版](https://github.com/wanyi-LyL/ChuangYue/releases/download/v1.0.3/WindowSwipe-1.0.3-macOS-universal.zip) · [更新记录](CHANGELOG.md) · [最新版本](https://github.com/wanyi-LyL/ChuangYue/releases/latest)

## 使用方法

- 把指针移到窗口标题栏，双指上滑激活该窗口并最小化其他普通窗口，下滑最小化当前窗口。
- 过滤不带触控板手势阶段的普通滚轮事件与惯性滚动，避免同一次滑动连续收起窗口。

## 安装

下载下方的 `WindowSwipe-1.0.3-macOS-universal.zip`，解压后将 `WindowSwipe.app` 拖入「应用程序」。首次使用时，在「系统设置 → 隐私与安全性 → 辅助功能」中启用 WindowSwipe。升级前请先退出旧版。

应用采用本地临时签名，未经 Apple 公证。macOS 可能会拦截首次打开。若更新后权限失效，请在辅助功能列表中移除旧条目，再添加新版。

## 源码构建

使用带 macOS SDK 的 Xcode 命令行工具运行 `./build.sh`。应用会生成在 `build/WindowSwipe.app`。

本版为历史归档。构建脚本按存档源码补齐，使用不同版本的 SDK 和链接器重编译后，程序散列值可能与原始发布包不同。
