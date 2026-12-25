// Simplified Chinese stays in the HTML so the page also reads well without JS.
// The remaining strings are for controls that are created or changed at runtime.
const simplified = { soundOn: '打开声音', soundOff: '关闭声音', ball: '毛线球，轻点拍球或拖动甩出' };

const english = {
  title: 'InkyPaw · Bring Lumi the black cat to your desktop',
  description: 'Lumi is a little black cat who follows your cursor. Play with a ball of yarn here or get the free, open-source app for Mac and Windows. Works offline.',
  sharing: 'Two black cats and a ball of yarn. Play here or download InkyPaw free for Mac and Windows.',
  navigation: 'Main navigation', language: 'Choose language',
  moves: 'Cat moves', setup: 'Installation', coffee: 'Buy me a coffee',
  free: 'Free & open source', trailer: 'Watch · 22s',
  prefix: 'A little ', cat: 'black cat', comma: '', desktop: 'on your desktop', period: '.',
  intro: 'Meet ', hobbies: ', who loves chasing cursors and yarn.',
  volume: 'Change the volume and you’ll hear a meow.',
  mac: 'Get for macOS', system: 'macOS 14+ · Apple silicon & Intel', windows: 'Get for Windows',
  switchCat: 'Choose your cat', ink: 'Ink', soundOn: 'Turn sound on', soundOff: 'Mute sound',
  drag: 'Drag the yarn', ball: 'Ball of yarn. Tap to play or drag and release to throw.',
  canvas: 'Move your cursor here and the cat will follow. You can also use the buttons below.',
  dock: 'Play with the cat', purr: 'Pet', play: 'Bat yarn', roll: 'Roll', meow: 'Meow', sleep: 'Nap',
  movesLead: 'See how ', movesEnd: ' responds on your desktop.',
  chase: 'Hot on your heels', chaseText: 'Move the cursor and watch those little paws catch up.',
  pounce: 'Catch!', pounceText: 'Toss the yarn and the cat will chase it down and bat it back.',
  talk: 'A little hello', talkText: 'Change the system volume to hear a meow.',
  rest: 'Just a quick nap', restText: 'Leave the mouse still and the cat will curl up for a nap.',
  welcome: 'Unzip the app, open it and say hello.',
  backup: 'GitHub downloads & checksums',
  askMac: 'How do I install InkyPaw on a Mac?',
  answerMac: 'Unzip the download, drag InkyPaw into Applications and open it. Click the paw in the menu bar to bring back the yarn, adjust sounds or quit.',
  noticeMac: 'This build is signed locally and hasn’t been notarized by Apple. If macOS blocks it, check the download source and checksum first. If you trust the app, go to System Settings → Privacy & Security and choose Open Anyway.',
  askWindows: 'How do I run it on Windows?',
  answerWindows: 'Extract the entire ZIP to a folder and double-click InkyPaw.exe. The runtime is included. Click the black cat in the system tray to change settings or quit.',
  noticeWindows: 'The app is unsigned. If Windows shows a warning, verify the source and SHA-256 checksum on the GitHub release page first.',
  askSwitch: 'How do I switch between Lumi and Ink?',
  answerSwitch: 'On this page, choose a name above the playground. In the desktop app, use the menu bar or system tray. The app remembers your choice when you restart.',
  askBall: 'How do I play with the yarn?',
  answerBall: 'Tap the ball to start a chase, or drag and release to throw it. In the desktop app, right-click the ball to put it away. Clicks pass through the cat to the windows behind it.',
  askAudio: 'Why don’t I hear a meow when I change the volume?',
  answerAudio: 'Try the sound preview in the app menu. Check that sound effects are on and your system isn’t muted. Only the desktop app responds to changes in system output volume. Some displays and audio devices control volume independently, so the system may not detect the change.',
  support: 'Buy me a coffee', smile: 'Did the cats make you smile?', thanks: 'Treat the developer to a coffee.',
  wechat: 'WeChat Pay', alipay: 'Alipay', wechatQR: 'WeChat Pay QR code', alipayQR: 'Alipay QR code',
  scan: 'Tap to enlarge and scan with the matching app.', top: 'Back to top ↑', close: 'Close',
  save: 'Save QR code', movie: 'Meet Lumi', closeMovie: 'Close video',
  video: 'InkyPaw demo video', openVideo: 'Open video in a new tab ↗',
};

