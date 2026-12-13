<p align="center">
  <img src="docs/images/icon.png" width="104" alt="窗跃图标">
</p>
<h1 align="center">窗跃 · ChuangYue</h1>
<p align="center">指针停在 Dock 图标或窗口标题栏，双指上下滑动，切换应用或回到桌面。</p>
<p align="center">
  <a href="https://github.com/wanyi-LyL/ChuangYue/releases/download/v1.3.0/ChuangYue-1.3.0-macOS-universal.zip"><strong>下载窗跃 1.3.0</strong></a>　·　
  <a href="https://github.com/wanyi-LyL/ChuangYue/releases">历史版本</a>　·　
  <a href="#赞赏">赞赏</a>
</p>
<p align="center">macOS 13 及以上　·　Apple 芯片与 Intel　·　触控板</p>

## 第一次试试

比如，你想从一桌窗口切回浏览器。把指针停在浏览器的 Dock 图标上，双指上滑。窗跃会启动浏览器，或把已经打开的浏览器窗口带回前台。需要找桌面上的文件时，在应用图标上双指下滑，就能收起当前桌面的普通窗口。

| 指针位置 | 双指上滑 ↑ | 双指下滑 ↓ |
| --- | --- | --- |
| Dock 应用图标 | 启动应用或恢复它的窗口，同时最小化其他应用的窗口 | 收起当前桌面所有应用的普通窗口，显示桌面 |
| 窗口标题栏 | 激活这一扇窗口，同时最小化其他普通窗口 | 只最小化这一扇窗口 |

以上是 1.3.0 的默认行为。手势方向按开启「自然滚动」的触控板设计。

## 安装和授权

1. 下载上方的通用版 ZIP，解压后把 `窗跃.app` 拖到「应用程序」。如果正在使用旧版，先从菜单栏退出旧版，避免两个版本同时运行。
2. 打开窗跃，点击屏幕顶部菜单栏的双窗格图标。如果图标被折叠，先展开菜单栏，或在「应用程序」中再次打开窗跃。
3. 点击面板右上角的「开启辅助功能」，在「系统设置 → 隐私与安全性 → 辅助功能」中启用窗跃。面板显示「已授权」后即可使用。

窗跃通过 macOS 辅助功能识别指针下的图标和窗口，并执行激活、隐藏和最小化操作。**发布包采用本地临时签名，未经 Apple 公证。** 首次打开时 macOS 可能拦截。你可以核对 [SHA-256 校验文件](https://github.com/wanyi-LyL/ChuangYue/releases/download/v1.3.0/SHA256SUMS.txt)，也可以自行编译。

<details>
<summary>更新后，系统开关已打开，面板仍显示未授权</summary>

在「辅助功能」列表中选中旧的 WindowSwipe 或窗跃，点击「−」移除，再点「＋」。按 <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>G</kbd> 输入 `/Applications/窗跃.app`，选择并开启。按系统提示重新打开应用，再查看面板状态。

</details>

## 按自己的习惯设置

<img align="right" src="docs/images/settings.png" alt="窗跃 1.3.0 的八个手势开关及开机自启动设置" width="268">

八个手势开关默认开启，调整后自动保存。缩进的选项跟随上方的主开关，主开关关闭时暂时变灰。

**Dock 应用图标**

- 只想切换已打开的软件，可以关闭「上滑启动未运行的应用」。
- 想保留其他应用的窗口，可以关闭「上滑显示应用窗口」下的「同时最小化其他窗口」。
- 下滑只想隐藏所指应用，可以关闭「下滑隐藏应用」下的「隐藏所有窗口」。下滑不会启动应用。

**窗口标题栏**

- 并排对照两份资料时，可以关闭「上滑激活窗口」下的「同时最小化其他窗口」。这项设置与 Dock 的同名选项相互独立。
- 不需要在标题栏收起窗口时，可以单独关闭「下滑最小化当前窗口」。

面板底部可设置开机自启动。收起菜单栏中的窗跃图标时，设置面板也会关闭。

<br clear="all">

## 使用边界

- Dock 手势只识别应用图标。文件夹、废纸篓、分隔线和最小化的窗口缩略图都会跳过。
- 「隐藏所有窗口」通过最小化当前桌面上可操作的普通窗口来显示桌面，应用仍在运行。全屏窗口、浮动面板和不支持最小化的窗口可能保留。
- 应用正在运行但没有可恢复的窗口时，上滑只激活应用，不会代替你新建文稿。目标应用没有显示窗口时，Dock 上滑不会收起其他应用。
- 普通鼠标滚轮、惯性滚动和横向滑动不会触发窗口操作。

## 版本时间线

| 原始构建时间（北京时间） | 版本 | 主要变化 |
| --- | --- | --- |
| 2026-10-19 12:10 | [WindowSwipe 1.0.3](https://github.com/wanyi-LyL/ChuangYue/releases/tag/v1.0.3) | 标题栏双指手势，过滤普通滚轮和惯性滚动 |
| 2026-12-13 14:25 | [WindowSwipe 1.1.0](https://github.com/wanyi-LyL/ChuangYue/releases/tag/v1.1.0) | 增加 Dock 手势，支持隐藏、恢复已运行应用的窗口 |
| 2026-12-13 14:38 | [窗跃 1.2.0](https://github.com/wanyi-LyL/ChuangYue/releases/tag/v1.2.0) | 更名为窗跃，新增上滑启动应用、六个开关和菜单栏设置面板 |
| 2026-12-13 14:48 | [窗跃 1.3.0](https://github.com/wanyi-LyL/ChuangYue/releases/tag/v1.3.0) | 新增 Dock 上滑保留目标应用、下滑显示桌面两个子开关，修复面板折叠问题 |

时间取自各版原始程序文件。GitHub Releases 显示的是归档发布的时间。详见 [更新记录](CHANGELOG.md)。

## 从源码构建

安装带 macOS SDK 和 Swift 编译器的 Xcode 命令行工具后执行以下命令。

```sh
git clone https://github.com/wanyi-LyL/ChuangYue.git
cd ChuangYue
./test.sh
./build.sh
```

测试覆盖手势方向、阈值、惯性过滤和八个开关的 256 种组合。构建产物为 `build/窗跃.app`，包含 arm64 和 x86_64。脚本不会替换已安装的版本。

## 赞赏

如果窗跃让你的日常操作更顺手，欢迎自愿赞赏。所有功能都可以直接使用。

<table>
  <tr>
    <th align="center">微信支付</th>
    <th align="center">支付宝</th>
  </tr>
  <tr>
    <td align="center" valign="middle"><a href="docs/support/wechat-pay.jpg"><img src="docs/support/wechat-pay.jpg" width="218" alt="微信赞赏码"></a></td>
    <td align="center" valign="middle"><a href="docs/support/alipay.jpg"><img src="docs/support/alipay.jpg" width="198" alt="支付宝赞赏码"></a></td>
  </tr>
</table>

点击图片可查看原图。感谢你的支持！
