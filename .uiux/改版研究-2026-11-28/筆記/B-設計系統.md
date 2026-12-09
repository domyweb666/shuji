# B. 設計系統盤點（薯記 iOS）

盤點日期 2026-11-28。對象是 `E:\習慣地瓜\shuji` 目前的分支 `work/ai-guard`（HEAD 8cf2adf，已含 14b2a9f 換 icon）。只讀，沒有動 repo 任何既有檔。畫改版圖照這份數值，第 8 節的 CSS 變數可以直接貼進 HTML。

一句話：整個介面走 Domy Design System 1.1.0 的梅紫（plum），系統字、10 級字、4 的倍數間距、白卡壓淡灰畫布、畫面上只有一個彩色，代號紀律好（檢查器 0 處違規）。要改的地方集中在對比與一致：第三層字、停用字、輸入框邊不到標準；卡片跟畫布只差 1.09:1；冷灰畫布配暖米色中性色；深色模式的表單底跟畫布同為純黑；AccentColor 資產還是原型的系統紫；icon 的粉紅與墨綠跟畫面的梅紫不像同一家；開關句有四種排法。

---

## 0. 來源鏈

| 層 | 位置 | 說明 |
|---|---|---|
| 數值唯一來源 | `E:\domy-design\tokens\tokens.json`（現在 1.6.0，:3） | 中性色、兩種畫布、三個主題、字級、間距、Layout 用途名、圓角、陰影、尺寸、動作 |
| 產生 Swift | `E:\domy-design\scripts\build-swift.mjs` | 字重 400/500/600/700 對 `.regular/.medium/.semibold/.bold`（:14）；陰影 blur ÷ 2 變 SwiftUI radius（:58） |
| app 的複本 | `Shared/DomyTokens.swift:1-7`，版本 1.1.0 | 跟 1.6.0 逐行比（`diff --strip-trailing-cr`），數值全同，只少 `Layout` 十個用途名與 `DomyPage` 外框 |
| app 對應層 | `Shuji/App/Theme.swift` | `brand = DomyTheme.plum`（:38）；短名 `Sp`/`Ty`/`Sz`/`Rd`（:7-10）；動作表 `Feel`（:12-34）；插畫色 `Garden`、烤地瓜色（:69-121） |
| 本地元件 | `Shuji/Design/DomyKit.swift`、`Shuji/Views/Components.swift` | 照 domy-design `src/components`（React Native 版）規格改寫的 SwiftUI 元件，套件本身沒有 Swift 元件（DomyKit.swift:3-4） |
| 設定頁共用 | `E:\VeggieKit`；`Shuji/App/VeggieSetup.swift:20-27` | 設定列、開關列、頁尾、家族頁；顏色與字級由 app 傳入 |
| 守門 | `tools/check-ui-tokens.mjs` | 擋色碼、系統色、字級數字、間距數字、尺寸數字、圓角數字。11-28 跑一次：「畫面程式都用 Domy 代號」，0 處 |
| 歷史 | `.vibe/handoff/archive/2026-11-15-0448.md:1-30` | 11-15 全面改 Domy 梅紫，理由是「跟原本紫色地瓜、紫花最接近」（:27）；當時按住鈕照 Domy 大鈕（外圈 216、鈕 180、bright 底，:30），11-26 換成地瓜 B 之後這組沒再用 |

`Theme.pageTop = 40`（Theme.swift:62）自己註明「1.6.0 的 Layout.pageTop，升複本時換掉」。`Theme.tabBarClearance = 12 + 64 + 16 = 92`（Theme.swift:64）就是 1.6.0 的 `Layout.bottomClear`。

---

## 1. 色票表

### 1-1 中性色（DomyTokens.swift:76-93）

| Theme 名 | Domy 名 | 淺色 | 深色 | 用在哪 |
|---|---|---|---|---|
| `Theme.canvas` | `plum.canvas`＝`Canvas.standard` | `#F5F5F7` | `#000000` | 每頁底：DomyScreen（DomyKit.swift:177）、今天頁（TodayView.swift:101）、RootView 底與安全區那條（RootView.swift:71,81）；表單底（Sheets.swift:34、WeekVineView.swift:48、TalkView.swift:441、AIHubView.swift:129）；VeggieKit 子頁底（VeggieSetup.swift:23）。16 次 |
| `Theme.surface` | `surface` | `#FFFFFF` | `#1C1C1E` | 白卡 Card（Components.swift:13）、分頁列（DomyKit.swift:446）、Toast（Components.swift:362）、HeaderPill（TodayView.swift:356）、田的分段鈕與竹籃圓鈕（FieldView.swift:35,64）、跳過理由格（Sheets.swift:130）、對話卡與選項（TalkView.swift:214,359）、輸入框底（DomyKit.swift:29）、小工具底（ShujiWidget.swift:149）。18 處 |
| `Theme.surfaceMuted` | `surfaceMuted` | `#EFEBE3` | `#2C2C2E` | secondary 按鈕底、停用按鈕底（DomyKit.swift:84,87）、列按下（DomyKit.swift:51）、InfoStrip（DomyKit.swift:366）、量表沒選中（DomyKit.swift:475）、中性小籤（Components.swift:266）、天數鈕（Components.swift:398）、苗的圓底（Components.swift:347）、四問進度未到（WeekView.swift:200）、對答進度軌（TalkView.swift:109）。12 處 |
| `Theme.separator` | `separator` | `#E5E1D8` | `#38383A` | RowSep（Components.swift:35，RowSep 被叫 47 次）、圖表中線與格線（FieldView.swift:381,651） |
| `Theme.fieldBorder` | `fieldBorder` | `#D8D3C8` | `#48484A` | 輸入框平常的邊（DomyKit.swift:21），只此一處 |
| `Theme.fg` | `textPrimary` | `#1D1D1F` | `#F5F5F7` | 主要字，72 處 |
| `Theme.fg2` | `textSecondary` | `#66666D` | `#A1A1A8` | 副標（DomyKit.swift:209）、今天頁日期行（TodayView.swift:109）、開關句的「如果／我就」（TodayView.swift:378）、Foot、Eyebrow、列的值、圖表軸、quiet 按鈕字（DomyKit.swift:89）。38 處 |
| `Theme.fg3` | `textTertiary` | `#A1A1A6` | `#636366` | 列尾箭頭（Components.swift:113、FieldView.swift:564,597）、月曆未來日期的數字（FieldView.swift:260）、VeggieKit 箭頭與頁尾「Made by DOMYWEB」（VeggieSetup.swift:22 傳入，VeggieFooter.swift:35 用）、小工具空圈（ShujiWidget.swift:130） |
| `Theme.disabled` | `textDisabled` | `#8E8E93` | `#7C7C80` | 停用按鈕字（DomyKit.swift:84）、停用列（Components.swift:87,107）、月份箭頭到底（FieldView.swift:105）、送出鈕停用（TalkView.swift:385） |
| `Theme.danger` | `destructive` | `#C4372C` | `#FF6B5E` | 輸入框出錯邊（DomyKit.swift:21）、RowButton danger（Components.swift:91）、VeggieRow 危險列（VeggieSetup.swift:23）、SentenceView.swift:139、Sheets.swift:422 |
| `Theme.dangerSoft` | `destructiveSoft` | `#FBEDEB` | `#3A1E1B` | 只在 DomyButton `.destructive`（DomyKit.swift:90）；全 app 63 個 DomyButton 沒有一個用這個變體 |
| `Theme.shadow` | `shadow` | `#191614` | `#000000` | 陰影色（DomyKit.swift:15），只有分頁列、Toast 有陰影 |

Domy 另有 `Canvas.warm`（`#F7F4EC`／`#14130F`，金棕主題用），薯記沒用。

### 1-2 產品色：梅紫（DomyTheme.plum，DomyTokens.swift:139-149）

規格用途照 `E:\domy-design\src\theme\createTheme.ts:7-15`。

| Theme 名 | 淺色 | 深色 | 規格用途 | 實際用在哪 |
|---|---|---|---|---|
| `Theme.accent` | `#8B5A71` | `#D7A3BB` | 主要按鈕底、開關、選取圖示、進度 | 主按鈕（DomyKit.swift:86）、全域 tint（RootView.swift:40）、量表／天數鈕／小籤選中（DomyKit.swift:475、Components.swift:266,398）、地瓜身體（HoldButton.swift:292、Components.swift:324、HoldButton.swift:139）、長條／點／折線（FieldView.swift:355,390,447,660）、月曆跳過圈（FieldView.swift:313）、輸入框聚焦邊（DomyKit.swift:21）、設定列圖示（VeggieSetup.swift:23）。39 處 |
| `Theme.onAccent` | `#FFFFFF` | `#2A1520` | 壓在 accent 上的字 | 主按鈕字、地瓜上「按住」（HoldButton.swift:298）、地瓜眼睛（HoldButton.swift:147）、送出鈕箭頭（TalkView.swift:385）。10 處 |
| `Theme.strong` | `#74485D` | `#E7C0D1` | 產品色的字、連結 | plain 按鈕（DomyKit.swift:88）、分頁選中（DomyKit.swift:434）、HeaderPill（TodayView.swift:353）、文字連結（TodayView.swift:277）、習慣切換（TodayView.swift:169）、分段選中（FieldView.swift:61）、對話泡泡字（TalkView.swift:165）、按著時的地瓜（HoldButton.swift:292）。19 處 |
| `Theme.soft` | `#F3E6EB` | `#3A2530` | 選中分頁、膠囊底 | 分頁選中（DomyKit.swift:436）、WarnBox（Components.swift:220）、SwitchCard 與 StatGrid 的 1pt 邊（Components.swift:242、DomyKit.swift:335）、月曆今天（FieldView.swift:266）、長條圖常態帶（FieldView.swift:331）、FillBar 軌（FieldView.swift:419）、對話泡泡（TalkView.swift:169）、放手中的地瓜（HoldButton.swift:249）、編號圓（Sheets.swift:292）。18 處 |
| `Theme.tint` | `#FAF4F6` | `#1F161A` | 少數重點區塊淡底 | SwitchCard（Components.swift:241）、StatGrid（DomyKit.swift:334）、付費頁地瓜底（Sheets.swift:456）、AIViews.swift:575。4 處 |
| `Theme.bright` | `#D9A7BD` | `#D9A7BD` | 核心動作大鈕 | 0 處 |
| `Theme.onBright` | `#2A1520` | `#2A1520` | 壓在 bright 上 | 0 處 |

