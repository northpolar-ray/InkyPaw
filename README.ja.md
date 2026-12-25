<p align="center">
  <a href="README.md">简体中文</a> · <a href="README.en.md">English</a> · <strong>日本語</strong> · <a href="README.zh-TW.md">繁體中文</a>
</p>

<h1 align="center">InkyPaw</h1>

<p align="center">デスクトップに、小さな黒猫を。マウスを動かすと、小走りでカーソルを追いかけます。</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2"><img src="docs/assets/cover.jpg" alt="まんまるな目の黒猫 Lumi に会いに行こう。クリックで28秒の動画を再生。" width="960"></a>
</p>

<p align="center">
  <a href="https://inkypaw.ragcodes.com/?lang=ja"><strong>ブラウザで遊ぶ</strong></a> · <a href="https://inkypaw.ragcodes.com/media/InkyPaw-Lumi-1.1.mp4?cut=2">28秒の動画を見る</a> · <a href="https://inkypaw.ragcodes.com/?lang=ja#setup">インストールガイド</a> · <a href="https://inkypaw.ragcodes.com/?lang=ja#coffee">コーヒーをおごる</a>
</p>

## InkyPaw 1.1.0 をダウンロード

初めて起動すると、まんまるな目の **Lumi** がお出迎え。金色の瞳の **Ink** に会いたいときは、デスクトップ版のメニューで「墨团」を選んでください。次に起動したときも、前回選んだ猫が現れます。

| 対応環境 | ダウンロード | 起動方法 |
| --- | --- | --- |
| macOS 14 以降 · Apple シリコンおよび Intel | [ユニバーサル版 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-macOS-universal.zip) | ZIP を展開し、`InkyPaw.app` を「アプリケーション」に移動して開きます。メニューバーの肉球アイコンから設定できます。 |
| Windows 10 / 11 · x64 | [ポータブル版 ZIP](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/InkyPaw-Windows-x64.zip) | ZIP をすべて展開し、`InkyPaw.exe` をダブルクリックします。設定はタスクバーの通知領域にある黒猫アイコンから開けます。ランタイムは同梱されています。 |

