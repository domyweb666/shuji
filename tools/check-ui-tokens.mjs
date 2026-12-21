#!/usr/bin/env node
// 擋畫面程式裡寫死的色碼、字級、間距、圓角。只准用 Domy 代號（Theme、Sp、Ty、Sz、Rd、DomyTokens）。
// 真的只用一次的數值，在那一行寫 `// domy-ignore: 原因`。
// 插畫（VineView 的藤、PotatoView 的地瓜座標）不在檢查範圍。
//
// 另外兩條，顏色代號分兩層（多米 iOS 開發準則 3-13；改善項目第 10 項改法 7）：
// 1. Theme.swift 的插畫色（Garden）那一段不准引用介面的梅紫代號（accent、strong、soft、tint、bright、brand）。
// 2. 介面元件檔不准用插畫色（Theme.garden(…)、garden.xxx、potatoRing、potatoSkip、baked…）。
//    插畫檔列例外：VineView、WeekVineView、HoldButton、HoldFX、TodayView（土）整檔，
//    FieldView 的 LeafMark／DayMark（月格葉花圖）與 WeekShelf（週卡底的土）、Components 的 PotatoView。真的要用的那一行寫 `// domy-garden: 原因`。
// 用法：node tools/check-ui-tokens.mjs
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const targets = ['Shuji/Views', 'Shuji/Design', 'Shuji/AI/AIViews.swift', 'Shuji/AI/TalkView.swift', 'ShujiWidget/ShujiWidget.swift'];
const skipFiles = new Set(['VineView.swift']);

const rules = [
  { name: '色碼', re: /0x[0-9A-Fa-f]{6}\b|#[0-9A-Fa-f]{6}\b/ },
  { name: '系統色', re: /Color\.(purple|blue|red|green|orange|gray|secondary|primary)\b|\.systemPurple|systemGroupedBackground/ },
  { name: '字級數字', re: /\.system\(size:\s*\d/ },
  { name: '系統字級（請用 Ty.*）', re: /\.font\(\.(largeTitle|title|title2|title3|headline|body|callout|subheadline|footnote|caption|caption2)\b/ },
  { name: '間距數字', re: /\.padding\((\.\w+,\s*)?-?\d+(\.\d+)?\)|spacing:\s*[1-9]\d*(\.\d+)?\b|EdgeInsets\(/ },
  { name: '尺寸數字', re: /\.frame\([^)]*\b(width|height|minHeight|maxHeight|minWidth):\s*\d/ },
  { name: '圓角數字', re: /cornerRadius:\s*\d/ },
];

// 介面元件檔不准用的插畫色
const gardenUse = /Theme\.(garden\(|gardenLight|gardenDark|potatoRing|potatoSkip|baked\w*)|\bgarden\.\w+/;
// 插畫檔：整檔不管插畫色
const gardenFiles = new Set(['VineView.swift', 'WeekVineView.swift', 'HoldButton.swift', 'HoldFX.swift', 'TodayView.swift', 'Tendril.swift', 'PullPotato.swift', 'FarmView.swift']);
// 插畫元件：這幾個 struct 裡面不管插畫色（檔名 → struct 名）
const gardenStructs = { 'FieldView.swift': ['LeafMark', 'DayMark', 'WeekShelf'], 'Components.swift': ['PotatoView'] };

/** 拿掉行尾註解（不管字串裡的 //，畫面程式的字串不會有色碼代號名） */
const code = (line) => line.replace(/\/\/.*$/, '');

function files(p) {
  const abs = join(root, p);
  if (statSync(abs).isFile()) return [abs];
  return readdirSync(abs).filter((f) => f.endsWith('.swift')).map((f) => join(abs, f));
}

let bad = 0;
const report = (file, i, name, line) => {
  bad++;
  console.log(`${relative(root, file)}:${i + 1}  [${name}]  ${line.trim()}`);
};

for (const file of targets.flatMap(files)) {
  const base = file.split(/[\\/]/).pop();
  const lines = readFileSync(file, 'utf8').split('\n');

  // 介面元件不准用插畫色
  if (!gardenFiles.has(base)) {
    const allowed = gardenStructs[base] ?? [];
    let inArt = false;
    lines.forEach((line, i) => {
      // 頂層宣告換了就重算：是允許的插畫 struct 才放行
      const m = line.match(/^(?:private |fileprivate |final )*(struct|extension|enum|class) (\w+)/);
      if (m) inArt = m[1] === 'struct' && allowed.includes(m[2]);
      if (inArt || line.includes('domy-garden') || line.trim().startsWith('//')) return;
      if (gardenUse.test(code(line))) report(file, i, '介面元件用了插畫色（Garden）', line);
    });
  }

  if (skipFiles.has(base)) continue;
  let inPotato = false;
  lines.forEach((line, i) => {
    if (/struct PotatoView\b/.test(line)) inPotato = true;
    else if (inPotato && /^struct /.test(line)) inPotato = false;
    if (inPotato || line.includes('domy-ignore') || line.trim().startsWith('//')) return;
    for (const r of rules) {
      if (r.re.test(line)) report(file, i, r.name, line);
    }
  });
}

// Theme.swift 的插畫色那一段不准引用介面梅紫
{
  const file = join(root, 'Shuji/App/Theme.swift');
  const lines = readFileSync(file, 'utf8').split('\n');
  const start = lines.findIndex((l) => l.includes('MARK: 插畫色（Garden）開始'));
  const end = lines.findIndex((l) => l.includes('MARK: 插畫色（Garden）結束'));
  if (start < 0 || end < start) {
    bad++;
    console.log(`${relative(root, file)}  [插畫色段落]  找不到「MARK: 插畫色（Garden）開始／結束」，Garden 要包在這兩行中間`);
  } else {
    const plum = /\b(DomyTheme|brand)\b|(?<![\w.])(?:Theme\.)?(accent|onAccent|strong|soft|tint|bright|onBright)\b(?!\s*:)/;
    for (let i = start + 1; i < end; i++) {
      const line = lines[i];
      if (line.trim().startsWith('//') || line.trim().startsWith('///')) continue;
      if (plum.test(code(line))) report(file, i, '插畫色引用了介面梅紫', line);
    }
  }
}

if (bad) {
  console.error(`\n[check-ui-tokens] 有 ${bad} 處要改。改用 Domy 代號，或在那一行加 // domy-ignore: 原因（插畫色用 // domy-garden: 原因）`);
  process.exit(1);
}
console.log('[check-ui-tokens] 畫面程式都用 Domy 代號，插畫色跟介面色沒有混用');