### 1-3 插畫色（Theme.swift:69-121，不算介面代號，檢查器不管）

| 名稱 | 淺色 | 深色 | 用在哪 |
|---|---|---|---|
| `garden.soil` | `#B88A63` | `#5A3D27` | 今天頁的土（VineView.swift:250）、週報土底漸層起點（WeekVineView.swift:115） |
| `garden.soilDeep` | `#94673F` | `#3F2919` | 土往下的漸層終點（VineView.swift:251-253）、週報拉過頭的底（WeekVineView.swift:41） |
| `garden.grain` | `rgba(70,40,15,0.18)` | `rgba(0,0,0,0.28)` | 土粒 2×2 方塊（VineView.swift:254-262） |
| `garden.leaf` | `#4E9F3D` | `#4A9339` | 藤上葉子、月曆葉子（FieldView.swift:298） |
| `garden.leafDark` | `#2F7A2A` | `#2C6A26` | 葉脈 1pt |
| `garden.vine` | `#6B8E3A` | `#5C7C33` | 藤 3.2pt、捲鬚 2pt（VineView.swift:331,341） |
| `garden.root` | `rgba(255,236,214,0.75)` | `rgba(255,226,196,0.45)` | 根 1.6pt、側根 1pt（VineView.swift:286,290） |
| `garden.flower` | `#D9A7BD` | `#D7A3BB` | 回來那節的花、月曆回來標記 |
| `garden.flowerCore` | `#8B5A71` | `#74485D` | 花心 |
| `potatoRing(_:)` | `#FFECD6` | `#FFE2C4` | 地瓜外圈、細根、蒸氣（Theme.swift:109-111，HoldButton.swift:30-32） |
| `bakedRim` | `#FFECD6` | 同 | 剝開的皮內側一圈 |
| `bakedFlesh` | `#F0A23A` | 同 | 烤好的肉 |
| `bakedCore` | `#FFD27A` | 同 | 肉心，「你回來了」寫在這 |
| `bakedLine` | `#C97A1E` @ 60% | 同 | 肉上的紋 3pt（HoldButton.swift:126） |
| `bakedInk` | `#5A2E0E` | 同 | 「你回來了」的字（HoldButton.swift:304） |
| `potatoSkip` | `#74485D` @ 85% | 同（不分淺深） | 跳過那天的地瓜（HoldButton.swift:224），上面字是 `Color.white` |
| 地瓜陰影／高光 | 黑 20%／白 30% 9pt | 同 | HoldButton.swift:101,105,120 |
| `leafDynamic` | `#4E9F3D` | `#4A9339` | 苗的圖示（Components.swift:345）、FillBar（FieldView.swift:204）、對答進度條（TalkView.swift:111） |
| `vineDynamic` | `#6B8E3A` | `#5C7C33` | 0 處 |

### 1-4 代號以外的顏色

- AccentColor 資產（`Shuji/Assets.xcassets/AccentColor.colorset/Contents.json`）：淺 sRGB (0.686, 0.322, 0.871) ＝ `#AF52DE`，深 (0.749, 0.353, 0.949) ＝ `#BF5AF2`，就是 iOS 系統紫。`project.pbxproj:468,503` 用它當全域 accent（`ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME = AccentColor`）。來源是原型：`index.html:19,28`、`docs/習慣-app-03-UX規格.md:159`「主色：系統紫 #AF52DE」。
- App icon（AppIcon.png 1024×1024，無透明）：背景直向漸層 `#0A3A24` 到 `#021008`（墨綠）；地瓜 `#E8689E`，紋與陰影 `#A0305E`；葉 `#8FDB5E`，莖 `#4FA83A`；土丘 `#8A5A36`、土底 `#5E3A20`、土裡莖 `#6E4628`。
- AppLogo（AppLogo.png 192×192 @3x，畫出來 64pt）：同樣的墨綠漸層（`#0A3924` 到 `#021108`），斜放的 `#E8689E` 地瓜，上面一個「卌」記數符號 `#F8EAD2`。只用在設定頁頁尾（SettingsView.swift:39，VeggieFooter 64pt、圓角 14）。icon 跟 logo 兩個圖形不一樣（icon 是土丘＋芽＋地瓜，logo 是斜地瓜＋記數）。
- 啟動畫面：系統自動產生（project.pbxproj:479 `INFOPLIST_KEY_UILaunchScreen_Generation = YES`），底是系統白／黑，跟畫布 `#F5F5F7` 差一點點。
- 表單暗幕：截圖 `E:\習慣地瓜\回來與放手-1125\1-回來-淺色.png` 量到，表單後面的畫布從 `#F5F5F7` 變 `#C4C4C6`，等於蓋了 20% 黑。深色模式畫布本來就是 `#000000`，暗幕看不出來。
- 系統開關：Toggle 只設 `.tint(Theme.accent)`，關閉時的軌道是系統色（淺約 `#E9E9EA`，深約 `#39393D`）。

---

## 2. 字體與字級

### 2-1 字型

- 只有系統字。`DomyTypeStyle.font` 是 `.system(textStyle).weight(weight)`（DomyTokens.swift:107）。英數是 SF Pro（系統依字級切 Text／Display），中文由系統補 PingFang TC。全 repo 找不到 `Font.custom`、`UIAppFonts`、`.ttf`、`.otf`，也沒有用 `.rounded`、`.serif` 設計。
- 等寬字只有兩處：`.system(.footnote, design: .monospaced)`，測試區輸入框（SettingsView.swift:295）與貼 JSON 的框（Sheets.swift:410）。
- 數字多數加 `.monospacedDigit()`（統計、月曆、排隊編號、量表）。
- Dynamic Type：每一級都綁 iOS 文字樣式，跟系統字級縮放。分頁列鎖在 `...DynamicTypeSize.xLarge`（DomyKit.swift:448）。
- 中文行高：`domyType()` 加 `.lineSpacing(lineHeight − size × 1.2)`（DomyTokens.swift:109、DomyKit.swift:10-12）。截圖實量（`回來與放手-1125/1-回來-淺色.png` 第三格，手機框寬 403px，CI 用 iPhone 16 Pro 寬 402pt）：body 兩行行距 26px、開關句兩行 38px，跟代號算的 26、37.6 對得上。

### 2-2 十級字（DomyTokens.swift:63-74）

| 級 | iOS 樣式 | 字級 | 字重 | 行高 | 實加 lineSpacing | 跟 iOS 預設比 | 用在哪（`domyType` 次數） |
|---|---|---|---|---|---|---|---|
| `largeTitle` | `.largeTitle` | 34 | Bold 700 | 41 | 0.2 | 預設 Regular，這裡加粗 | 分頁大標題「田」「設定」（DomyKit.swift:203）、週報「N 片」（WeekVineView.swift:78）。2 |
| `title1` | `.title` | 28 | Bold | 34 | 0.4 | 預設 Regular | 統計數字（DomyKit.swift:340、FieldView.swift:118）、地瓜上「按住」「跳過」（HoldButton.swift:296,226）、「你回來了」標題（TodayView.swift:237）、對話卡大字（TalkView.swift:184,190）。6 |
| `title2` | `.title2` | 22 | Bold | 28 | 1.6 | 預設 Regular | SheetTitle（Sheets.swift:49）、問句卡答案（FieldView.swift:181）、AskCard 問題（WeekView.swift:167）、跳過單標題（Sheets.swift:101）、空狀態圖示（DomyKit.swift:381）。8 |
| `title3` | `.title3` | 20 | Semibold 600 | 25 | 1.0 | 預設 Regular | SectionTitle（Components.swift:133）、分頁列圖示（DomyKit.swift:428）、肉心上「你回來了」（HoldButton.swift:301）、「藤還在，根都還在。」（TodayView.swift:240）。5 |
| `headline` | `.headline` | 17 | Semibold | 22 | 1.6 | 同預設 | regular 按鈕字（DomyKit.swift:117）、空狀態標題（DomyKit.swift:388）、跳過理由格（Sheets.swift:124）、習慣名稱切換（TodayView.swift:156）、對話選項（TalkView.swift:352）。12 |
| `body` | `.body` | 17 | Regular 400 | 26 | 5.6 | 預設行高 22，這裡 26 | 列文字（Components.swift:50）、內文、輸入框（DomyKit.swift:23）。28 |
| `callout` | `.callout` | 16 | Semibold | 21 | 1.8 | 預設 Regular | compact 按鈕（DomyKit.swift:117）、HeaderPill（TodayView.swift:352）、分段鈕（FieldView.swift:59）、文字連結（TodayView.swift:276）、量表數字（DomyKit.swift:470）、天數鈕（Components.swift:393）。8 |
| `subheadline` | `.subheadline` | 15 | Regular | 20 | 2.0 | 同預設 | 副標（DomyKit.swift:208）、今天頁日期行（TodayView.swift:108）、SheetNote（Sheets.swift:61）、InfoStrip、Toast、小籤（Components.swift:261）、問句卡問題（FieldView.swift:178）。19 |
| `footnote` | `.footnote` | 13 | Regular | 18 | 2.4 | 同預設 | Foot（Components.swift:147）、Eyebrow、列的 mini、圖表軸、月曆格（FieldView.swift:229,258）。21 |
| `caption` | `.caption` | 12 | Medium 500 | 16 | 1.6 | 預設 Regular | 分頁列標籤（DomyKit.swift:431，選中改 Semibold）、小工具狀態（ShujiWidget.swift:129-132）。1 |

