<p align="center">
  <strong>简体中文</strong> · <a href="README.en.md">English</a> · <a href="README.ja.md">日本語</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

<h1 align="center">InkyPaw</h1>

<p align="center">把一只小黑猫带到桌面上。你动动鼠标，它就一路小跑跟上来。</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2"><img src="docs/assets/cover.jpg" alt="InkyPaw 的圆眼黑猫 Lumi，点击播放 28 秒短片" width="960"></a>
</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/"><strong>在线逗猫</strong></a> · <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2">观看 28 秒短片</a> · <a href="https://inkypaw.ragcodes.com/#setup">安装指南</a> · <a href="https://inkypaw.ragcodes.com/#coffee">请喝咖啡</a>
</p>

## 下载 InkyPaw 1.1.0

这次迎接你的是圆眼黑猫 **Lumi**。喜欢金色眼睛的 **墨团**？在桌面菜单里切换一次，下次打开时它还会在。

| 平台 | 下载 | 第一次打开 |
| --- | --- | --- |
| macOS 14 及以上 · Apple 芯片和 Intel | [通用 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-macOS-universal.zip) | 解压，将 `InkyPaw.app` 拖入「应用程序」并打开。点击菜单栏的爪印。 |
| Windows 10 / 11 · x64 | [便携 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-Windows-x64.zip) | 完整解压，双击 `InkyPaw.exe`。在任务栏通知区域找到黑猫图标。运行时已包含在内。 |

[版本说明](https://github.com/northpolar-ray/InkyPaw/releases/tag/v1.1.0) · [SHA-256 校验值](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/SHA256SUMS.txt) · [所有版本](https://github.com/northpolar-ray/InkyPaw/releases/)

macOS 版采用本地签名，尚未通过 Apple 公证。Windows 版未签名。如遇系统提示，请先核对下载来源和压缩包的 SHA-256。

官网和项目说明支持简体中文、繁体中文、英文和日文。桌面菜单目前使用简体中文。

## 和小猫玩

| 想做什么 | 试试看 |
| --- | --- |
| 换只猫 | Mac 上点击爪印 →「切换猫咪」，Windows 上点开托盘菜单，选择「Lumi · 圆眼黑猫」或「墨团 · 经典黑猫」。 |
| 看它拍爪、打滚 | 左右键分别对应两只前爪。滚动滚轮，它会打个滚。鼠标停久了，它会坐下、打盹。 |
| 扔毛线球 | 点一下球让它追，或按住拖动，甩手松开。右键点击可收起球。找不到球时，选「把毛线球放到鼠标旁」。 |
| 听它喵一声 | 调节系统输出音量。可在菜单中关闭「调节系统音量时叫一声」，或单独开启点击、翻滚和呼噜音效。 |

没听到叫声时，先检查系统是否静音。Mac 上可点「试听叫声」，Windows 上选「演示动作」→「喵一声」。部分外接显示器和音频设备独立控制音量，系统输出音量没有实际变化时，猫咪不会回应。

[网页演示](https://inkypaw.ragcodes.com/)只响应页面内的操作。在演示区上方点名字换猫，点击扬声器或「喵一声」开启声音。

## 桌面与隐私

两个桌面版都可以离线使用。猫咪不会挡住点击，只有毛线球会接收点击和拖动。程序读取鼠标位置、点击、滚动和系统输出音量来驱动动画，不更改系统音量，不使用麦克风或录屏，也不上传操作记录。锁屏、系统安全窗口及部分独占全屏应用可能遮住猫咪。

## 构建与测试

以下命令均从仓库根目录开始。

### macOS

在 macOS 14 或更新版本上安装 Xcode 命令行工具后运行以下命令。

```sh
cd mac
./build.sh
./test.sh
open build/InkyPaw.app
```

`mac/build/` 包含 arm64 和 x86_64 通用应用及 ZIP。在已登录的图形会话中，还可以从 `mac/` 执行 `./test.sh --live`，检查浮窗、点击穿透、刷新回调和绘制。

### Windows

安装 .NET 10 SDK，在 Windows 上用 PowerShell 构建并运行测试。

```powershell
./windows/build.ps1 -Test
```

便携压缩包和姿态预览保存在 `windows/build/`。参见 [Windows 构建说明](windows/README.md) 和 [自动化测试](.github/workflows/windows.yml)。

### 网页

`docs/` 是静态站点，无需构建。使用 Python 3 启动服务，再打开[本地演示](http://127.0.0.1:8733/)。

```sh
python3 -m http.server 8733 --bind 127.0.0.1 --directory docs
```

## 源码与许可

- 项目代码采用 [MIT 许可](LICENSE)。可以分别查看 [macOS 版（Swift）](mac/Sources/Lumi.swift)、[Windows 版（C#）](windows/engine/Lumi.cs) 和[网页版（Canvas 2D）](docs/play/lumi.js)如何绘制 Lumi。
- Windows 版的部分动画和透明图层实现改编自 [miniongk/PawCursor](https://github.com/miniongk/PawCursor/tree/f8f630244a4217a7acefa56ddcc7abcc055a9071)，保留[上游 MIT 声明](windows/licenses/PawCursor-MIT.txt)。MP3 解码使用 [NLayer](windows/licenses/NLayer-MIT.txt)。
- [声音来源与授权](shared/CREDITS.md) · [Figtree 字体许可](docs/assets/OFL.txt)

## 请喝咖啡

如果小猫给你带来了一点好心情，可以通过微信支付或支付宝[请作者喝杯咖啡](https://inkypaw.ragcodes.com/#coffee)。自行部署网站时，请替换或移除收款码及对应入口。

<div align="center">
<table>
<tr><th>微信支付</th><th>支付宝</th></tr>
<tr>
<td align="center"><a href="docs/assets/wechat.png"><img src="docs/assets/wechat.png" width="192" alt="微信支付"></a></td>
<td align="center"><a href="docs/assets/alipay.png"><img src="docs/assets/alipay.png" width="192" alt="支付宝"></a></td>
</tr>
</table>
</div>
