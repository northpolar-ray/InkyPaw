# 墨团 InkyPaw

一只住在桌面上的小黑猫。移动鼠标，它会跑来跟着你。轻轻拨一下毛线球，它会追上去拍回来。调节系统音量，它会喵一声。

[在线逗猫](https://northpolar-ray.github.io/InkyPaw/) · [安装指南](https://northpolar-ray.github.io/InkyPaw/#setup) · [所有版本与校验值](https://github.com/northpolar-ray/InkyPaw/releases) · [请喝咖啡](https://northpolar-ray.github.io/InkyPaw/#coffee)

| 平台 | 下载 | 运行 |
| --- | --- | --- |
| macOS 14+，Apple 芯片或 Intel | [通用 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.0.0/InkyPaw-macOS-universal.zip) | 解压，将 InkyPaw.app 拖到“应用程序”，打开后从菜单栏的爪印管理 |
| Windows 10 / 11 x64 | [便携 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.0.0/InkyPaw-Windows-x64.zip) | 完整解压，双击 InkyPaw.exe，从任务栏通知区域管理 |

macOS 版采用本地签名，尚未经过 Apple 公证。Windows 版未签名。如果系统提示无法验证开发者，请先核对发布来源与 SHA-256。两个桌面版都只包含黑猫，均可离线运行。

## 怎么玩

- 左右键控制两只前爪，滚动滚轮让它打滚。鼠标停下后，墨团会坐下、打盹。
- 点一下毛线球，或按住拖到别处再甩出去。右键点球能收起它，菜单里可以重新唤出。猫咪本身不会挡住点击。
- 调节默认输出设备的系统音量会触发叫声。可在菜单中试听、静音或切换音效。部分外接音频设备使用独立硬件音量，可能无法触发。
- 网页是独立的互动演示，仅响应页面内操作。点击扬声器或“喵一声”可打开声音。

桌面程序读取鼠标位置、点击、滚动及系统输出音量来驱动动画。不会调节系统音量，不需要麦克风或录屏，也不上传操作记录。锁屏、系统安全窗口和某些独占全屏内容可能无法显示宠物。

## 从源码运行

### macOS

安装 Xcode 命令行工具，在 macOS 14 或更新版本上执行以下命令。

```sh
cd mac
./build.sh
./test.sh
open build/InkyPaw.app
```

构建脚本生成 arm64 和 x86_64 双架构应用与 ZIP。另可在已登录的图形会话中运行 `./test.sh --live`，验证浮窗、点击穿透、刷新回调与绘制。

### Windows

安装 .NET 10 SDK，在仓库根目录用 PowerShell 执行以下命令。

```powershell
./windows/build.ps1 -Test
```

包含运行时的压缩包输出到 `windows/build/`。详见 [Windows 说明](windows/README.md) 和 [自动化测试](.github/workflows/windows.yml)。

### 网页

无需构建。用静态服务器托管 `docs/`，例如在仓库根目录运行以下命令，然后访问 [本地演示](http://127.0.0.1:8733/)。

```sh
python3 -m http.server 8733 --bind 127.0.0.1 --directory docs
```

## 来源与授权

- 本项目代码使用 [MIT 许可](LICENSE)。Mac 版使用 Swift 和 AppKit，网页使用 Canvas 2D，根据关节位置和动作相位逐帧绘制。
- Windows 版的动画与图层部分改编自 [miniongk/PawCursor](https://github.com/miniongk/PawCursor/tree/f8f630244a4217a7acefa56ddcc7abcc055a9071)，保留[上游 MIT 声明](windows/licenses/PawCursor-MIT.txt)。音频解码使用 [NLayer](windows/licenses/NLayer-MIT.txt)。
- [声音来源与许可](shared/CREDITS.md) · [Figtree 字体许可](docs/assets/OFL.txt)
- 网站上的两张收款码仅供自愿赞助项目作者使用。自行部署时请替换或移除收款码及对应入口。