另有 30 處用 `.font(Ty.x.font)`（不加行距），多半是圖示，文字的有：StatGrid 數字與單位（DomyKit.swift:340）、分頁列標籤（DomyKit.swift:431）、小工具全部。

字重整體比 iOS 預設重一級：largeTitle／title1／title2 Bold，title3 與 callout Semibold，caption Medium。

### 2-3 特例

- 今天頁開關句 `Sentence`（TodayView.swift:364-380）：用 `.font(.system(style.textStyle))`，不帶代號字重；「如果」「我就」是 fg2 原字重，觸發句、最小一步與標點 `.bold()` 的 fg；逗號後硬換行；`.lineSpacing(Sp.s1)` 固定 4。字級照字數：觸發句＋最小一步 24 字內 title1 28（原字重 Regular）、25 到 48 字 title3 20（Regular）、超過 48 字 headline 17（原字重就是 Semibold）。
- 「按住」加 `.tracking(2)`（HoldButton.swift:297）。
- DomyButton 一行放不下時 `.minimumScaleFactor(0.7)`（DomyKit.swift:119）；文字按鈕（plain、quiet）可以換行（DomyKit.swift:106-114）。
- 對答首頁的大輸入框把 body 換成 title3 Regular（OnboardingView.swift:214）。

---

## 3. 間距、圓角、陰影、邊框、尺寸

### 3-1 間距 Space（DomyTokens.swift:9-18）

| 代號 | 值 | 次數 |
|---|---|---|
| `Sp.s1` | 4 | 47 |
| `Sp.s2` | 8 | 67 |
| `Sp.s3` | 12 | 66 |
| `Sp.s4` | 16 | 46 |
| `Sp.s5` | 20 | 17 |
| `Sp.s6` | 24 | 16 |
| `Sp.s8` | 32 | 11 |
| `Sp.s12` | 48 | 2 |

`spacing:` 的實際分布：8 有 42 次、12 有 37 次、4 有 16 次、0 有 11 次、2 有 9 次、16 有 8 次、20 有 7 次、24 有 2 次。

1.6.0 才有的 Layout 用途名（tokens.json:69-81，app 複本沒有，值照抄可用）：`pageTop` 40、`screenMargin` 20、`section` 24、`group` 12、`item` 8、`tight` 4、`cardPad` 16、`rowPadV` 12、`footerTop` 48、`bottomClear` 92。

### 3-2 每種頁面實際的留白

| 外框 | 檔:行 | 數值 |
|---|---|---|
| `DomyScreen`（分頁頁、推進去的頁） | DomyKit.swift:162-178 | 左右 20；有標題時上 40、沒標題時上 8（:171）；區塊之間 24（:164）；底部 `domyBottomInset`，預設 32（:134），三個分頁由 RootView 設成 92＋手勢條安全區（RootView.swift:122）；內容最寬 560（Theme.swift:66） |
| `DomyHeader` | DomyKit.swift:199-218 | 大標題與副標距 4；右邊放東西時底對齊、間距 12 |
| `DomySection` | DomyKit.swift:235-241 | 區塊標題、卡、卡下說明之間 8；標題左右 4，說明左右 16 |
| `SheetFrame`（底部表單） | Sheets.swift:16-41 | 左右 20、上 24、下 32（整頁時 16）；區塊之間 16（比頁面的 24 緊）；圓角 24；拖拉條顯示；高度 medium/large 或照內容 |
| 今天頁 | TodayView.swift:82-102、291-305 | 上 40、左右 20；切換選單與日期行距 8，日期行與字區距 20；日期行最小高 44；土面以上 60，地瓜位子 264×196，根的空間 36 到 76，底部讓出分頁列 |
| 對答頁 | TalkView.swift:27-46 | 左右 20、底 24；上方進度條高 6 |

### 3-3 圓角 Radius（DomyTokens.swift:20-27，全部 `.continuous`）

| 代號 | 值 | 用在哪 |
|---|---|---|
| `Rd.sm` | 8 | 長條、常態帶（FieldView.swift:330,354,377） |
| `Rd.md` | 12 | 輸入框（DomyKit.swift:20）、InfoStrip（DomyKit.swift:366）、WarnBox（Components.swift:220）、月曆今天（FieldView.swift:266） |
| `Rd.lg` | 16 | 0 處 |
| `Rd.xl` | 20 | Card（Components.swift:10）、SwitchCard（:231）、StatGrid（DomyKit.swift:323）、跳過理由格（Sheets.swift:121）、付費頁地瓜底（Sheets.swift:456）、週報發現卡（WeekVineView.swift:149）、AIViews.swift:575 |
| `Rd.xxl` | 24 | 表單圓角（Sheets.swift:33、WeekVineView.swift:47、AIHubView.swift:128）、試兩週卡（WeekView.swift:299）、週報改法卡（WeekVineView.swift:188）、對話泡泡／卡／選項（TalkView.swift:169,214,346） |
| `Rd.pill` | 999 | 0 處，膠囊底一律寫 `in: Capsule()`（13 處），圓底寫 `in: Circle()`（9 處） |

VeggieKit：家族頁卡片圓角 12 且不是 continuous（VeggiePages.swift:113），頁尾 logo 圓角 14（VeggieFooter.swift:13）。

### 3-4 陰影 Elevation（DomyTokens.swift:57-60）

| 代號 | SwiftUI | CSS 等值 | 用在哪 |
|---|---|---|---|
| `level1` | y 4、radius 9、不透明度 0.06 | `0 4px 18px` | 0 處 |
| `level2` | y 8、radius 12、不透明度 0.10 | `0 8px 24px` | 分頁列（DomyKit.swift:447）、Toast（Components.swift:363） |

陰影色淺 `#191614`、深 `#000000`。卡片、按鈕、表單內的格子都沒有陰影，層次只靠白卡壓灰畫布。

### 3-5 邊框與線

| 東西 | 值 | 檔:行 |
|---|---|---|
| 列分隔線 RowSep | 1pt `separator`，左右各縮 16 | Components.swift:32-39 |
| StatGrid、SwitchCard 外框 | 1pt `soft` | DomyKit.swift:335、Components.swift:242 |
| 輸入框 | 平常 1pt `fieldBorder`；聚焦 1.5pt `accent`；出錯 1.5pt `danger` | DomyKit.swift:19-31 |
| 地瓜外圈 | 底圈 3pt `potatoRing` 45%；進度 6pt 圓頭 | HoldButton.swift:29-32 |
| 折線圖 | 線 3pt 圓頭；格線 1pt `separator`；最後一點白底 3pt 外框半徑 6，其他點半徑 3 | FieldView.swift:647-672 |
| 月曆跳過標記 | 2pt `accent` 圓 | FieldView.swift:313 |

### 3-6 尺寸 Size（DomyTokens.swift:29-48）

| 代號 | 值 | 次數／用途 |
|---|---|---|
| `touch` | 44 | 18 處：點擊下限、HeaderPill、分段鈕、月份箭頭、PotatoBadge |
| `button` | 52 | DomyButton regular、分享鈕 |
| `buttonCompact` | 36 | DomyButton compact、量表與天數鈕的可見高度 |
| `iconButton` | 44 | 竹籃圓鈕、今天頁日期行最小高 |
| `row` | 52 | 列最小高（11 處，VeggieKit 也吃這個） |
| `field` | 48 | 輸入框最小高 |
| `screenMargin` | 20 | 左右邊距 |
| `tabBar`／`tabBarWidth`／`tabBarBottom` | 64／300／12 | 懸浮分頁列 |
| `pickerHeight` | 34 | 小籤、DomyPickerRow |
| `emptyIcon` | 64 | 空狀態圖示圓 |
| `hairline` | 1 | 線 |
| `heroRingWidth` | 3 | 地瓜外圈、折線 |
| `heroButton`／`heroRing`／`switchWidth`／`switchHeight` | 180／216／51／31 | 0 處 |

插畫尺寸（`domy-ignore`）：地瓜身體 222×89、外圈 252×136、位子 264×196、畫布 264×260（HoldButton.swift:19-23）；小地瓜（PotatoView）與有臉地瓜（TalkPotato）的寬有 32、44、96、108、120、140、150、180 八種；圖表高 120／56／110（FieldView.swift:323,366,674）。

---

## 4. 動作與觸覺

### 4-1 Feel 動作表（Theme.swift:12-34）

| 代號 | 值 | SwiftUI 預設參數 | 用在哪 |
|---|---|---|---|
| `Feel.press` | `.snappy` | 彈簧，感知時長 0.5 秒，bounce 約 0.15 | 按下縮放（DomyKit.swift:43）、列按下變灰（:52）、地瓜按住（HoldButton.swift:314） |
| `Feel.change` | `.snappy` | 同上 | 數字換值、清單增刪、分段切換、月份翻頁（FieldView.swift:56,101,499,522；Sheets.swift:161,188；AIHubView.swift:27,51,68；WeekVineView.swift:268,274） |
| `Feel.transition` | `.smooth` | 彈簧，0.5 秒，不回彈 | 換分頁（DomyKit.swift:424）、左右滑換頁（RootView.swift:119）、Toast 進出（RootView.swift:42）、首次設定換主畫面（RootView.swift:43）、今天狀態換場（TodayView.swift:89,300）、四問換題（WeekView.swift:210,249） |
| `Feel.open` | `.bouncy` | 彈簧，0.5 秒，bounce 約 0.3 | 只有地瓜烤好剝開（HoldButton.swift:312） |