const japanese = {
  title: 'InkyPaw · 黒猫の Lumi をデスクトップに',
  description: 'マウスカーソルを追いかける小さな黒猫、Lumi。毛糸玉で遊んだら、Mac や Windows のデスクトップにお迎えしませんか。無料のオープンソースアプリで、オフラインでも使えます。',
  sharing: '黒猫が2匹、毛糸玉がひとつ。ここで遊ぶことも、Mac 版や Windows 版を無料でダウンロードすることもできます。',
  navigation: 'メインメニュー', language: '言語を選択',
  moves: 'しぐさ図鑑', setup: 'インストール', coffee: '応援する',
  free: '無料・オープンソース', trailer: '22秒の動画',
  prefix: '小さな', cat: '黒猫', comma: 'が、', desktop: 'デスクトップに', period: '。',
  intro: '黒猫の ', hobbies: ' はカーソルと毛糸玉が大好き。',
  volume: '音量を変えると、ニャーとお返事します。',
  mac: 'macOS 版を入手', system: 'macOS 14+ · Apple シリコンと Intel', windows: 'Windows 版を入手',
  switchCat: '猫を選ぶ', ink: 'Ink', soundOn: '音をオンにする', soundOff: '音をオフにする',
  drag: '毛糸玉をドラッグ', ball: '毛糸玉。タップして遊ぶか、ドラッグして離すと投げられます。',
  canvas: 'ここでカーソルを動かすと、猫が追いかけます。下のボタンでも遊べます。',
  dock: '猫と遊ぶ', purr: 'なでる', play: '毛糸玉', roll: 'ごろん', meow: 'ニャー', sleep: 'お昼寝',
  movesLead: 'デスクトップでの ', movesEnd: ' のしぐさを見てみよう。',
  chase: 'とことこ', chaseText: 'カーソルを動かすと、短い足で一生懸命追いかけます。',
  pounce: '猫パンチ', pounceText: '毛糸玉を投げると、追いかけて前足ではじき返します。',
  talk: 'ニャーとご挨拶', talkText: 'パソコンの音量を変えると、鳴き声でお返事します。',
  rest: 'ちょっとひと眠り', restText: 'マウスを動かさずにいると、丸くなってお昼寝します。',
  welcome: '解凍してアプリを開いたら、猫にご挨拶。',
  backup: 'GitHub での入手とチェックサム',
  askMac: 'Mac にインストールするには？',
  answerMac: 'ダウンロードしたファイルを解凍し、InkyPaw を「アプリケーション」にドラッグして開きます。メニューバーの肉球アイコンから、毛糸玉の呼び戻し、効果音の設定、アプリの終了ができます。',
  noticeMac: 'このバージョンはローカル署名のみで、Apple の公証を受けていません。macOS にブロックされた場合、まず配布元とチェックサムをご確認ください。信頼できる場合は、「システム設定」→「プライバシーとセキュリティ」で「このまま開く」を選択してください。',
  askWindows: 'Windows で起動するには？',
  answerWindows: 'ZIP ファイルをお好きなフォルダーにすべて展開し、InkyPaw.exe をダブルクリックしてください。ランタイムは同梱されています。タスクバーの通知領域にある黒猫アイコンから、設定の変更やアプリの終了ができます。',
  noticeWindows: 'アプリは未署名です。警告が表示されたら、まず GitHub のリリースページで配布元と SHA-256 チェックサムをご確認ください。',
  askSwitch: 'Lumi と Ink を切り替えるには？',
  answerSwitch: 'このページでは、遊び場の上部にある猫の名前を選びます。デスクトップ版ではメニューバーまたは通知領域から切り替えられます。次回起動時も選んだ猫が登場します。',
  askBall: '毛糸玉で遊ぶには？',
  answerBall: '毛糸玉をタップすると猫が追いかけます。ドラッグして離すと投げられます。デスクトップ版では毛糸玉を右クリックすると片づけられます。猫の上をクリックしても背後のウインドウを操作できます。',
  askAudio: '音量を変えても鳴かないのはなぜ？',
  answerAudio: 'アプリのメニューで鳴き声を試し、効果音の設定とパソコンの消音状態をご確認ください。システムの出力音量に反応するのはデスクトップ版のみです。外部ディスプレイやオーディオ機器の本体で音量を調節すると、システムが変化を検出できないことがあります。',
  support: '開発を応援する', smile: '猫たちに癒やされたら、', thanks: '開発者にコーヒーを一杯どうぞ。',
  wechat: 'WeChat Pay', alipay: 'Alipay', wechatQR: 'WeChat Pay の決済用 QR コード', alipayQR: 'Alipay の決済用 QR コード',
  scan: 'タップで拡大し、各アプリで読み取ってください。', top: '上に戻る ↑', close: '閉じる',
  save: 'QR コードを保存', movie: 'Lumi に会おう', closeMovie: '動画を閉じる',
  video: 'InkyPaw の紹介動画', openVideo: '新しいタブで動画を開く ↗',
};