[リリースノート](https://github.com/northpolar-ray/InkyPaw/releases/tag/v1.1.0) · [SHA-256 チェックサム](https://github.com/northpolar-ray/InkyPaw/releases/download/v1.1.0/SHA256SUMS.txt) · [すべてのリリース](https://github.com/northpolar-ray/InkyPaw/releases/)

macOS 版はアドホック署名済みで、Apple の公証は受けていません。Windows 版は未署名です。警告が表示された場合は、入手先を確認し、ZIP の SHA-256 がリリースページの値と一致するかお確かめください。

公式サイトとこのガイドは、日本語、英語、中国語（簡体字・繁体字）に対応しています。デスクトップ版のメニューは現在、簡体字中国語で表示されます。以下では、画面上の項目名をそのまま記載しています。

## 猫と遊ぶ

| やりたいこと | 操作 |
| --- | --- |
| 猫を切り替える | Mac では肉球アイコンから `切换猫咪` を、Windows では黒猫アイコンからメニューを開きます。`Lumi · 圆眼黑猫` と `墨团 · 经典黑猫`（Ink）から選べます。 |
| 前足でタッチする・転がる | 左クリックと右クリックで、猫がそれぞれの前足を出します。スクロールすると、ころんとひと回転。しばらくマウスを動かさずにいると、座ってうとうとし始めます。 |
| 毛糸玉を投げる | クリックすると猫が追いかけます。ドラッグして勢いをつけて離すと、遠くへ転がせます。右クリックで隠し、`把毛线球放到鼠标旁` でカーソルのそばに呼び戻せます。 |
| 鳴き声を聞く | システムの出力音量を変えると、猫が「ニャー」と応えます。`调节系统音量时叫一声` でこの反応をオフにできます。前足でタッチする音や、転がる音、のどを鳴らす音も別途オンにできます。 |

鳴き声が聞こえないときは、まずミュートを確認してください。Mac では `试听叫声`、Windows では `演示动作` → `喵一声` で試聴できます。外部ディスプレイやオーディオ機器のつまみを回しても、システム側の出力音量が変わらない場合は鳴きません。

[ブラウザ版デモ](https://inkypaw.ragcodes.com/?lang=ja)はページ内の操作だけに反応します。遊び場の上にある名前を押すと猫が切り替わります。スピーカーのアイコンか鳴き声のボタンを押すと、音が出ます。

## デスクトップでの動作とプライバシー

どちらのデスクトップ版もオフラインで使えます。猫の上をクリックしても、その下のウインドウを操作できます。クリックやドラッグを受け付けるのは毛糸玉だけです。

InkyPaw はマウスの位置、クリック、スクロール、システムの出力音量を読み取り、猫の動きに反映します。システム音量の変更、マイクの使用、画面の収録、操作履歴の送信は行いません。ロック画面やセキュリティの確認画面、一部の排他フルスクリーンアプリでは猫が隠れることがあります。

## ビルドとテスト

各手順はリポジトリのルートディレクトリから始めます。

### macOS

macOS 14 以降で Xcode のコマンドラインツールをインストールしてから実行します。

```sh
cd mac
./build.sh
./test.sh
open build/InkyPaw.app
```

`mac/build/` に arm64 と x86_64 の両方に対応したアプリと ZIP が生成されます。Mac にログインした状態で `mac/` から `./test.sh --live` を実行すると、ウインドウの重ね合わせ、クリックの透過、画面更新のコールバック、描画を確認できます。

### Windows

.NET 10 SDK をインストールし、Windows の PowerShell で実行します。

```powershell
./windows/build.ps1 -Test
```

ポータブル版の ZIP とポーズのプレビュー画像は `windows/build/` に保存されます。[Windows 版のビルド手順（中国語）](windows/README.md)と[自動テストの設定](.github/workflows/windows.yml)もご覧ください。

### ウェブサイト

`docs/` はビルド不要の静的サイトです。Python 3 でサーバーを起動して、[ローカルのデモ](http://127.0.0.1:8733/?lang=ja)を開きます。

```sh
python3 -m http.server 8733 --bind 127.0.0.1 --directory docs
```

## ソースコードとライセンス

- 本プロジェクトのコードは [MIT ライセンス](LICENSE)で公開しています。Lumi の描画処理は [macOS 版（Swift）](mac/Sources/Lumi.swift)、[Windows 版（C#）](windows/engine/Lumi.cs)、[ウェブ版（Canvas 2D）](docs/play/lumi.js)で確認できます。
- Windows 版のアニメーションと透過ウインドウの一部には [miniongk/PawCursor](https://github.com/miniongk/PawCursor/tree/f8f630244a4217a7acefa56ddcc7abcc055a9071) のコードを改変して使用し、[元の MIT ライセンス](windows/licenses/PawCursor-MIT.txt)を同梱しています。MP3 のデコードには [NLayer](windows/licenses/NLayer-MIT.txt) を使用しています。
- [音源とライセンス](shared/CREDITS.md) · [Figtree のフォントライセンス](docs/assets/OFL.txt)

## コーヒーをおごる

猫との時間を楽しんでいただけたら、WeChat Pay または Alipay で[作者にコーヒーを一杯おごる](https://inkypaw.ragcodes.com/?lang=ja#coffee)ことができます。ご自身でサイトを公開する場合は、支払い用の QR コードとリンクを差し替えるか、削除してください。

<div align="center">
<table>
<tr><th>WeChat Pay（微信支付）</th><th>Alipay（支付宝）</th></tr>
<tr>
<td align="center"><a href="docs/assets/wechat.png"><img src="docs/assets/wechat.png" width="192" alt="WeChat Pay（微信支付）"></a></td>
<td align="center"><a href="docs/assets/alipay.png"><img src="docs/assets/alipay.png" width="192" alt="Alipay（支付宝）"></a></td>
</tr>
</table>
</div>