Domy 的 `Motion` 代號在 Swift 版只用到兩個：`pressScale` 0.97、`pressedOpacity` 0.6。`pressDuration` 0.12 秒、`transition` 0.25 秒只有 React Native 版在用，Swift 版改用彈簧。

### 4-2 其他時間值

| 東西 | 值 | 檔:行 |
|---|---|---|
| 按住記一節 | 1.5 秒，手指可移動 40pt 內 | HoldButton.swift:282,317 |
| 沒按滿放開，外圈縮回 | 0.25 秒，線性 | HoldButton.swift:283,349-352 |
| 按住時脹大 | 最大 1.08 倍，跟進度線性 | HoldButton.swift:285,311 |
| 回來那節開花 | 記好後 0.8 秒才開花＋bloom 震動＋ping 聲 | TodayView.swift:331-336 |
| 打開 app 自動跳問題 | 進前景 0.8 秒後 | RootView.swift:49 |
| 四問點完換下一題 | 0.3 秒 | WeekView.swift:246 |
| 藤動畫 | 平常 30fps，記一節後全速 3.5 秒 | VineView.swift:28-30 |
| 數字換值 | `.contentTransition(.numericText())` | DomyKit.swift:211,345；TodayView.swift:110；FieldView.swift:121,494 |
| Toast | 從下面滑入＋淡入 | RootView.swift:37 |
| 唯一沒走 Feel 的 | `withAnimation { scrollTo }` 用系統預設 | SentenceView.swift:68 |

### 4-3 減少動態

DomyPressStyle 改成變淡 0.6、不縮放（DomyKit.swift:36-43）；地瓜不脹大、剝開不彈（HoldButton.swift:311-312）；藤直接畫好（VineView.swift:73-74）。

### 4-4 觸覺（Shuji/App/Haptics.swift）

全部先看 `VeggieHaptics.isEnabled`（UserDefaults `haptics`，預設開，設定頁有開關 SettingsView.swift:182）。

| 名稱 | 產生器 | 時機 | 呼叫處 |
|---|---|---|---|
| `select` | UISelectionFeedbackGenerator | 換分頁、選分數、點理由、選項 | DomyKit.swift:423,466；Components.swift:389；FieldView.swift:55；TodayView.swift:129；Sheets.swift:78,225；BackSheet.swift:56,70；TalkView.swift:348；WeekVineView.swift:266；QRScanner.swift:119 |
| `remove` | Impact `.light` | 移除、復原、清除 | TodayView.swift:191；FieldView.swift:498；Sheets.swift:160,252；SettingsView.swift:60；AIHubView.swift:26 |
| `press` | Impact `.light`＋先準備 rigid | 手指按上地瓜 | HoldButton.swift:327 |
| `thunk` | Impact `.rigid` 強度 1.0 | 按滿 1.5 秒記一節 | TodayView.swift:329 |
| `bloom` | Notification `.success` | 回來那節開花、挖地瓜、種下去、連上電腦 | TodayView.swift:333；WeekView.swift:92；OnboardingView.swift:191；TalkView.swift:510；AIHubView.swift:109 |
| `error` | Notification `.error` | 讀不出來、AI 沒回來 | AIViews.swift:99,103；TalkModel.swift:332；Sheets.swift:431；AIHubView.swift:112 |

一般按鈕不震（Haptics.swift:11）。Domy 的 React Native 版 primary 按鈕會震 selection（`E:\domy-design\src\components\DomyButton.tsx:20,54`），Swift 版刻意拿掉。

### 4-5 聲音（Shuji/App/Sound.swift）

ambient 類別，跟靜音鍵走、不打斷音樂（:6,116）。thunk：三角波 150Hz 0.22 秒音量 0.5，疊 300Hz 0.12 秒 0.18（:98-99）。ping：880Hz 0.5 秒 0.16，疊 1320Hz 0.4 秒 0.08、晚 0.07 秒（:104-105）。

---

## 5. 元件清單

### 5-1 外框與導覽

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| 懸浮分頁列 `DomyTabBar` | DomyKit.swift:408-451；放置 RootView.swift:90-96 | 白膠囊 300×64，內距 6，三格間距 4（每格約 93×52 膠囊）；圖示 title3 20pt 放在 24 高的框，標籤 caption 12，兩者距 2；選中：soft 底、strong 字、圖示換 `.fill`、標籤 Semibold；沒選中：fg 字、Medium；陰影 level2；離安全區底 12；三格是 田 `chart.bar`、今天 `sun.max`、設定 `gearshape`（RootView.swift:16-20）；換格震 select、`Feel.transition` |
| 三頁左右滑 | RootView.swift:101-125 | 水平 ScrollView paging，開 app 停中間「今天」；內容鋪到螢幕最底 |
| 推進去的子頁 | RootView.swift:27-31 | 系統導覽列、inline 標題，返回鍵吃 `.tint(Theme.accent)` |
| 大標題 `DomyHeader` | DomyKit.swift:188-219 | largeTitle 34 Bold fg＋副標 subheadline fg2（距 4），副標換值用 numericText 動畫 |

### 5-2 卡片與區塊

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| 白卡 `Card` | Components.swift:6-16 | surface、圓角 20、裁切，無邊無影 |
| `CardBody` | Components.swift:19-29 | 內距 16，內部間距預設 8 |
| 分組 `DomySection` | DomyKit.swift:230-242 | SectionTitle（title3 20 Semibold fg，左右 4）＋Card＋Foot（footnote 13 fg2，左右 16），間距 8。設定頁四張卡都不放標題（SettingsView.swift:5） |
| `SwitchCard`（開關句卡） | Components.swift:225-246 | tint 底、1pt soft 邊、圓角 20、內距 20；title2 22 Regular，觸發句與最小一步 Bold，全部 fg，不換行；`dim` 時 0.6 |
| `DomyStatGrid` | DomyKit.swift:315-353 | tint 底、1pt soft 邊、圓角 20、內距 20；兩欄，欄距 8、排距 16；數字 title1 28 Bold＋單位 headline 17，fg，等寬數字；標籤 subheadline fg2 |
| `DomyInfoStrip` | DomyKit.swift:356-369 | surfaceMuted 底、圓角 12、上下 8 左右 16；subheadline fg2 置中；撐滿寬 |
| `WarnBox` | Components.swift:203-222 | soft 底、圓角 12、上下 12 左右 16；`exclamationmark.circle` subheadline Semibold strong；內文 subheadline fg，間距 8 |
| `DomyEmptyState` | DomyKit.swift:372-403 | 64 圓 soft 底、accent 圖示（title2 字級）；標題 headline fg；說明 subheadline fg2；間距 12；上下左右 24 |
| 田：數字卡 | FieldView.swift:114-130 | 三張並排距 12；Card 內距 16；數字 title1 等寬 fg、標籤 footnote fg2，距 2 |
| 田：問句卡 | FieldView.swift:173-192 | Card 內距 20、間距 16；問題 subheadline fg2、答案 title2 fg（距 4）、下面一張圖 |
| 田：資料太少卡 | FieldView.swift:194-212 | Card 左右 20 上下 32；有臉地瓜 120；title3 置中；8pt 高綠色進度條 |
| 試兩週結果卡 | WeekView.swift:261-299 | surface、圓角 24、內距 20 |
| 週報卡 | WeekVineView.swift:146-149、186-188 | 發現卡：surface 圓角 20、左右 20 上下 16；改法卡：surface 圓角 24、內距 24 |
| 對答：泡泡 | TalkView.swift:162-171 | soft 底、圓角 24、左右 16 上下 12；body strong；靠右，左邊讓 48 |
| 對答：卡 | TalkView.swift:210-215 | surface 底、圓角 24、內距 24；小字 body fg2、大字 title1 fg，間距 8 |

### 5-3 列

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| `RowSep` | Components.swift:32-39 | 1pt separator，從卡片邊左右各縮 16；設定頁剛好對齊圖示左緣，文字起點在 52（16＋圖示欄 24＋間距 12） |
| `RowLabel` | Components.swift:41-73 | 左 body fg（下面可加 footnote fg2 mini，距 2）；右值 body fg2 等寬；左右 16 上下 12；最小高 52 |
| `RowButton` | Components.swift:76-125 | 同 RowLabel 排法；tone：normal fg／action strong Semibold／danger；尾巴 `chevron.right` footnote Semibold fg3；按下整列 surfaceMuted（DomyKit.swift:48-54） |
| `DomyToggleRow` | DomyKit.swift:245-268 | body fg＋mini footnote fg2；開關 tint accent；左右 16 上下 8；最小高 52；停用 0.6 |
| 設定列 `VeggieRow` | `E:\VeggieKit\Sources\VeggieKit\VeggieRow.swift:34-54` | SF Symbol 圖示 body 字級、accent（危險列 danger）、圖示欄 24 寬並跟字級放大；間距 12；名稱 body fg；右值 body fg2；尾巴 `chevron.right`（app 內下一頁）或 `arrow.up.right`（跳出 app），footnote Semibold fg3；最小高 52。薯記外面再包左右 16（SettingsView.swift:71-73） |
| `VeggieToggleRow` | VeggieRow.swift:76-104 | 圖示＋Toggle，tint accent，最小高 52 |
| 排隊列、跳過理由列 | FieldView.swift:488-506；Sheets.swift:154-170 | 左 16 右 8、最小高 52；右邊 quiet compact「移除」 |
| 竹籃列 | FieldView.swift:553-572 | PotatoBadge 44＋body fg／footnote fg2＋箭頭；左右 16 上下 12；最小高 52 |