const traditional = {
  title: 'InkyPaw · 把小黑貓 Lumi 帶回桌面',
  description: 'Lumi 是一隻跟著滑鼠游標跑的小黑貓。先陪牠玩毛線球，再帶牠回到你的 Mac 或 Windows 桌面。免費開源，離線也能使用。',
  sharing: '兩隻黑貓，一團毛線。線上陪牠們玩，或免費下載 Mac 和 Windows 版。',
  navigation: '主導覽', language: '選擇語言',
  moves: '動作圖鑑', setup: '安裝指南', coffee: '請喝咖啡',
  free: '免費開源', trailer: '看 22 秒短片',
  prefix: '一隻', cat: '黑貓', comma: '，', desktop: '住進你的桌面', period: '。',
  intro: '牠叫 ', hobbies: '，喜歡追游標、拍毛線球。',
  volume: '調一下系統音量，牠還會對你喵一聲。',
  mac: '下載 macOS 版', system: 'macOS 14+ · Apple 晶片與 Intel', windows: '下載 Windows 版',
  switchCat: '切換貓咪', ink: '墨團', soundOn: '開啟聲音', soundOff: '關閉聲音',
  drag: '拖曳毛線球', ball: '毛線球，輕點拍球或拖曳後放開甩出。',
  canvas: '在這裡移動滑鼠，小貓會跟著你跑。也可以使用下方的動作按鈕。',
  dock: '和小貓玩', purr: '摸摸頭', play: '拍毛球', roll: '打個滾', meow: '喵一聲', sleep: '打個盹',
  movesLead: '桌面上的 ', movesEnd: '，會怎麼回應你？',
  chase: '一路小跑', chaseText: '移動滑鼠，牠會邁開小短腿跟上。',
  pounce: '出爪攔截', pounceText: '甩出毛線球，看牠追上去拍回來。',
  talk: '喵，你好呀', talkText: '調整系統音量，就能聽到牠回應。',
  rest: '就瞇一會兒', restText: '滑鼠不動了，牠會慢慢趴下打盹。',
  welcome: '解壓縮，開啟，和小貓打聲招呼。',
  backup: 'GitHub 備用下載與檢查碼',
  askMac: '如何在 Mac 上安裝？',
  answerMac: '解壓縮後，將 InkyPaw 拖到「應用程式」並開啟。點選選單列上的肉球圖示，即可找回毛線球、調整音效或結束程式。',
  noticeMac: '此版本採用本機簽署，尚未通過 Apple 公證。若系統阻擋開啟，請先核對下載來源與檢查碼。確認信任後，可前往「系統設定」→「隱私權與安全性」選擇「強制打開」。',
  askWindows: '如何在 Windows 上執行？',
  answerWindows: '把壓縮檔完整解壓縮到你喜歡的資料夾，按兩下 InkyPaw.exe 即可。已內含執行階段環境。點選工作列通知區域的黑貓圖示，即可調整設定或結束程式。',
  noticeWindows: '程式尚未簽署。若出現系統提示，請先核對 GitHub 發佈頁面的來源與 SHA-256 檢查碼。',
  askSwitch: '如何在 Lumi 和墨團之間切換？',
  answerSwitch: '網頁版只要點選遊樂場上方的貓咪名字即可切換。桌面版可從選單列或系統匣切換，重新啟動後會保留你的選擇。',
  askBall: '怎麼和毛線球玩？',
  answerBall: '輕點一下讓小貓追過去，按住拖曳再放開，就能把球甩出去。桌面版可在球上按右鍵收起玩具。點選貓咪時，仍可操作牠身後的視窗。',
  askAudio: '為什麼調音量沒聽到喵聲？',
  answerAudio: '請先在選單中試聽叫聲，檢查音效設定和系統是否靜音。只有桌面版會回應系統輸出音量的實際變化。部分外接螢幕和獨立音訊裝置由硬體控制音量，系統可能偵測不到變化。',
  support: '請喝咖啡', smile: '如果小貓讓你笑了一下，', thanks: '歡迎請開發者喝杯咖啡。',
  wechat: '微信支付', alipay: '支付寶', wechatQR: '微信收款碼', alipayQR: '支付寶收款碼',
  scan: '點選放大，用對應的 App 掃碼', top: '回到頂端 ↑', close: '關閉',
  save: '儲存收款碼', movie: '遇見 Lumi', closeMovie: '關閉短片',
  video: 'InkyPaw 產品短片', openVideo: '在新分頁開啟影片 ↗',
};

