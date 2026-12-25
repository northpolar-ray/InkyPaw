<p align="center">
  <a href="README.md">简体中文</a> · <strong>English</strong> · <a href="README.ja.md">日本語</a> · <a href="README.zh-TW.md">繁體中文</a>
</p>

<h1 align="center">InkyPaw</h1>

<p align="center">A little black cat for your desktop. Move the pointer and watch those paws catch up.</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2"><img src="docs/assets/cover.jpg" alt="Meet Lumi, InkyPaw’s round-eyed black cat. Play the 28-second video." width="960"></a>
</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/?lang=en"><strong>Try it in your browser</strong></a> · <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2">Watch the 28-second video</a> · <a href="https://inkypaw.ragcodes.com/?lang=en#setup">Installation guide</a> · <a href="https://inkypaw.ragcodes.com/?lang=en#coffee">Buy me a coffee</a>
</p>

## Download InkyPaw 1.1.0

**Lumi**, the wide-eyed kitten, greets you on first launch. Prefer **Ink**, the classic cat with golden eyes? Choose **墨团** in the desktop menu. InkyPaw remembers your choice the next time you open it.

| Platform | Download | First launch |
| --- | --- | --- |
| macOS 14 or later · Apple silicon and Intel | [Universal ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-macOS-universal.zip) | Unzip the archive, drag `InkyPaw.app` into Applications, then open it. Click the paw in the menu bar. |
| Windows 10 / 11 · x64 | [Portable ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-Windows-x64.zip) | Extract the entire archive and double-click `InkyPaw.exe`. Look for the black cat in the taskbar notification area. The runtime is included. |

[Release notes](https://github.com/northpolar-ray/InkyPaw/releases/tag/v1.1.0) · [SHA-256 checksums](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/SHA256SUMS.txt) · [All releases](https://github.com/northpolar-ray/InkyPaw/releases/)

The macOS app has an ad hoc signature and hasn’t been notarized by Apple. The Windows app is unsigned. If your system displays a warning, check the download source and compare the archive’s SHA-256 checksum with the one on the release page.

The website and this guide are available in English, Japanese, Simplified Chinese, and Traditional Chinese. The desktop menus currently use Simplified Chinese. The original labels below will help you find each setting.

## Play with your cat

| Action | How it works |
| --- | --- |
| Switch cats | On Mac, click the paw and open `切换猫咪`. On Windows, open the tray menu. Choose `Lumi · 圆眼黑猫` or `墨团 · 经典黑猫`. |
| Watch a paw tap or a roll | Left and right clicks move the two front paws. Scroll for a roll. Leave the pointer still and your cat will settle down for a nap. |
| Toss the yarn | Click the ball to start a chase, or drag and flick it. Right-click the ball to hide it. Choose `把毛线球放到鼠标旁` to bring it back beside your pointer. |
| Hear a meow | Change the system output volume. Turn off `调节系统音量时叫一声` to silence that response. A separate setting controls sounds for paw taps, rolls, and purring. |

If you don’t hear a meow, check that your device isn’t muted. Try `试听叫声` on Mac or `演示动作` → `喵一声` on Windows. Some external monitors and audio devices have their own hardware volume controls. A meow requires a change to the system output level.

The [browser demo](https://inkypaw.ragcodes.com/?lang=en) responds only to actions on the page. Select a name above the play area to switch cats. Click the speaker or the meow button to enable sound.

## Desktop behavior and privacy

Both desktop apps work offline. Clicks pass through the cat to the window underneath. Only the ball catches clicks and drags. InkyPaw reads pointer movement, clicks, scrolling, and output volume to animate your cat. It doesn’t change your system volume, use the microphone, record your screen, or upload activity logs. The lock screen, secure system prompts, and some exclusive full-screen apps may hide your cat.

## Build and test

Start each section in the repository root.

### macOS

Install the Xcode Command Line Tools on macOS 14 or later.

```sh
cd mac
./build.sh
./test.sh
open build/InkyPaw.app
```

The script creates a universal app for arm64 and x86_64 and a ZIP in `mac/build/`. From `mac/`, run `./test.sh --live` in a logged-in desktop session to check the overlay, click-through behavior, display refresh callbacks, and rendering.

### Windows

Install the .NET 10 SDK and run the following command in PowerShell on Windows.

```powershell
./windows/build.ps1 -Test
```

The portable archive and pose preview appear in `windows/build/`. See the [Windows build notes in Chinese](windows/README.md) and the [test workflow](.github/workflows/windows.yml).

### Website

The static site in `docs/` needs no build step. Serve it with Python 3 and open the [local demo](http://127.0.0.1:8733/?lang=en).

```sh
python3 -m http.server 8733 --bind 127.0.0.1 --directory docs
```

## Source and credits

- The project code is available under the [MIT License](LICENSE). Explore how Lumi is drawn on [macOS in Swift](mac/Sources/Lumi.swift), [Windows in C#](windows/engine/Lumi.cs), and [the web with Canvas 2D](docs/play/lumi.js).
- Parts of the Windows animation and overlay code are adapted from [miniongk/PawCursor](https://github.com/miniongk/PawCursor/tree/f8f630244a4217a7acefa56ddcc7abcc055a9071) under its [original MIT License](windows/licenses/PawCursor-MIT.txt). [NLayer](windows/licenses/NLayer-MIT.txt) decodes the MP3 files.
- [Audio sources and licenses](shared/CREDITS.md) · [Figtree font license](docs/assets/OFL.txt)

## Buy me a coffee

If your cat brightens your day, you can [buy the developer a coffee](https://inkypaw.ragcodes.com/?lang=en#coffee) via WeChat Pay or Alipay. If you host your own copy of the site, replace or remove the payment codes and links.

<div align="center">
<table>
<tr><th>WeChat Pay</th><th>Alipay</th></tr>
<tr>
<td align="center"><a href="docs/assets/wechat.png"><img src="docs/assets/wechat.png" width="192" alt="WeChat Pay"></a></td>
<td align="center"><a href="docs/assets/alipay.png"><img src="docs/assets/alipay.png" width="192" alt="Alipay"></a></td>
</tr>
</table>
</div>