### 5-4 按鈕

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| `DomyButton` primary | DomyKit.swift:60-129 | accent 底、onAccent 字；膠囊；regular 高 52、左右 24、headline 17 Semibold；compact 高 36、左右 16、callout 16 Semibold；可點高至少 44；regular 預設撐滿寬 |
| secondary | 同上 | surfaceMuted 底、fg 字（14 處） |
| plain | 同上 | 純文字 strong Semibold，callout（compact 用 subheadline），左右 8，最小高 44，可換行（12 處） |
| quiet | 同上 | 純文字 fg2 Regular，其餘同 plain（9 處） |
| destructive | 同上 | dangerSoft 底、danger 字（0 處） |
| 停用 | DomyKit.swift:84 | 有底的變 surfaceMuted 底、disabled 字；文字按鈕只換字色 |
| 按下 `DomyPressStyle` | DomyKit.swift:35-45 | 縮 0.97；減少動態時改成 0.6 不透明；`Feel.press` |
| `HeaderPill`（跳過／復原） | TodayView.swift:345-361 | surface 膠囊高 44、左右 16；callout strong |
| 田的分段鈕（月曆／分析） | FieldView.swift:52-69 | 膠囊高 44、左右 16、間距 8；選中 soft 底 strong Semibold，沒選 surface 底 fg Regular |
| 竹籃圓鈕 | FieldView.swift:30-39 | 44 圓 surface 底；`basket` headline 字級 fg |
| 月份箭頭 | FieldView.swift:99-112 | 44×44；headline 字級；strong，到底變 disabled |
| 文字連結 | TodayView.swift:273-286 | callout strong，靠左可換行，最小高 44，上下 −12 抵掉多出來的點擊高 |
| 跳過理由格 | Sheets.swift:120-134 | 兩欄距 12；surface、圓角 20、最小高 64；headline fg 一行，放不下縮到 0.7 |
| 對答選項 | TalkView.swift:345-362 | 圓角 24、最小高 60、左右 20 上下 12；headline；主選項 accent／onAccent，其他 surface／fg |
| 對答輸入列 | TalkView.swift:365-390 | 輸入框 surface 膠囊、最小高 56、左右 20、body；送出鈕 56 圓，`arrow.up` title3，能送 accent／onAccent，不能送 surfaceMuted／disabled |
| 分享備份鈕（手刻） | Sheets.swift:366-373 | 跟 primary 一樣：accent 膠囊高 52、headline onAccent（ShareLink 要自己的 label） |

### 5-5 選擇器與輸入

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| 量表 `ScalePicker` 1 到 7 | DomyKit.swift:456-487 | 七顆等寬膠囊、間距 4；可見高 36、可點高 44；callout 等寬數字；選中 accent／onAccent，其他 surfaceMuted／fg；點了震 select |
| 天數 `DayCountPicker` 0 到 14＋記不清楚 | Components.swift:371-405 | 會換行，間距 8；每顆最窄 44、可見高 36、可點高 44、左右 12；配色同量表 |
| 小籤 `ChipFlow` | Components.swift:249-274 | 會換行，間距 8；最小高 34、左右 12；subheadline；三種：選中 accent／onAccent Semibold、產品色候選 soft／strong Semibold、一般 surfaceMuted／fg Regular；點了不震 |
| 習慣切換選單 | TodayView.swift:122-174 | 系統 Menu；標籤 headline strong＋`chevron.down` caption Semibold，距 4；還有別的沒記時加 8pt accent 圓點（:165） |
| 四問進度 | WeekView.swift:197-205 | 四段膠囊高 4、間距 8；到了 accent，沒到 surfaceMuted |
| 對答進度 | TalkView.swift:106-115 | 一條膠囊高 6；軌 surfaceMuted，填 leafDynamic 綠 |
| 輸入框 `domyField` | DomyKit.swift:19-31 | surface 底、圓角 12、左右 16 上下 12、最小高 48；body fg；邊 1pt fieldBorder，聚焦 1.5pt accent，出錯 1.5pt danger；游標 accent |
| 時間選擇 | SettingsView.swift:120-131 | 系統 DatePicker compact，tint accent |

### 5-6 標記、徽章、回饋

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| `ToastView` | Components.swift:352-367；放置 RootView.swift:33-39 | surface 膠囊、左右 20 上下 12、subheadline fg 置中、陰影 level2、離邊 20；在分頁列上方（底 92）或 32 |
| `PotatoBadge` | Components.swift:332-338 | 44 圓 soft 底，中間 32 寬的小地瓜 |
| `SproutBadge` | Components.swift:341-350 | 44 圓 surfaceMuted 底，`leaf` callout 字級、leafDynamic 綠 |
| 編號圓（小撇步） | Sheets.swift:288-292 | 24 圓 soft 底、callout strong |
| 功能圖示圓（付費頁） | AIViews.swift:603-607 | 32 圓 soft 底、callout 字級 strong |
| 月曆格 `MonthGrid`＋`LeafMark` | FieldView.swift:218-318 | 七欄；星期 footnote fg2；格最小高 44、上下 4；日期 footnote 等寬（未來 fg3）；24×24 標記：記了＝綠葉、回來＝綠葉＋梅紫花、跳過＝2pt accent 圈；今天 soft 底圓角 12；排距 8 |
| 系統對話框 | SettingsView.swift:51,58；TodayView.swift:54；Sheets.swift:504 | `.alert`／`.confirmationDialog` 原生樣式 |

### 5-7 圖表

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| 每週長條 `WeekBarsView` | FieldView.swift:321-361 | 高 120（滿格 7 天）；長條圓角 8、間距 8；這週 accent、前幾週 accent 40%；後面 soft 常態帶；0 天畫 1pt；軸字 footnote fg2 |
| 平日／週末 `RatioBar` | FieldView.swift:432-452 | 名稱與「N 天做了 M 天」subheadline fg；下面 FillBar 高 12 |
| `FillBar` | FieldView.swift:411-429 | 膠囊，軌 soft，填色由呼叫端給（accent 或 leafDynamic） |
| 時段點 `TimeDots` | FieldView.swift:364-408 | 高 56；點半徑 4、accent 60%；常用兩小時 soft 帶圓角 8；中線 1pt separator |
| 四問折線 `ChartView` | FieldView.swift:612-676 | 高 110；線 3pt accent；1 與 7 兩條格線；點半徑 3，最後一點半徑 6 白底 accent 框 |

### 5-8 插畫元件（主角）

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| 按住鈕 `HoldButton`／`PotatoBody` | HoldButton.swift:6-46、263-377 | 位子 264×196；地瓜身體 accent（按著變 strong）；外圈橢圓 252×136：底圈 potatoRing 45% 3pt、進度 potatoRing 6pt 圓頭；身體下緣黑 20% 陰影、白 30% 9pt 高光；「按住」title1 字距 2 onAccent；按住 1.5 秒；記好後縱切攤開（皮、肉、肉心、紋、三條蒸氣），回來那天肉心寫「你回來了」title3 bakedInk |
| 跳過的地瓜 `PotatoSkip` | HoldButton.swift:219-240 | 身體 `#74485D` 85%；「跳過」title1＋理由 callout，白字 |
| 放手中 `PotatoSeal` | HoldButton.swift:243-259 | 身體 soft；`hourglass` title2＋「放手中」headline，strong |
| 有臉地瓜 `PotatoFace`／`TalkPotato` | HoldButton.swift:133-160；TalkView.swift:539 | accent 身體、onAccent 兩點眼睛；想的時候換三點 |
| 小地瓜 `PotatoView` | Components.swift:319-329 | 寬 w、高 0.9w，不剝開 |
| 藤 `VineView` | VineView.swift | 土 soil 往下漸層到 soilDeep、土粒、葉距 48、根、花、花瓣粒子；Canvas＋TimelineView |

### 5-9 設定頁共用（VeggieKit）

| 元件 | 檔:行 | 長相與數值 |
|---|---|---|
| 頁尾 `VeggieFooter` | `E:\VeggieKit\Sources\VeggieKit\VeggieFooter.swift:22-82` | AppLogo 64、圓角 14；版本 subheadline fg2；「Made by DOMYWEB」footnote fg3；網站 `globe`（系統 `.title2`）、FB、IG 圖示 26×26 fg2，各佔 52×52，間距 16；整塊上下 24、間距 12／4；長按版本號複製版本資訊 |
| 家族頁 `VeggieFamilyView` | VeggiePages.swift:89-140 | 卡片圓角 12（非 continuous）、外距 16；系統 `Divider()`；名稱 headline、介紹 subheadline fg2、「取得」body accent |
| 間距 `VeggieSpace` | VeggieStyle.swift:51-58 | small 4、medium 12、large 16、footer 24、icon 24 |

### 5-10 小工具（ShujiWidget/ShujiWidget.swift）

底是 surface（:148-150）。中、小尺寸：標籤「我的習慣」caption strong；開關句小尺寸 subheadline 最多 4 行、中尺寸 title3 Regular 最多 3 行，觸發句與最小一步 Bold，textPrimary；底下狀態列：記好了 `checkmark.circle.fill` accent＋caption Semibold strong，沒記 `circle` fg3＋caption Regular fg2（:111-137）。鎖定畫面長方形：開關句 headline 2 行＋狀態 caption `.secondary`（:99-108）。

---

## 6. 寫死的數值與代號漂移