const languages = {
  'zh-CN': { tag: 'zh-Hans', short: '简中', text: simplified },
  en: { tag: 'en', short: 'EN', text: english },
  ja: { tag: 'ja', short: '日本語', text: japanese },
  'zh-TW': { tag: 'zh-Hant', short: '繁中', text: traditional },
};
const preference = 'inkypaw.language';
let strings = simplified;

function normalize(value) {
  const code = value?.toLowerCase().replaceAll('_', '-');
  const lang = code?.split('-')[0];
  if (lang === 'ja' || lang === 'en') return lang;
  if (lang !== 'zh') return;
  if (code.includes('-hans')) return 'zh-CN';
  return /-(hant|hk|mo|tw)(-|$)/.test(code) ? 'zh-TW' : 'zh-CN';
}
function initialLanguage() {
  const link = normalize(new URL(location.href).searchParams.get('lang'));
  if (link) return link;
  try {
    const saved = normalize(localStorage.getItem(preference));
    if (saved) return saved;
  } catch { /* Storage may be restricted in a private window. */ }
  return navigator.languages.map(normalize).find(Boolean) || normalize(navigator.language) || 'en';
}

export function labelSound(button, on) {
  button.title = on ? strings.soundOff : strings.soundOn;
  button.setAttribute('aria-label', button.title);
}

export function installLanguage() {
  const picker = document.querySelector('#language');
  const sound = document.querySelector('#sound');
  const description = document.querySelector('meta[name=description]');
  const shareTitle = document.querySelector('meta[property="og:title"]');
  const sharing = document.querySelector('meta[property="og:description"]');
  simplified.description = description.content;
  simplified.sharing = sharing.content;
  // Keep the SVGs, the selected cat and the active game intact when switching.
  const targets = [];
  for (const element of document.querySelectorAll('[data-t]')) {
    const text = [...element.childNodes].find(n => n.nodeType === Node.TEXT_NODE && n.data.trim());
    const key = element.dataset.t;
    simplified[key] = text.data;
    targets.push(words => { text.data = words[key]; });
  }
  for (const [name, attr] of [['label', 'aria-label'], ['alt', 'alt']]) {
    for (const element of document.querySelectorAll('[data-' + name + ']')) {
      const key = element.dataset[name];
      simplified[key] = element.getAttribute(attr);
      targets.push(words => element.setAttribute(attr, words[key]));
    }
  }
  function apply(id) {
    const language = languages[id];
    document.documentElement.lang = language.tag;
    picker.value = id;
    document.querySelector('#lang-short').textContent = language.short;
    strings = language.text;
    for (const update of targets) update(strings);
    description.content = strings.description;
    sharing.content = strings.sharing;
    shareTitle.content = strings.title;
    labelSound(sound, sound.getAttribute('aria-pressed') === 'true');
    document.querySelector('#cat + button').setAttribute('aria-label', strings.ball);
    const activeCat = document.querySelector('.switcher [aria-pressed=true]').textContent;
    for (const label of document.querySelectorAll('.petname')) label.textContent = activeCat;
    const modal = document.querySelector('dialog[aria-labelledby="pay-name"]');
    if (modal.dataset.payId) {
      modal.querySelector('h3').textContent = strings[modal.dataset.payId];
      modal.querySelector('img').alt = strings[modal.dataset.payId + 'QR'];
    }
  }
  apply(initialLanguage());
  picker.addEventListener('change', () => {
    const id = picker.value;
    apply(id);
    try { localStorage.setItem(preference, id); } catch { /* Use the current page only. */ }
    const url = new URL(location.href);
    if (url.searchParams.has('lang')) {
      url.searchParams.set('lang', id);
      history.replaceState(history.state, '', url);
    }
  });
}
