# InkyPaw · Windows 版

在 Windows 10 或 11 x64 上解压 `InkyPaw-Windows-x64.zip`，双击 `InkyPaw.exe`。包含 .NET 运行时，首次启动会将部分本机库释放到系统临时目录。程序未做 Windows 代码签名，建议通过项目的 GitHub Releases 下载并核对 SHA-256。

- 默认角色为 **Lumi · 圆眼黑猫**。在托盘菜单中选择 **墨团 · 经典黑猫** 即可切换，重启后保留选择。
- 移动鼠标，黑猫跟随。左右键对应两只前爪，中键拍双爪，滚轮让它翻滚。光标静止后它会自己休息。
- 点击毛线球，猫会追上去拍球，再用双爪拦球。也可以拖动后甩出，或停稳后松手放下。右键毛线球可将它收起。只有球能接收点击，猫和线尾都允许点击穿透。
- 用音量键或系统滑块调节默认输出设备的主音量，猫就会喵一声。静音或音量降到零时保持安静。可在托盘菜单里关闭喵声，或打开其他动作音效。
- 点击任务栏通知区域的黑猫图标，可调整大小、换球的颜色、找回毛线球、预览动作、暂停或退出。托盘图标可能在隐藏图标区内。

程序不添加开机启动项。鼠标事件通过 Windows Raw Input 获取，不拦截按键，不访问麦克风。音量通过 Core Audio 只读查询。程序可离线运行，点击官网或请喝咖啡时才会调用浏览器。偏好设置保存在 `%LOCALAPPDATA%\InkyPaw\settings.json`。

## 构建与验证

使用 .NET 10 SDK，在仓库根目录运行以下 PowerShell 命令。

```powershell
./windows/build.ps1 -Test
```

脚本检查许可证文件，在 Windows 上启动 `InkyPaw.exe --smoke-test`，等待程序退出并检查 `windows/build/InkyPaw-smoke.txt`。测试覆盖两只猫的绘制与切换、偏好设置兼容性、透明图层绘制、14 段音频解码、音量事件动画、翻滚和两次拍球。脚本还会将两只猫的姿态预览保存为 `windows/build/InkyPaw-preview.png`。测试不播放声音，不改变系统音量，也不模拟鼠标输入。交互延迟、实际输出设备和多显示器切换需要手工验证。成品位于 `windows/build/InkyPaw-Windows-x64.zip`。

在 macOS 或 Linux 上可以交叉构建。以下命令不运行 Windows 测试。

```sh
dotnet publish windows/InkyPaw.csproj -c Release -r win-x64 --self-contained true -o windows/build/publish
cd windows/build/publish
zip -X -r ../InkyPaw-Windows-x64.zip InkyPaw.exe licenses
```

## 代码与声音来源

- `engine/` 的骨骼动画、轨迹计算、软件渲染及 `Layer.cs` 的图层实现改编自 [miniongk/PawCursor](https://github.com/miniongk/PawCursor/tree/f8f630244a4217a7acefa56ddcc7abcc055a9071)，保留[原 MIT 许可](licenses/PawCursor-MIT.txt)。Lumi 的轮廓与表情在 `engine/Lumi.cs` 中独立绘制。
- [NLayer](https://github.com/naudio/NLayer) 1.16.0 负责解码 MP3，见 [MIT 许可](licenses/NLayer-MIT.txt)。
- [声音来源及授权](../shared/CREDITS.md)。发布包的 `licenses/` 同时包含本项目、.NET 及其依赖的许可说明。