1. AccentColor 資產還是原型的系統紫。`AccentColor.colorset/Contents.json` 是 `#AF52DE`／`#BF5AF2`，`project.pbxproj:468,503` 設成全域 accent；畫面用 `.tint(Theme.accent)` 蓋掉（RootView.swift:40、Sheets.swift:35 等 12 處），但 `.alert`／`.confirmationDialog`（SettingsView.swift:51,58；TodayView.swift:54；Sheets.swift:504）、分享表、寄信畫面是系統畫的，可能吃到系統紫（待模擬器截圖確認）。`#AF52DE` 對白 4.13:1。
2. 品牌色三種紫粉並存：icon 地瓜 `#E8689E`（色相 335、飽和 74%）、畫面梅紫 `#8B5A71`（色相 332、飽和 21%）、AccentColor `#AF52DE`（色相 280）。icon 的墨綠底 `#0A3A24`→`#021008`、亮綠葉 `#8FDB5E` 在 app 裡完全沒出現（app 的葉 `#4E9F3D`、土 `#B88A63`）。icon 與 logo 又是兩個不同圖形。
3. 開關句（app 的主角）有四種排法：
   - 今天頁 `Sentence`（TodayView.swift:364-380）：依字數 28／20／17，「如果／我就」fg2、內容 Bold fg，逗號後換行，行距固定 4。
   - `SwitchCard`（Components.swift:225-246）：22 Regular＋Bold，全部 fg，不換行，tint 卡＋soft 邊。
   - 久沒來的「你回來了」狀態（TodayView.swift:249-252）：一整句 headline 17 Semibold fg，沒有粗細分段。
   - 小工具（ShujiWidget.swift:116-117）：15 或 20 Regular＋Bold，全部 textPrimary。
4. 卡片圓角混用 20 與 24：Card 20（Components.swift:10），試兩週卡 24（WeekView.swift:299）、週報改法卡 24（WeekVineView.swift:188）、對答卡 24（TalkView.swift:214）；同一個週報頁就有 20（WeekVineView.swift:149）跟 24 兩種。VeggieKit 家族頁 12 且不是 continuous（VeggiePages.swift:113）。
5. 卡片內距四種：16（CardBody Components.swift:26-27、FieldView.swift:89,127）、20（問句卡 FieldView.swift:190、StatGrid DomyKit.swift:332、SwitchCard Components.swift:240、WeekView.swift:298）、24（WeekVineView.swift:187、TalkView.swift:212）、左右 20 上下 16（WeekVineView.swift:147-148）。
6. 「可以點的大塊」有六種長相：DomyButton 膠囊 52／36、HeaderPill 與分段膠囊 44、小籤膠囊 34、跳過理由格圓角 20 高 64（Sheets.swift:121,129）、對答選項圓角 24 高 60（TalkView.swift:30,346）、對答輸入膠囊 56（TalkView.swift:31）。
7. 進度條兩種顏色：四問與每週長條、平日週末用 accent（WeekView.swift:200、FieldView.swift:447），對答進度與資料太少卡用 leafDynamic 綠（TalkView.swift:111、FieldView.swift:204）。
8. 透明度寫死、沒有代號：`Theme.accent.opacity(0.4)`（FieldView.swift:355）、`.opacity(0.6)`（FieldView.swift:390）、外圈 `.opacity(0.45)`（HoldButton.swift:30）、細根與鬚 `.opacity(0.85／0.75)`（HoldButton.swift:99,107）、黑 20%／白 30%（HoldButton.swift:101,105,120）、週報進度軌白 30%（WeekVineView.swift:487）。
9. `Color.white` 直接用：跳過地瓜的字（HoldButton.swift:234）、週報土上的字（WeekVineView.swift:211）。檢查器的「系統色」規則只列 purple／blue／red／green／orange／gray／secondary／primary（check-ui-tokens.mjs:16），white／black 抓不到。
10. 插畫色抄了產品色的值：`flower #D9A7BD`＝plum.bright、`flowerCore #8B5A71`＝accent 淺、深色 `flower #D7A3BB`＝accent 深、`flowerCore #74485D`＝strong 淺、`potatoSkip #74485D`＝strong 淺且淺深共用（Theme.swift:86,94,106）。換產品色時這些不會跟著換。
11. 不在 4 的階梯上的組合值：2（`Sp.s1 / 2` 共 9 處，例 DomyKit.swift:253,339,426）、3（FieldView.swift:664）、6（`Sp.s1 + Sp.s1 / 2`：分頁列內距 DomyKit.swift:444、Chip Components.swift:165、對答進度高 TalkView.swift:29）、1.5（邊框 DomyKit.swift:30、Components.swift:189）、56／60／64（TalkView.swift:30-31、Sheets.swift:129）。
12. 字重繞過代號：`Sentence` 與 `SwitchCard` 用 `.font(.system(textStyle))`（TodayView.swift:372、Components.swift:234），title1／title2 變回 Regular，行距也不是代號的值（TodayView.swift:373 固定 4）。
13. 套件版本落後：app 複本 1.1.0，套件 1.6.0。缺 `Layout` 用途名，於是 `Theme.pageTop` 寫死 40（Theme.swift:62）；本地 `DomyScreen` 跟 1.6.0 的 `DomyPage` 有兩點不同：副標用 subheadline（DomyKit.swift:208，DomyPage 用 body），沒標題時上方只留 8（DomyKit.swift:171）。
14. 跟套件元件規格不同：空狀態標題 headline（DomyKit.swift:388），套件是 title3（DomyEmptyState.tsx:37）；空狀態上下 24（DomyKit.swift:400），套件 32（DomyEmptyState.tsx:22）；Swift 版沒有「下一步」按鈕。InfoStrip 撐滿寬（DomyKit.swift:367），套件是置中包住字（DomyStat.tsx:55）。
15. 大鈕規格沒在用：`bright`／`onBright`、`heroButton 180`／`heroRing 216` 都是 0 處；地瓜 B 用 accent 身體＋onAccent 字，Domy 大鈕規格是待機 bright 底（DomyHeroButton.tsx:9-10）。
16. 沒人用的元件與代號：`DomyPickerRow`（DomyKit.swift:271）、`Chip`（Components.swift:155）、`SignalDot`（Components.swift:184）、`Theme.vineDynamic`（Theme.swift:116）、`Rd.lg`、`Rd.pill`、`Elevation.level1`、`Canvas.*`、`Motion.pressDuration`、`Motion.transition`、DomyButton `.destructive`。
17. VeggieKit 跟 Domy 的差：分隔線用系統 `Divider()`（VeggiePages.swift:42,102），不是 `Theme.separator`；頁尾網站圖示用系統 `.font(.title2)`（VeggieFooter.swift:66）；子頁外距 16（VeggiePages.swift:54,114），Domy 頁面是 20。
18. 觸覺跟動作表對不上：Feel 表寫「切換選項 → Haptic.select」（Theme.swift:18），量表、天數鈕有震，`ChipFlow` 點選不震（Components.swift:259）。
19. 檢查器範圍：`check-ui-tokens.mjs:11` 的 AI 資料夾只看 AIViews.swift、TalkView.swift，AIHubView.swift、QRScanner.swift 不在名單（我手動用同一套規則掃過，目前也是 0 處）；透明度、線寬、動畫曲線不在規則裡。`domy-ignore` 共 27 處，多半是插畫尺寸與圖表高，每處都寫了理由。

---

## 7. 優點與不足

### 7-1 對比實算（WCAG 2.x 相對亮度，`E:\domy-design\src\theme\contrast.ts` 同一套公式；半透明先跟底色合成）

| 組合 | 淺色 | 深色 | 標準 | 用在哪 |
|---|---|---|---|---|
| fg／canvas | 15.46 | 19.29 | 4.5 | 頁面主要字 |
| fg／surface | 16.83 | 15.63 | 4.5 | 卡片主要字 |
| fg2／canvas | 5.23 | 8.18 | 4.5 | 今天頁日期、開關句「如果／我就」、副標 |
| fg2／surface | 5.70 | 6.63 | 4.5 | Foot、列的值、問句 |
| fg2／surfaceMuted | 4.79 | 5.43 | 4.5 | InfoStrip |
| fg3／surface | 2.57 不及格 | 2.84 不及格 | 4.5 | 月曆未來日期數字、列尾箭頭 |
| fg3／canvas | 2.36 不及格 | 3.51 不及格 | 4.5 | 頁尾「Made by DOMYWEB」 |
| disabled／surfaceMuted | 2.74 不及格 | 3.35 不及格 | 4.5 | 停用按鈕上的字 |
| disabled／surface | 3.26 | 4.09 | 4.5 | 停用列 |
| onAccent／accent | 5.53 | 8.03 | 4.5 | 主按鈕、地瓜上「按住」 |
| onAccent／strong | 7.43 | 10.48 | 4.5 | 按著時的地瓜 |
| onAccent／accent＋黑 20% 陰影 | 7.64（`#6F485A`） | 5.21（`#AC8296`） | 4.5 | 地瓜下緣的字 |
| strong／soft | 6.13 | 8.65 | 4.5 | 分頁選中、膠囊、泡泡 |
| strong／surface | 7.43 | 10.42 | 4.5 | HeaderPill、plain 按鈕 |
| strong／canvas | 6.82 | 12.86 | 4.5 | 今天頁文字連結 |
| fg／tint | 15.50 | 16.24 | 4.5 | SwitchCard、StatGrid |
| danger／dangerSoft | 4.69 | 5.44 | 4.5 | destructive 按鈕（目前沒用） |
| danger／surface | 5.34 | 6.09 | 4.5 | 危險列 |
| 白字／跳過地瓜（85% 疊在土上） | 6.45（`#7E525E`） | 7.79（`#704655`） | 4.5 | 「跳過」 |
| bakedInk／bakedCore | 8.05 | 8.05 | 4.5 | 「你回來了」 |
| 白字／週報土（頂到底） | 3.06 到 4.92 | 9.85 以上 | 4.5 | 週報「做了 N 天」（WeekVineView.swift:211，放在土底部） |
| accent／surface | 5.53 | 7.98 | 3（圖形） | 圖示、開關、長條 |
| accent 40%／surface | 1.78（`#D1BDC6`） | 2.38（`#67525D`） | 3（圖形） | 前幾週的長條 |
| accent 60%／surface | 2.50（`#B99CAA`） | 3.72（`#8C6D7C`） | 3（圖形） | 時段點 |
| fieldBorder／surface | 1.49 不及格 | 1.86 不及格 | 3（元件邊界） | 輸入框 |
| leaf／surface | 3.31 | 4.48 | 3（圖形） | 月曆葉子 |
| 地瓜 accent／土 soil | 1.80 | 4.62 | 3（圖形） | 按住鈕的外形 |
| 外圈 potatoRing／土 soil | 2.66 | 7.94 | 3（圖形） | 按住鈕的外圈 |
| surface／canvas | 1.09 | 1.23 | 無 | 卡片邊界 |
| surfaceMuted／canvas | 1.09 | 1.51 | 無 | secondary 按鈕邊界 |
| soft／surface | 1.21 | 1.20 | 無 | 分頁選中底 |
| separator／surface | 1.30 | 1.45 | 無 | 列分隔線 |
| `#AF52DE`／白 | 4.13 | `#BF5AF2`／`#1C1C1E` 4.83 | 4.5 | AccentColor（系統對話框按鈕） |

