<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · <a href="README.ja.md">日本語</a> · <strong>繁體中文</strong>
</p>

<h1 align="center">InkyPaw</h1>

<p align="center">讓小黑貓住進你的桌面。滑鼠一動，牠就小跑步追上來。</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2"><img src="docs/assets/cover.jpg" alt="InkyPaw 的圓眼黑貓 Lumi，點一下播放 28 秒短片" width="960"></a>
</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/?lang=zh-TW"><strong>線上逗貓</strong></a> · <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2">觀看 28 秒短片</a> · <a href="https://inkypaw.ragcodes.com/?lang=zh-TW#setup">安裝指南</a> · <a href="https://inkypaw.ragcodes.com/?lang=zh-TW#coffee">請喝咖啡</a>
</p>

## 下載 InkyPaw 1.1.0

第一次開啟時，迎接你的是圓眼黑貓 **Lumi**。喜歡金色眼睛的 **墨團**？在桌面版選單切換一次，下次開啟時牠還會在。

| 平台 | 下載 | 第一次開啟 |
| --- | --- | --- |
| macOS 14 或更新版本 · Apple 晶片與 Intel | [通用版 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-macOS-universal.zip) | 解壓縮後，將 `InkyPaw.app` 拖到「應用程式」並開啟。按一下選單列的貓掌圖示即可調整設定。 |
| Windows 10 / 11 · x64 | [免安裝版 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-Windows-x64.zip) | 完整解壓縮後，按兩下 `InkyPaw.exe`。黑貓圖示會出現在工作列的通知區域。已內含執行階段。 |

[版本說明](https://github.com/northpolar-ray/InkyPaw/releases/tag/v1.1.0) · [SHA-256 校驗值](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/SHA256SUMS.txt) · [所有版本](https://github.com/northpolar-ray/InkyPaw/releases/)

macOS 版採用本機簽章，尚未通過 Apple 公證。Windows 版尚未簽章。若系統顯示警告，請先確認下載來源，並核對壓縮檔的 SHA-256 是否與發布頁相符。

官網和這份說明支援繁體中文、簡體中文、英文及日文。桌面版選單目前使用簡體中文，以下保留畫面上的選項名稱，方便對照。

## 和小貓玩

| 想做什麼 | 試試看 |
| --- | --- |
| 換隻貓 | Mac 上按一下貓掌圖示，再選 `切换猫咪`。Windows 上開啟通知區域的黑貓選單。選擇 `Lumi · 圆眼黑猫` 或 `墨团 · 经典黑猫`。 |
| 看牠拍爪、打滾 | 滑鼠左鍵和右鍵分別對應兩隻前爪。捲動滾輪，牠就會打個滾。滑鼠靜止一陣子，牠會坐下來打盹。 |
| 丟毛線球 | 點一下球讓牠追，或按住拖曳，順勢放開把球甩出去。在球上按右鍵可以收起來。找不到球時，選 `把毛线球放到鼠标旁`。 |
| 聽牠喵一聲 | 調整系統輸出音量。在選單取消勾選 `调节系统音量时叫一声` 就能關閉這個反應。也可以另外開啟拍爪、翻滾和呼嚕音效。 |

聽不到叫聲時，先檢查系統是否靜音。Mac 上可選 `试听叫声`，Windows 上選 `演示动作` → `喵一声`。部分外接螢幕和音訊裝置有獨立的音量控制，若系統輸出音量沒有實際改變，小貓就不會回應。

[網頁示範](https://inkypaw.ragcodes.com/?lang=zh-TW)只會回應網頁內的操作。點一下互動區上方的名字就能換貓，按喇叭圖示或貓叫按鈕即可開啟聲音。

## 桌面操作與隱私

兩個桌面版本都可以離線使用。點擊會穿過貓咪，讓你照常操作底下的視窗。只有毛線球會接收點擊和拖曳。InkyPaw 會讀取滑鼠位置、點擊、捲動和系統輸出音量來控制動畫，不會變更系統音量、使用麥克風、錄製螢幕或上傳操作紀錄。鎖定畫面、系統安全性提示和部分獨佔全螢幕應用程式可能會遮住貓咪。

## 建置與測試

以下各節都從專案根目錄開始操作。

### macOS

在 macOS 14 或更新版本安裝 Xcode 命令列工具後，執行下列指令。

```sh
cd mac
./build.sh
./test.sh
open build/InkyPaw.app
```

`mac/build/` 會產生支援 arm64 和 x86_64 的通用版應用程式和 ZIP。登入桌面後，還可以在 `mac/` 執行 `./test.sh --live`，檢查浮動視窗、點擊穿透、畫面更新回呼和繪圖。

### Windows

安裝 .NET 10 SDK，在 Windows 的 PowerShell 執行下列指令。

```powershell
./windows/build.ps1 -Test
```

免安裝版壓縮檔和姿勢預覽圖會儲存在 `windows/build/`。請參閱 [Windows 建置說明（簡體中文）](windows/README.md)和[自動化測試設定](.github/workflows/windows.yml)。

### 網站

`docs/` 是靜態網站，無須建置。使用 Python 3 啟動伺服器，再開啟[本機示範](http://127.0.0.1:8733/?lang=zh-TW)。

```sh
python3 -m http.server 8733 --bind 127.0.0.1 --directory docs
```

## 原始碼與授權

- 專案程式碼採用 [MIT 授權](LICENSE)。可以在 [macOS 版（Swift）](mac/Sources/Lumi.swift)、[Windows 版（C#）](windows/engine/Lumi.cs) 和[網頁版（Canvas 2D）](docs/play/lumi.js)查看 Lumi 的繪圖方式。
- Windows 版的部分動畫和透明視窗程式碼改編自 [miniongk/PawCursor](https://github.com/miniongk/PawCursor/tree/f8f630244a4217a7acefa56ddcc7abcc055a9071)，保留[原始 MIT 授權聲明](windows/licenses/PawCursor-MIT.txt)。MP3 解碼使用 [NLayer](windows/licenses/NLayer-MIT.txt)。
- [音效來源與授權](shared/CREDITS.md) · [Figtree 字型授權](docs/assets/OFL.txt)

## 請喝咖啡

如果小貓讓你多了一點好心情，可以透過微信支付或支付寶[請作者喝杯咖啡](https://inkypaw.ragcodes.com/?lang=zh-TW#coffee)。自行架站時，請替換或移除收款碼及相關連結。

<div align="center">
<table>
<tr><th>微信支付</th><th>支付寶</th></tr>
<tr>
<td align="center"><a href="docs/assets/wechat.png"><img src="docs/assets/wechat.png" width="192" alt="微信支付"></a></td>
<td align="center"><a href="docs/assets/alipay.png"><img src="docs/assets/alipay.png" width="192" alt="支付寶"></a></td>
</tr>
</table>
</div>