### 7-2 優點

- 一個數值來源、一支產生器、一支檢查器串起來：tokens.json 改值就能重產 Swift，CI 擋寫死值，現在 0 處違規。畫改版圖時數值有地方可對。
- 字級全部綁 iOS 文字樣式，系統字放大會跟著放大；分頁列鎖 xLarge，避免分頁列爆掉。
- 主要閱讀字的對比都夠：fg 在任何底 15 以上，fg2 最差也有 4.79；梅紫 accent 上的白字 5.53，深色模式多半 8 以上。
- body 26pt 行高（字級的 1.53 倍）給中文段落用，讀起來鬆；截圖量到的實際行距跟代號一致。
- 彩色只有梅紫一個，插畫色另外收在 `Garden`，畫面上「有顏色的地方就是可以按或選中的地方」這條大致成立。
- 觸覺有分輕重：一般按鈕不震，換選項 selection、記一節 rigid、回來開花 success，全部聽設定頁的開關；減少動態三個地方都有處理。
- 點擊高度紀律好：`Sz.touch` 44 用了 18 次，量表、天數鈕視覺 36 也把可點範圍補到 44。

### 7-3 不足

- 第三層字與停用字的字讀不清楚。fg3 在白卡 2.57、在畫布 2.36；停用字在停用底 2.74。停用按鈕上放的是要人照著做的話：「先點一個天數」（TodayView.swift:429、AnalyticsCopy.swift:320）、「已經在排隊了」（Sheets.swift:498）、「連線中⋯」（AIHubView.swift:49）、「連不到 App Store」（AIViews.swift:656）。DomyKit.swift:59 也要求「停用時請換字」，字換了，字色卻只有 2.74:1。domy-design 的對比測試清單沒列 textTertiary、textDisabled（`createTheme.ts:62-81`），所以套件測試全綠也抓不到。
- 卡片幾乎看不出邊。白卡 `#FFFFFF` 壓 `#F5F5F7` 只有 1.09:1，卡片沒有邊也沒有影，設定頁、田頁的分組只能靠白色色塊；深色 1.23:1 也一樣淡。
- 中性色冷暖混用。梅紫主題用標準冷灰畫布 `#F5F5F7`（色相 240），但 surfaceMuted `#EFEBE3`、separator `#E5E1D8`、fieldBorder `#D8D3C8` 是暖米色（色相 40 到 41，飽和 17% 到 27%），是給金棕暖畫布配的。實際畫面上 secondary 按鈕（例：截圖裡的「沒做」「跳過」）是米色，旁邊的畫布偏冷藍灰。
- 深色模式表單看不出邊。SheetFrame 的表單底是 `Theme.canvas`（Sheets.swift:34），深色是 `#000000`，後面的畫布也是 `#000000`；截圖 `回來與放手-1125/1-回來-深色.png` 量到表單上方與表單裡面都是 `#000000`，只剩拖拉條跟壓到的土看得出表單在哪。系統預設的深色表單底是 `#1C1C1E`。
- 輸入框邊 1.49:1（深色 1.86），沒聚焦時框不太看得到，要靠外面的標籤與 placeholder 認出這是輸入框。
- 淺色模式的按住鈕，梅紫地瓜對淺棕土只有 1.80:1，外圈 2.66:1，外形靠紫跟棕的色相差撐著；深色模式 4.62／7.94 沒問題。
- 字級分得太細，有幾組肉眼分不太出：callout 16 Semibold 跟 headline 17 Semibold 只差 1pt；subheadline 15 跟 body 17 同字重。compact 按鈕、文字按鈕、HeaderPill、分段、文字連結都用 callout，層級主要靠顏色在分。
- 動作表數字在 Swift 跟 React Native 兩邊不同：Swift 用 0.5 秒彈簧，RN 用 120ms／250ms。照 Domy 的 `Motion` 數字做 HTML 會比 app 快一倍。
- 品牌沒有一條線串起來：主畫面 icon 是粉紅地瓜配墨綠底，打開 app 是淡灰底、梅紫地瓜、淺棕土，系統對話框可能又是系統紫。
- 主角（開關句）四種排法，見第 6 節第 3 點。

---

## 8. HTML 重現用 CSS 變數

數值照 `Shared/DomyTokens.swift` 與 `Shuji/App/Theme.swift`，1pt 寫成 1px。字型在 Windows 上要先載入 Inter 與 Noto Sans TC 才像（Google Fonts）：

```html
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&family=Noto+Sans+TC:wght@400;500;600;700&display=swap" rel="stylesheet">
```

```css
/* 薯記（Domy Design System 1.1.0，產品色梅紫 plum）在 HTML 重現用。1pt = 1px。 */
:root {
  color-scheme: light;

  /* 字型：app 只用系統字。Apple 裝置吃 SF Pro＋PingFang TC；Windows 用 Inter＋Noto Sans TC 代替 */
  --font-ui: -apple-system, BlinkMacSystemFont, "SF Pro Text", "SF Pro Display", "Inter",
             "PingFang TC", "Noto Sans TC", "Microsoft JhengHei", sans-serif;
  --font-mono: ui-monospace, "SF Mono", Menlo, Consolas, monospace;

  /* 中性色 DomyTokens.Neutral */
  --canvas: #F5F5F7;
  --surface: #FFFFFF;
  --surface-muted: #EFEBE3;
  --separator: #E5E1D8;
  --field-border: #D8D3C8;
  --fg: #1D1D1F;
  --fg2: #66666D;
  --fg3: #A1A1A6;
  --disabled: #8E8E93;
  --danger: #C4372C;
  --danger-soft: #FBEDEB;
  --shadow-rgb: 25 22 20;              /* #191614 */

  /* 產品色 DomyTheme.plum */
  --accent: #8B5A71;
  --on-accent: #FFFFFF;
  --strong: #74485D;
  --soft: #F3E6EB;
  --tint: #FAF4F6;
  --bright: #D9A7BD;
  --on-bright: #2A1520;

  /* 插畫色 Theme.Garden 與地瓜（不是介面代號） */
  --soil: #B88A63;
  --soil-deep: #94673F;
  --grain: rgb(70 40 15 / 0.18);
  --leaf: #4E9F3D;
  --leaf-dark: #2F7A2A;
  --vine: #6B8E3A;
  --root: rgb(255 236 214 / 0.75);
  --flower: #D9A7BD;
  --flower-core: #8B5A71;
  --potato-ring: #FFECD6;
  --potato-skip: rgb(116 72 93 / 0.85);
  --potato-shade: rgb(0 0 0 / 0.2);
  --potato-shine: rgb(255 255 255 / 0.3);
  --baked-rim: #FFECD6;
  --baked-flesh: #F0A23A;
  --baked-core: #FFD27A;
  --baked-line: rgb(201 122 30 / 0.6);
  --baked-ink: #5A2E0E;

  /* 系統元件（畫 iPhone 外框與原生控制項用，不是 Domy 代號） */
  --ios-switch-off: #E9E9EA;
  --ios-dim: rgb(0 0 0 / 0.2);          /* 表單後面的暗幕，截圖實量 */
  --ios-chrome-fg: #000000;             /* 狀態列字、手勢條 */
  --ios-sheet-bg: var(--canvas);        /* app 的表單底就是畫布 */

  /* 字級：weight size/line-height（iOS「大」字級預設） */
  --ty-large-title: 700 34px/41px var(--font-ui);
  --ty-title1:      700 28px/34px var(--font-ui);
  --ty-title2:      700 22px/28px var(--font-ui);
  --ty-title3:      600 20px/25px var(--font-ui);
  --ty-headline:    600 17px/22px var(--font-ui);
  --ty-body:        400 17px/26px var(--font-ui);
  --ty-callout:     600 16px/21px var(--font-ui);
  --ty-subheadline: 400 15px/20px var(--font-ui);
  --ty-footnote:    400 13px/18px var(--font-ui);
  --ty-caption:     500 12px/16px var(--font-ui);
  /* 今天頁開關句：字重 400，觸發句與最小一步另外包 700；行高＝字級×1.2＋4 */
  --ty-sentence-l:  400 28px/38px var(--font-ui);   /* 兩段合計 24 字內 */
  --ty-sentence-m:  400 20px/28px var(--font-ui);   /* 25 到 48 字 */
  --ty-sentence-s:  600 17px/24.4px var(--font-ui); /* 超過 48 字（headline 原字重就是 600） */
  /* SwitchCard：22px 400，內容段 700，行高 28 */
  --ty-switch-card: 400 22px/28px var(--font-ui);

  /* 間距 Space */
  --sp-1: 4px;  --sp-2: 8px;  --sp-3: 12px; --sp-4: 16px;
  --sp-5: 20px; --sp-6: 24px; --sp-8: 32px; --sp-12: 48px;
  /* 用途名（Domy 1.6.0 Layout，值相同） */
  --page-top: 40px;
  --screen-margin: 20px;
  --section: 24px;
  --group: 12px;
  --item: 8px;
  --tight: 4px;
  --card-pad: 16px;
  --row-pad-v: 12px;
  --footer-top: 48px;
  --bottom-clear: 92px;                 /* 12＋64＋16，另外加手勢條安全區 */
  --sheet-top: 24px;
  --sheet-gap: 16px;
  --content-max: 560px;

  /* 圓角（iOS 是 continuous 圓角） */
  --r-sm: 8px;
  --r-md: 12px;
  --r-lg: 16px;
  --r-xl: 20px;                         /* 白卡、StatGrid、SwitchCard、理由格 */
  --r-xxl: 24px;                        /* 表單、對答卡與泡泡 */
  --r-pill: 999px;
  --r-logo: 14px;

  /* 尺寸 */
  --touch: 44px;
  --button: 52px;
  --button-compact: 36px;
  --icon-button: 44px;
  --row: 52px;
  --field: 48px;
  --picker: 34px;
  --empty-icon: 64px;
  --hairline: 1px;
  --hairline-strong: 1.5px;
  --tab-bar-h: 64px;
  --tab-bar-w: 300px;
  --tab-bar-bottom: 12px;
  --tab-bar-pad: 6px;
  --tab-bar-gap: 4px;
  --tab-icon: 20px;
  --tab-icon-box: 24px;
  --hero-ring: 3px;
  --hero-progress: 6px;
  --potato-frame-w: 264px;
  --potato-frame-h: 196px;
  --potato-body-w: 222px;
  --potato-body-h: 89px;
  --potato-ring-w: 252px;
  --potato-ring-h: 136px;
  --vine-above: 60px;
  --root-gap: 76px;
  --root-gap-min: 36px;

  /* 裝置外框：CI 截圖用 iPhone 16 Pro（402×874），圓角與動態島是近似值 */
  --device-w: 402px;
  --device-h: 874px;
  --safe-top: 62px;
  --safe-bottom: 34px;
  --device-radius: 60px;
  --island-w: 126px;
  --island-h: 37px;
  --home-indicator-w: 134px;
  --home-indicator-h: 5px;

  /* 陰影 Elevation（SwiftUI radius × 2 ＝ CSS blur） */
  --shadow-1: 0 4px 18px rgb(var(--shadow-rgb) / 0.06);
  --shadow-2: 0 8px 24px rgb(var(--shadow-rgb) / 0.10);

  /* 動作 Feel：SwiftUI 彈簧換成 CSS 的近似 */
  --press-scale: 0.97;
  --pressed-opacity: 0.6;
  --dur-spring: 500ms;
  --ease-smooth: cubic-bezier(0.22, 1, 0.36, 1);    /* Feel.transition = .smooth，不回彈 */
  --ease-snappy: cubic-bezier(0.25, 1.12, 0.5, 1);  /* Feel.press／change = .snappy，小回彈 */
  --ease-bouncy: cubic-bezier(0.34, 1.56, 0.64, 1); /* Feel.open = .bouncy，地瓜剝開 */
  --hold-duration: 1.5s;
  --hold-reset: 0.25s;
  --hold-swell: 1.08;
}

@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]) {
    color-scheme: dark;
    --canvas: #000000;
    --surface: #1C1C1E;
    --surface-muted: #2C2C2E;
    --separator: #38383A;
    --field-border: #48484A;
    --fg: #F5F5F7;
    --fg2: #A1A1A8;
    --fg3: #636366;
    --disabled: #7C7C80;
    --danger: #FF6B5E;
    --danger-soft: #3A1E1B;
    --shadow-rgb: 0 0 0;
    --accent: #D7A3BB;
    --on-accent: #2A1520;
    --strong: #E7C0D1;
    --soft: #3A2530;
    --tint: #1F161A;
    --bright: #D9A7BD;
    --on-bright: #2A1520;
    --soil: #5A3D27;
    --soil-deep: #3F2919;
    --grain: rgb(0 0 0 / 0.28);
    --leaf: #4A9339;
    --leaf-dark: #2C6A26;
    --vine: #5C7C33;
    --root: rgb(255 226 196 / 0.45);
    --flower: #D7A3BB;
    --flower-core: #74485D;
    --potato-ring: #FFE2C4;
    --ios-switch-off: #39393D;
    --ios-chrome-fg: #FFFFFF;
  }
}

:root[data-theme="dark"] {
  color-scheme: dark;
  --canvas: #000000;
  --surface: #1C1C1E;
  --surface-muted: #2C2C2E;
  --separator: #38383A;
  --field-border: #48484A;
  --fg: #F5F5F7;
  --fg2: #A1A1A8;
  --fg3: #636366;
  --disabled: #7C7C80;
  --danger: #FF6B5E;
  --danger-soft: #3A1E1B;
  --shadow-rgb: 0 0 0;
  --accent: #D7A3BB;
  --on-accent: #2A1520;
  --strong: #E7C0D1;
  --soft: #3A2530;
  --tint: #1F161A;
  --bright: #D9A7BD;
  --on-bright: #2A1520;
  --soil: #5A3D27;
  --soil-deep: #3F2919;
  --grain: rgb(0 0 0 / 0.28);
  --leaf: #4A9339;
  --leaf-dark: #2C6A26;
  --vine: #5C7C33;
  --root: rgb(255 226 196 / 0.45);
  --flower: #D7A3BB;
  --flower-core: #74485D;
  --potato-ring: #FFE2C4;
  --ios-switch-off: #39393D;
  --ios-chrome-fg: #FFFFFF;
}

/* 基本樣式與幾個現有元件的對照寫法 */
body {
  background: var(--canvas);
  color: var(--fg);
  font: var(--ty-body);
  -webkit-font-smoothing: antialiased;
}
.num { font-variant-numeric: tabular-nums; }                 /* .monospacedDigit() */
.card { background: var(--surface); border-radius: var(--r-xl); overflow: hidden; }
.row { position: relative; min-height: var(--row); padding: var(--row-pad-v) var(--sp-4);
       display: flex; align-items: center; gap: var(--sp-3); }
.row + .row::before { content: ""; position: absolute; top: 0; left: var(--sp-4); right: var(--sp-4);
                      height: var(--hairline); background: var(--separator); }   /* RowSep：左右各縮 16 */
.row:active { background: var(--surface-muted); }                                  /* DomyRowPressStyle */
.btn { height: var(--button); padding: 0 var(--sp-6); border-radius: var(--r-pill); font: var(--ty-headline);
       background: var(--accent); color: var(--on-accent); border: 0;
       transition: transform var(--dur-spring) var(--ease-snappy); }
.btn:active { transform: scale(var(--press-scale)); }
.btn.secondary { background: var(--surface-muted); color: var(--fg); }
.btn.plain { background: none; color: var(--strong); font: var(--ty-callout); height: auto; min-height: var(--touch); padding: 0 var(--sp-2); }
.btn.quiet { background: none; color: var(--fg2); font: var(--ty-callout); font-weight: 400; height: auto; min-height: var(--touch); padding: 0 var(--sp-2); }
.btn.compact { height: var(--button-compact); padding: 0 var(--sp-4); font: var(--ty-callout); }
.pill { height: var(--touch); padding: 0 var(--sp-4); border-radius: var(--r-pill); background: var(--surface); color: var(--strong); font: var(--ty-callout); }
.tab-bar { width: var(--tab-bar-w); height: var(--tab-bar-h); padding: var(--tab-bar-pad); gap: var(--tab-bar-gap);
           border-radius: var(--r-pill); background: var(--surface); box-shadow: var(--shadow-2); display: flex; }
.tab-bar .on { background: var(--soft); color: var(--strong); border-radius: var(--r-pill); }
.field { min-height: var(--field); padding: var(--sp-3) var(--sp-4); border-radius: var(--r-md);
         background: var(--surface); border: var(--hairline) solid var(--field-border); font: var(--ty-body); }
.field:focus { border: var(--hairline-strong) solid var(--accent); outline: none; }
.sheet { background: var(--ios-sheet-bg); border-radius: var(--r-xxl) var(--r-xxl) 0 0; padding: var(--sheet-top) var(--screen-margin) var(--sp-8); }
```

### 8-1 重現時要注意

- 圓角：iOS 是 continuous（超橢圓）圓角，CSS `border-radius` 是正圓弧，大圓角（20、24）看起來會比 app 銳一點。新版 Chromium 可以加 `corner-shape: squircle`，其他瀏覽器會忽略，不影響版面。
- 中文不要加字距，只有地瓜上的「按住」`letter-spacing: 2px`。
- 開關句的粗細要分段：`<span>` 包觸發句、最小一步與標點給 700，「如果」「我就」用 `--fg2` 字重 400；24 字內在「，」後換行。
- 表單：暗幕蓋 `--ios-dim`（淺色），表單底是 `--canvas`，裡面的格子才是 `--surface`。深色模式照現況畫會是黑壓黑，改版圖要決定要不要改成 `--surface`。
- 動畫：照 Domy `Motion` 的 120ms／250ms 會比 app 快，用 `--dur-spring` 500ms 配上面三條曲線比較接近。
- 地瓜、藤、土是插畫，建議用 SVG 照 HoldButton.swift 的座標畫（畫布 380×400，地瓜中心 (194, 222)，縮 0.84 放進 264×196）。
- 數字欄（統計、月曆、量表）記得加 `.num`。
- 分隔線：1px `--separator`，從卡片邊左右各縮 16（設定頁的文字從 52 開始，線比文字長）。
