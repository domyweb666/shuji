# M7　iOS 27 慣例（2026-11-28）

> 這次只查資料，沒改任何檔。查了三件事：iOS 27 的 Liquid Glass 改了什麼；HIG 對分頁列、sheet、選單、按鈕大小現在怎麼規定；Dynamic Type 與最大的無障礙字級要做到哪裡。
> 查證日期全部是 2026-11-28，就是打開頁面讀過的那天。每條另外寫來源頁自己的日期：HIG 寫頁面底部改版紀錄（Change log）的日期，媒體寫刊出日期。
> 「官方」是 Apple 自己的頁面，包括 HIG、開發者文件、iOS 27 版本說明、WWDC26 影片逐字稿、Apple 支援、apple.com。「只有媒體報導」是只在 9to5Mac、MacRumors、MacStories 或開發者論壇的使用者貼文看到，Apple 頁面上找不到對應原文。
> 英文原文都改寫成中文摘要，沒有整段照抄。「對薯記」這欄每一條都對過程式碼（repo `E:\習慣地瓜\shuji`，分支 work/ai-guard），行號以 2026-11-28 為準。

---

## 先看這幾條

1. 薯記現在用 Xcode 26 建置（`.github/workflows/testflight.yml:67` 挑的是 `Xcode_26*`），最低支援 iOS 17（`Shuji.xcodeproj/project.pbxproj:397`）。在 iOS 27 手機上，系統元件會自動換成新版玻璃，不用重新編譯。從 2027 年 4 月起，上傳到 App Store 一定要用 iOS 27 SDK（官方）。到那時「退回舊設計」的開關就失效了，薯記本來就沒用，不受影響。另外有幾條 27 SDK 的行為變化要留意（1-5）。
2. 玻璃強度滑桿只管系統畫的玻璃。薯記的分頁列、sheet 底色、右上角膠囊都是自己畫的不透明色，滑桿拉到哪裡都不會變。會跟著變的只有選單、alert、確認框、開關這些系統元件（1-1）。
3. HANDOFF 第 29 行寫的「分頁列變得比較不透明」，找不到 Apple 原文。Apple 寫的是玻璃把背後的內容糊得更開、邊緣加了一道暗邊。「預設變得比較霧」是 MacStories 自己實測的結果，所以這句算只有媒體報導（1-2）。
4. 搜尋：Apple 沒有任何一句寫「搜尋回到分頁列」。HIG 在 6 月改成兩種樣式讓 app 自己選，iOS 27 另外新增了 `Tab(role: .prominent)`。說 Apple 自家幾個 app 把搜尋併回分頁列的是媒體（1-3）。薯記沒有搜尋功能，這條只牽涉到改版要不要加。
5. 現在的程式跟 HIG 對不上的地方：分頁列把字級鎖在 xLarge，卻沒加放大內容檢視器（3-4）；有兩處在 sheet 裡又開一張 sheet（2-2）；只有一個停靠高度的 sheet 也露出了把手（2-2）；對答頁右上角的「⋯」選單只有兩項（2-3）；設定列的選單膠囊可點高度只有 42 點（2-4）；沒選中的分頁用空心圖示（2-1）；連電腦頁的「關閉」寫成文字（2-2）。
6. 想在 App Store 標「支援較大文字」，字要能放大到 200%。本文預設 17 點，要放大到 34 點以上，所以要撐到 AX3（本文 40 點）。最大一級 AX5 的本文是 53 點（3-2、3-3）。

---

## 一、iOS 27 的 Liquid Glass 改了什麼

### 1-1 玻璃強度滑桿

- 規定（官方）：路徑是「設定 > 外觀 > Liquid Glass」，裡面有一條滑桿。往右拉玻璃會加色、變霧，往左拉會變清透，範圍從極清透一路到全霧。如果打開了「減少透明度」或「增強對比」，要先關掉才能調。WWDC26 的 SwiftUI 影片說，系統的玻璃會自動跟著滑桿調整色調，app 不用改程式。
  - Apple 支援〈Adjust iPhone display and text settings〉https://support.apple.com/guide/iphone/adjust-iphone-display-and-text-settings-iphd6804774e/ios （頁面沒寫日期；版本選單裡有 iOS 27，相關連結的路徑是 27，推測是 iOS 27 版，抓下來的文字看不出選的是哪一版）
  - Apple 支援〈What's new in iOS 27〉https://support.apple.com/guide/iphone/whats-new-in-ios-27-iphfed2c4091/ios
  - apple.com 的 iOS 27 介紹頁 https://www.apple.com/os/ios/
  - WWDC26 Platforms State of the Union（2026-06）https://developer.apple.com/videos/play/wwdc2026/102/
  - WWDC26 What's new in SwiftUI（第 2:12 分那一章）https://developer.apple.com/videos/play/wwdc2026/269/
  - HIG Materials 寫到使用者可以在設定裡選玻璃的樣子，兩種玻璃變體會跟著改變（頁面最後改版是 2025-09-09，這段文字比滑桿早出現，當時指的是 iOS 26 的二選一）https://developer.apple.com/design/human-interface-guidelines/materials
- 只有媒體報導：
  - 預設停在滑桿正中間：9to5Mac 2026-06-15（Ryan Christoffel）https://9to5mac.com/2026/06/15/ios-27-adds-new-liquid-glass-slider-on-iphone-heres-what-it-lets-you-do/ ；MacRumors 2026-09-14（Tim Hardwick）https://macrumors.com/how-to/ios-27-tone-down-liquid-glass-transparency
  - 滑桿取代了 iOS 26 的「清透／加色」二選一：同一篇 9to5Mac
  - beta 5 把最清透那一端調得更透：9to5Mac 2026-08-11（Ryan Christoffel）https://9to5mac.com/2026/08/11/ios-27-beta-5-lets-you-make-liquid-glass-more-transparent-than-ever/
  - 新的預設比 iOS 26 的「清透」還霧：MacStories iOS 27 評測第 2 頁（Federico Viticci；頁面沒寫日期，圖檔路徑是 2026 年 9 月）https://www.macstories.net/stories/ios-and-ipados-27-review/2/
  - 滑桿兩端的文字各家寫法不同：MacStories 寫 More Clear／Default／More Tinted，9to5Mac 寫 Most transparent／Most tinted。繁體中文介面上的字沒查到。
- 查證：2026-11-28
- 對薯記：
  - 會跟著滑桿變的是系統元件：選單（今天頁的習慣名稱下拉 `Shuji/Views/TodayView.swift:125`、設定列的選單 `Shuji/Design/DomyKit.swift:281`）、alert、確認框、開關，還有連電腦頁的導覽列（`Shuji/AI/TalkView.swift:430-437`）。
  - 不會變的是自己畫的部分：分頁列的白底膠囊（`DomyKit.swift:446`）、sheet 的畫布底色（`Shuji/Views/Sheets.swift:34`）、右上角的白底膠囊（`TodayView.swift:356`）。這些本來就不透明，所以可讀性不受影響，只是跟同一支手機上的系統 app 長得不一樣。
  - 驗收的時候，滑桿拉到最左、最右各看一次選單蓋在地瓜和土上面的樣子。再分別打開「減少透明度」「增強對比」各看一次（Apple 要求自訂元件在這些設定下都要測過，見 2-5）。
  - 原型畫布上的系統元件，玻璃畫預設那一檔。

### 1-2 透明度與可讀性

- 規定（官方）：Apple 說 iOS 27 的玻璃會把背後複雜的內容糊得更開，邊緣多了一道暗邊，高光也更亮，層次比較分得清楚，而且會跟著「減少透明度」「增強對比」調整。已經在用 Liquid Glass 的 app 跑在 iOS 27 上，不用重新編譯就有這些改善。內容捲到浮動的列底下時，頂端會出現一條一致的工具列底色，讓字讀得清楚，標準工具列會自動套用，也可以用原本的捲動邊緣效果 API 調整。不過 SOTU 講這段時是接在 Mac、iPad 側邊欄後面，iPhone 是不是一樣沒有講清楚。
  - WWDC26 Platforms State of the Union https://developer.apple.com/videos/play/wwdc2026/102/
  - HIG Scroll views，2026-06-08 更新了捲動邊緣效果那段：建議用 automatic 樣式；只在 scroll view 位於浮動元件底下時才用；一個畫面只用一個 https://developer.apple.com/design/human-interface-guidelines/scroll-views
  - apple.com/os/ios 寫的是折射更一致、對比更好。
  - MacRumors 2026-06-10（Hartley Charlton）轉述的是同一批內容 https://macrumors.com/2026/06/10/how-liquid-glass-is-changing-in-ios-27
- 只有媒體報導（分頁列變得比較不透明）：
  - HANDOFF 第 29 行列了 9to5Mac、MacRumors、MacStories 三家當來源，但三篇都沒有寫這句。最接近的說法有兩個：MacStories 說新預設比 iOS 26 的清透還霧；9to5Mac 2026-06-12（Ben Lovejoy）說滑桿拉到最霧幾乎等於把玻璃關掉 https://9to5mac.com/2026/06/12/ios-27-fixes-liquid-glass-and-not-just-with-a-slider/
  - 開發者論壇有一則 beta 4 的回報（2026-08），說原生分頁列變成奶霧灰色。Apple DTS 回覆時把原因指向貼文者自己把 `backgroundEffect` 設成 nil 的寫法，沒有說這是系統的改動 https://developer.apple.com/forums/thread/840652
- 查證：2026-11-28
- 對薯記：
  - HANDOFF 那句建議改成：「預設偏霧（MacStories 實測，只有媒體報導）；官方只說糊得更開、加了暗邊。」
  - HIG Layout（2026-09-09 改版）說，要讓控制元件跟內容分開，用捲動邊緣效果，不要在控制元件底下墊實色或半透明色 https://developer.apple.com/design/human-interface-guidelines/layout 。薯記在頂端安全區墊了一條畫布色（`Shuji/Views/RootView.swift:79-82`），不過那條是墊在時間和電量底下，HIG 這句講的是控制元件，算不算在內還要再看。底部分頁列是自己畫的，內容會從它底下捲過去。Apple 給自畫列的做法是用 `safeAreaBar` 接上捲動邊緣效果（iOS 26 才有，見 Adopting Liquid Glass https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass ），薯記最低支援 iOS 17，要加版本判斷。

### 1-3 搜尋放哪

- 規定（官方）：
  - HIG Search fields（2026-06-08 改了用詞，也修了 iOS 上「搜尋當成一個分頁」的寫法）：iPhone 的搜尋入口可以放在三個地方：分頁列裡的一格、上方或下方的工具列、跟內容放在一起的欄位。搜尋分頁有兩種樣子。第一種是一般分頁，長得跟其他分頁一樣，點進去是搜尋首頁，欄位在最上面，適合要讓人逛、要先給建議的 app。第二種是按鈕樣子，獨立成一顆，點了直接跳出鍵盤，適合使用者已經知道要找什麼的時候。放在工具列的話，下方有空間就放下方。https://developer.apple.com/design/human-interface-guidelines/search-fields
  - WWDC26〈Design intuitive search experiences〉（292）講的是同樣兩種，使用者知道要找什麼時推薦按鈕樣子。搜尋放在哪裡，決定了欄位啟動時往哪裡移：放在下方工具列，欄位會浮到鍵盤上方；放在內容裡，欄位留在最上面。https://developer.apple.com/videos/play/wwdc2026/292/
  - SwiftUI 的 `TabRole.prominent`（iOS 27.0 起）：一條分頁列只能有一格是突出樣式；如果都沒指定，搜尋分頁可能會預設拿到突出樣式 https://developer.apple.com/documentation/swiftui/tabrole/prominent 。WWDC26 What's new in SwiftUI 用購物車示範，突出的那一格放在右下角 https://developer.apple.com/videos/play/wwdc2026/269/
  - HIG Tab bars（2026-06-08 改了用詞和配圖）：分頁列尾端可以放一格專門的搜尋分頁 https://developer.apple.com/design/human-interface-guidelines/tab-bars
- 只有媒體報導：
  - iOS 27 會把 Podcasts、TV、音樂、健康、News 的搜尋併回分頁列：9to5Mac 2026-05-12（Chance Miller，引用 Bloomberg）https://9to5mac.com/2026/05/12/ios-27-to-make-key-design-changes-to-streamline-liquid-glass-report/
  - 正式版的搜尋鈕回到分頁列裡面；獨立的樣式還能用，但 Apple 自家 app 都用合併的樣式：MacStories 評測第 2 頁（同 1-1）
  - 論壇 2026-06 有一則回報：在 iOS 27 beta 上把 `.prominent` 搭配搜尋分頁，點下去後欄位跑到畫面上方，其他分頁也沒有收起來。DTS 只請對方附上範例專案，沒有確認這是不是正常行為 https://developer.apple.com/forums/thread/834952
- 查證：2026-11-28
- 對薯記：薯記沒有搜尋，現在不受影響。改版如果想加搜尋，HIG 這兩種樣式都要用系統的 `TabView` 和 `Tab(role:)` 才拿得到。薯記的分頁列是自己畫的（`DomyKit.swift:408-451`），沒辦法直接套用。三頁的 app 加一格搜尋分頁，就會變成四格。

### 1-4 分頁列捲動時縮小

- 規定（官方）：要不要縮小，還是由 app 自己決定。HIG Tab bars：分頁列如果附了一條附屬列（像音樂 app 的迷你播放器），可以設定往下捲時縮小，附屬列併到同一行；點分頁或捲回頂端就會恢復。Adopting Liquid Glass：可以設定往下捲或往上捲時縮小。iOS 27 SDK 版本說明：`toolbarMinimizationBehavior` 取代了 `toolbarMinimizeBehavior`，UIKit 對應的是 `UINavigationItem.navigationBarMinimization`。WWDC26 What's new in SwiftUI 也示範了往下捲時導覽列自動讓開。
  - HIG Tab bars https://developer.apple.com/design/human-interface-guidelines/tab-bars
  - iOS & iPadOS 27 Release Notes（SwiftUI、UIKit 兩段）https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes
- 只有媒體報導：沒查到 Apple 說 iOS 27 拿掉了縮小。媒體上只看到 9to5Mac 作者在 2026-05-13 的文章裡期待拿掉（這篇只看了搜尋結果的摘要，沒打開原文）https://9to5mac.com/2026/05/13/ios-27s-new-design-leak-sounds-a-lot-like-what-ive-been-wanting-most/
- 查證：2026-11-28
- 對薯記：自己畫的分頁列不會縮小。捲動的內容底部固定讓出 92 點（`Shuji/App/Theme.swift:64`）。要做縮小，得換成系統 `TabView` 或自己寫。這屬於整個 app 都看得到的東西，照準則 3-26，要先做一版給多米摸過。

### 1-5 「退回舊設計」的開關拿掉了、上架的 SDK 期限、27 SDK 的行為變化

- 規定（官方）：
  - Info.plist 的 `UIDesignRequiresCompatibility`：用 iOS 27 SDK 建置時，系統會忽略這個鍵 https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility 。SOTU 說用 Xcode 27 重新編譯後，app 會自動改用新設計。DTS 在 2026-06 回覆：用 iOS 26 SDK 建置的 app，在 iOS 27 上這個鍵照樣有效 https://developer.apple.com/forums/thread/832543
  - 上架：從 2027 年 4 月起，上傳的 iOS app 必須用 iOS 27 SDK 建置，最低支援版本要是 iOS 15 以上 https://developer.apple.com/app-store/submitting/ 。Upcoming Requirements 頁面截至 2026-11-28，最新一條 SDK 規定還是 2026-04-28 那條「要用 iOS 26 SDK」https://developer.apple.com/news/upcoming-requirements/
  - iOS 27 SDK 版本說明裡跟這次改版有關的幾條 https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes
    - 一定要有啟動畫面（Info.plist 裡要有四個相關的鍵其中一個）。App Store 開始收 27 SDK 建置的 app 之後，沒有啟動畫面會被退。
    - `TabView` 選中的必須是看得見的分頁，如果指到隱藏的分頁，可能會閃退。
    - 在 sheet 和 popover 裡，`controlSize`、`buttonSizing`、`buttonRepeatBehavior`、`menuIndicatorVisibility`、`ButtonBorderShape` 這幾個環境值會重設回預設值。
    - `Menu` 裡放 `LabeledContent`，值會變成選單項目的副標。
    - iPadOS 27 的選單列、macOS 27 的右鍵選單預設會少放圖示。SwiftUI 在大多數情況下預設把符號圖示藏起來，要一直顯示得加 `.labelStyle(.titleAndIcon)`。
- 查證：2026-11-28
- 對薯記：
  - CI 現在用 Xcode 26（`.github/workflows/testflight.yml:67`），專案裡沒有 `UIDesignRequiresCompatibility`（搜尋零筆），本來就是新設計，開關拿掉不影響。
  - 2027 年 4 月之前要換成 Xcode 27。啟動畫面已經有了（`Shuji.xcodeproj/project.pbxproj:479` 的 `INFOPLIST_KEY_UILaunchScreen_Generation = YES`）。最低支援 iOS 17，高於 iOS 15，沒問題。
  - 薯記沒用 `TabView`（`RootView.swift:99` 的註解寫了為什麼不用），所以會閃退的那條現在碰不到。改版如果換成系統 TabView，要記得這條。
  - sheet 裡環境值會重設這條：有沒有在外層設了 `controlSize`、期待 sheet 跟著吃到，這次沒查。
  - 今天頁的習慣切換選單，把「（今天記好了）」直接接在名稱後面（`TodayView.swift:135`）。換成 27 SDK 後，可以改用 `LabeledContent` 做成副標。

### 1-6 iPhone Duo（摺疊機）把分頁列移到側邊

- 規定（官方）：HIG 新增了〈Designing for iPhone Duo〉這頁（2026-09-09）。在外螢幕，或內螢幕橫放時，系統會把導覽列、工具列、分頁列移到螢幕側邊。用系統元件就自動有這個效果，一般不要改掉預設位置。版面要能跟著縮放，不要寫死寬度。開發者文件說：用 Xcode 26（含）以前的版本建置的 app，畫面不會延伸到狀態列和鏡頭底下；如果系統沒把你的列移到側邊，先檢查是不是用了自己畫的列。
  - https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo
  - https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo
  - 上市時間：2026-10-16 開放預購，2026-10-23 開賣（Apple Newsroom 2026-09-09）https://www.apple.com/newsroom/2026/09/apple-unveils-iphone-duo/
- 查證：2026-11-28
- 對薯記：自己畫的底部膠囊（寬度寫死 300，`Shared/DomyTokens.swift:38`）在 iPhone Duo 上不會移到側邊。iPhone 只開了直式（`project.pbxproj:481`），在 Duo 上實際長什麼樣子這次沒驗。專案也包含 iPad（`project.pbxproj:495`）：HIG 規定 iPad 的分頁列在上方，自己畫的一樣待在下方。這兩件離這次改版的範圍（iPhone 402×874 三頁）比較遠，先記著備查。

---

## 二、HIG 現行規定

### 2-1 分頁列（Tab bars，最新改版 2026-06-08）

https://developer.apple.com/design/human-interface-guidelines/tab-bars

- 規定（官方，中文摘要）：
  - 分頁列是拿來切換區塊的，不放動作；動作放在工具列。
  - 進到各區塊時，分頁列都要看得到；唯一的例外是蓋在上面的 modal。
  - 分頁數量按需要決定，越少越好找。空間不夠時會出現「更多」分頁，盡量不要讓這種情況發生。
  - 分頁按鈕不要停用或藏起來；某個區塊沒有內容，就說明為什麼。
  - 每格都要有標籤，能用一個詞就用一個詞。
  - 圖示建議用 SF Symbols，而且偏好實心符號，跟系統保持一致。
  - 徽章（紅底白字）只給重要的訊息用。
  - 內容層已經很花俏時，分頁列用單色，或用跟內容拉開差距的強調色。
  - iOS：分頁列浮在畫面底部、內容上方，底下是 Liquid Glass，內容可以從底下透出來。
  - 分頁列不會跟著字級放大，App Store Connect 的說明建議用放大內容檢視器補（見 3-3、3-4）。
- 查證：2026-11-28
- 對薯記（`Shuji/Design/DomyKit.swift:408-451`、`Shuji/Views/RootView.swift:90-96`）：
  - 符合：「田／今天／設定」三格都有標籤，每個一到兩個字；只拿來換頁，沒放動作；一直顯示著。
  - 差異：沒選中的那格用空心圖示，選中了才換成實心（`DomyKit.swift:427`）。HIG 偏好一律用實心。
  - 差異：底是白色實心膠囊加陰影（`:446-447`），HIG 的 iOS 分頁列底是玻璃。Adopting Liquid Glass 也請 app 少在導覽元件上自訂底色。這是品牌上的選擇，要改的話，就是換成系統 TabView，或自己加玻璃（`glassEffect` 從 iOS 26 起才有，薯記最低支援 iOS 17，要加版本判斷）。
  - 差異：字級上限鎖在 xLarge（`:448`），沒有放大內容檢視器（搜尋 `LargeContentViewer` 零筆）。
  - I 筆記第 108 行記過：系統分頁列跟左右滑翻頁不能同時用。換成系統 TabView 會連帶影響左右滑（`RootView.swift:99-110`）。

### 2-2 Sheet（最新改版 2026-03-24，改的是按鈕位置）

https://developer.apple.com/design/human-interface-guidelines/sheets

- 規定（官方）：
  - 按鈕：只有一頁的 sheet，「取消」放在上方工具列左邊，「完成」放右邊。有「完成」就一定要搭配「取消」或「返回」，不要只放一顆完成。「取消、完成、返回」三顆不要同時出現。多步驟的流程：第一步左邊放取消，之後的步驟左邊換成返回，完成一直在右邊。3 月改的就是這一段。
  - 停靠高度（detent）：系統有兩個停點，large 是全高，medium 大約一半，也可以自訂停點。預設就支援 large；加上 medium 就能停在兩種高度，只給 medium 就拉不到全高。iPhone 上建議支援 medium，先露出最常用的內容，要看更多再往上拉。內容要全高才好用的（像寫信、傳訊息的撰寫頁），就只給全高。
  - 把手（grabber）：能調高度的 sheet 要放把手。把手可以拖，點一下會輪流切換停點，也支援 VoiceOver。
  - 關閉：要能往下滑關掉。如果還有沒存的變更，往下滑時要跳動作表單（action sheet）讓人確認。
  - 一次只開一張：在 sheet 裡又開一張 sheet，使用者會搞不清楚自己在哪。要先關掉第一張再開第二張，有需要的話，第二張關掉後再把第一張打開。
  - 流程複雜或很長的，考慮改用全螢幕。
  - Adopting Liquid Glass（官方）：sheet 的圓角變大了；半高的 sheet 會從螢幕邊緣往內縮，讓底下的內容透出來，拉到全高時會變得比較不透明。Apple 請 app 檢查 sheet 和 popover 有沒有自己加背景，把自訂背景拿掉，跟系統保持一致 https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass
  - HIG Accessibility（官方）：可以用手勢關掉的畫面，也要另外給一顆按鈕。
  - HIG Toolbars（2025-12-16）：返回和關閉要用標準符號，不要寫成「返回」「關閉」的文字 https://developer.apple.com/design/human-interface-guidelines/toolbars
- 查證：2026-11-28
- 對薯記：
  - 共用外框 `SheetFrame`（`Shuji/Views/Sheets.swift:6-42`）的停靠高度有三種：medium＋large、依內容高度的單一停點、只有 large。三種都把把手設成看得見（`:32`）。HIG 把把手寫給「能調高度」的 sheet 用；只有一個停點的（`fit: true` 和 `full: true`，`:38-41`；還有週報 `Shuji/Views/WeekVineView.swift:45-46`）也露出把手，看起來像能往上拉，實際上只能往下關掉。
  - 每張 sheet 都自訂了畫布底色和圓角（`Sheets.swift:33-34`、`WeekVineView.swift:47-48`、`TalkView.swift:441`、`AIHubView.swift:128-129`），蓋掉了系統的玻璃底，Apple 文件建議拿掉。底色自訂之後，半高 sheet 還會不會內縮，這次沒在真機上看。圓角 Apple 只說變大，沒給數字。
  - sheet 疊 sheet 有兩處：回來卡（`Shuji/Views/BackSheet.swift:26`、`:38`）在 sheet 裡又開「不順的時候怎麼辦」；週報（`WeekVineView.swift:51`）在 sheet 裡又開 AI 同意頁。HIG 要求先關掉第一張。
  - 關閉鈕：搜尋 `xmark` 只找到 `Shuji/AI/AIHubView.swift:85` 一處。用 `SheetFrame` 的 sheet 都靠往下滑或內容裡的按鈕關掉，哪幾張內容裡已經有「先不用」這類按鈕，這次沒逐張查。多米的懶人化偏好跟 HIG「手勢之外要給按鈕」會互相拉扯，改版時要請他選。
  - 連電腦頁左上角是文字「關閉」（`Shuji/AI/TalkView.swift:434-435`）。SwiftUI 有 `Button(role: .close)`，但要 iOS 26 才有（https://developer.apple.com/documentation/swiftui/buttonrole/close ），薯記要加版本判斷。
  - I 筆記第四節第 9 題（兩種彈出卡要選一種）：系統的半高 sheet 本身就是內縮、浮起來的樣子，拉到全高才貼齊邊緣。比較頁裡「離左右下各 8、圓角 32」那種，跟系統半高 sheet 是同一個方向。內縮幾點 Apple 沒寫，要拿真機截圖量。

### 2-3 選單（Menus 2026-06-08、Pull-down buttons 2022-09-14、Context menus 2023-12-05）

- https://developer.apple.com/design/human-interface-guidelines/menus
- https://developer.apple.com/design/human-interface-guidelines/pull-down-buttons
- https://developer.apple.com/design/human-interface-guidelines/context-menus
- 規定（官方）：
  - 所有選單通用（Menus，6 月改的是選單項目的圖示）：圖示少用，用了要有目的；找不到能清楚代表項目的圖示就不要放。同一組的項目要嘛全部有圖示，要嘛全部沒有。重要、常用的項目放前面；相關的項目放同一組，用分隔線隔開。暫時不能用的項目變灰，但選單本身一定要打得開。動作要先補資料才能完成的，名稱後面加刪節號。子選單少用，最好只有一層，子選單超過大約五項就考慮另外開一個選單。iPhone 的選單有三種排法：小（最上面一排四個，只有圖示）、中（最上面一排三個，圖示加短字）、大（預設，每項一列）。
  - 下拉選單（pull-down，點按鈕跳出的選單）：只放跟這顆按鈕有關的指令；如果是互斥的選項、不是指令，改用 pop-up 按鈕。不要把整頁的動作都塞進一顆下拉選單，主要的動作要直接看得見。建議至少三項，只有一兩項的話，改用按鈕或開關；項目太多也會拖慢使用者。選單標題要有意義才放。破壞性的項目用紅字，選了之後在 iPhone 上用動作表單確認。「更多」（⋯）按鈕省空間，但從外面看不出裡面有什麼，要自己權衡。
  - 長按選單（context menu）：平常看不到，只放當下最可能用到的幾項。裡面的項目在主畫面上也一定要找得到入口。整個 app 要一致，有的地方能長按、有的不能，會被當成壞掉。用不了的項目直接藏起來，這點跟下拉選單相反。分組不超過大約三組。破壞性的項目放最後，並標成 destructive。子選單只能一層。同一個東西只能給長按選單或編輯選單其中一種。
  - iOS 27 SDK：iPadOS 選單列與 macOS 右鍵選單預設少放圖示（見 1-5）。iPhone 的下拉選單，文件沒寫要藏。
  - Adopting Liquid Glass：長按選單最上面的動作，要跟同一列的左右滑動作一致。
- 查證：2026-11-28
- 對薯記：
  - 今天頁的習慣切換選單（`Shuji/Views/TodayView.swift:125-152`）分兩組：第一組是習慣名稱，目前那個打勾；第二組「加一個」「收起這個習慣」都有圖示，同組一致。破壞性的「收起這個習慣」放在最後，用了 `role: .destructive`。確認方式是 alert（`TodayView.swift:54`），HIG 寫的是下拉選單的破壞性項目用動作表單確認；Adopting Liquid Glass 也寫了，從 iOS 26 起動作表單會從觸發的那顆按鈕長出來。
  - 對答頁右上角的「⋯」（`Shuji/AI/TalkView.swift:124-130`）只有「自己填」「從備份還原」兩項，HIG 建議三項以上，一兩項改用按鈕。這個選單只在第一題出現（`:123`）。
  - 設定列的選單膠囊（`Shuji/Design/DomyKit.swift:281-296`）是 `Menu` 包著 `Picker`，裡面是互斥的選項，接近 HIG 說的 pop-up 按鈕用法。
  - 薯記沒有長按選單（搜尋 `contextMenu` 零筆）。改版如果要加，同一個動作在畫面上要另有入口，準則 3-21 也是這樣要求的。

### 2-4 按鈕大小與間距（Buttons 2025-12-16、Accessibility 2025-06-09）

- 規定（官方）：
  - 按鈕的可點範圍至少要 44×44 點（visionOS 是 60×60）https://developer.apple.com/design/human-interface-guidelines/buttons
  - 無障礙頁的表：iOS 控制元件的預設大小是 44×44 點，最小 28×28 點。間距跟大小一樣重要：有外框的元件周圍留大約 12 點，沒有外框的，在看得見的邊緣外面留大約 24 點 https://developer.apple.com/design/human-interface-guidelines/accessibility
  - 自訂的按鈕一定要有按下去的樣子。
  - 突出的樣式（填色）給最可能被按的那顆，一個畫面一到兩顆就好。幾個選項之間的輕重用樣式區分，不要用大小區分。
  - 破壞性的動作不要設成 primary 角色。
  - 內容層已經很花俏時，按鈕上的字用預設的單色。
  - 玻璃按鈕：系統有 `.glass`、`.glassProminent` 兩種樣式，Apple 建議直接用這兩種，不要自己在按鈕上套玻璃效果（Adopting Liquid Glass）。Liquid Glass 上的顏色要少用；要強調主要動作時，把顏色放在底色，不要放在字或符號上；也不要同時幫好幾顆按鈕的底色上色（Color，2025-12-16 https://developer.apple.com/design/human-interface-guidelines/color ）。
- 查證：2026-11-28
- 對薯記：
  - 尺寸代號：`touch` 44、`button` 52、`buttonCompact` 36、`pickerHeight` 34（`Shared/DomyTokens.swift:30-45`）。
  - 符合：右上角「跳過／復原」膠囊高 44（`Shuji/Views/TodayView.swift:355`）；天數圓鈕看起來高 36，可點範圍有補到 44（`Shuji/Views/Components.swift:397-399`）。
  - 差異：設定列右邊的選單膠囊高 34，上下各加 4，可點高度是 42（`DomyKit.swift:292-295`），比 44 少 2 點，但還在 28 的最低值以上。
  - 天數圓鈕彼此間隔 8（`Components.swift:376`），HIG 建議有外框的元件周圍留大約 12。
  - 準則 3-13 規定主色一個畫面只給一個東西用，跟 HIG「突出的按鈕一到兩顆」同一個方向。
  - 原型要畫玻璃按鈕的話，`.glass` 系列從 iOS 26 起才有，薯記最低支援 iOS 17（`project.pbxproj:397`），要加版本判斷，iOS 17、18 的使用者看到的會是退回的樣式。

### 2-5 玻璃與顏色（Materials 2025-09-09、Color 2025-12-16）

- 規定（官方）：
  - Liquid Glass 只用在控制元件和導覽那一層，不要用在內容層；例外是滑桿、開關這類元件被按住時。自訂元件少用玻璃。清透版只用在照片、影片這種很花的背景上；底下的內容很亮時，考慮加一層 35% 的暗色。
  - 自訂顏色要準備淺色、深色兩組，而且每一組都要有「增強對比」的版本。就算 app 只有一種外觀，也要準備淺深兩組，玻璃才會跟著適應。
  - 對比（Accessibility 頁）：17 點以下的字要 4.5:1，18 點以上或粗體要 3:1。預設顏色就已經達到最低對比的話，可以不另外做增強對比版；沒達到的話，至少在使用者打開「增強對比」時要給高對比配色。
  - 測試（Adopting Liquid Glass）：使用者可以在設定裡選玻璃的樣子，也可以打開減少透明度、減少動態效果，自訂元件在這些設定下都要測過。
- 查證：2026-11-28
- 對薯記：
  - 顏色代號只有淺色、深色兩組，沒有增強對比版本（搜尋 `colorSchemeContrast` 零筆）。準則 3-34 要求用程式算對比，算過、也達標的顏色，照 HIG 可以不另外做；是不是每個顏色都算過，這次沒查。
  - 地瓜、藤、土這些插畫屬於內容層，照 HIG 不該加玻璃。

---

## 三、Dynamic Type 與最大無障礙字級

### 3-1 HIG 的要求（Accessibility 2025-06-09、Typography 2025-12-16、Layout 2026-09-09）

- https://developer.apple.com/design/human-interface-guidelines/accessibility
- https://developer.apple.com/design/human-interface-guidelines/typography
- https://developer.apple.com/design/human-interface-guidelines/layout
- 規定（官方）：
  - 要讓使用者能把字放大，理想上至少放大到 200%（watchOS 是 140%）。可以用 Dynamic Type 做，也可以用 app 自己的字級設定做。
  - iOS 的預設字級是 17 點，最小 11 點。
  - 用系統的文字樣式：系統字型會自動支援 Dynamic Type 和更大的無障礙字級，也會配合「粗體文字」設定。自訂字型要自己做到同樣的效果。
  - 版面要能適應所有字級。HIG 寫的檢查路徑是 Settings > Accessibility > Display & Text Size > Larger Text，打開 Larger Accessibility Text Sizes，確認 app 還好讀（繁中介面上的名稱沒對過）。
  - 有意義的圖示要跟著字一起放大，用 SF Symbols 就會自動放大。
  - 字放大時盡量不要截斷：目標是在最大的無障礙字級下，能看到的有用文字跟一般最大字級時一樣多。捲動區域裡的字不要截斷，除非使用者能點開另一頁看全文。
  - 大字級時要調整版面：橫向排不下的改成上下疊，文字在上、次要的東西在下；多欄的改成少欄。
  - 不管字放到多大，資訊層級都要維持，主要的東西留在上面。
  - Layout：橫排要能改成直排，列高要能長高，原本單行的要能變成多行。
  - Typography 在 2025-12-16 幫規格表的每個文字樣式加了一欄強調字重（medium、semibold、bold、heavy 其中一種）。3-2 那張表只抄了大小和行高，沒抄這一欄。
- 查證：2026-11-28
- 對薯記：
  - 字級都用系統文字樣式（I 筆記第一節第 4 小節；`Shared/DomyTokens.swift:62-74`），會跟著放大。
  - 有鎖上限的只有分頁列（`DomyKit.swift:448`，鎖在 xLarge）。今天頁地瓜上的「按住」用 title1，沒有鎖（`Shuji/Views/HoldButton.swift:295-296`），AX3 時是 48 點，AX5 時是 58 點，又放在固定大小的地瓜裡，會不會擠到要上真機看。
  - 開關句依句子長短，在 title1、title3、headline 之間換（`TodayView.swift:363-370`），大字級時行數會增加很多，也要上真機看。
  - 週報已經有針對無障礙字級的分支（`WeekVineView.swift:121`）。

### 3-2 字級表（HIG Typography，iOS／iPadOS，單位：點，斜線後是行高）

| 樣式 | Large（預設） | xLarge（薯記分頁列上限） | xxxLarge（一般最大） | AX3 | AX5（最大） |
|---|---|---|---|---|---|
| Large Title | 34/41 | 36/43 | 40/48 | 52/61 | 60/70 |
| Title 1 | 28/34 | 30/37 | 34/41 | 48/57 | 58/68 |
| Title 2 | 22/28 | 24/30 | 28/34 | 44/52 | 56/66 |
| Title 3 | 20/25 | 22/28 | 26/32 | 43/51 | 55/65 |
| Headline | 17/22 | 19/24 | 23/29 | 40/48 | 53/62 |
| Body | 17/22 | 19/24 | 23/29 | 40/48 | 53/62 |
| Callout | 16/21 | 18/23 | 22/28 | 38/46 | 51/60 |
| Subhead | 15/20 | 17/22 | 21/28 | 36/43 | 49/58 |
| Footnote | 13/18 | 15/20 | 19/24 | 33/40 | 44/52 |
| Caption 1 | 12/16 | 14/19 | 18/23 | 32/39 | 43/51 |
| Caption 2 | 11/13 | 13/18 | 17/22 | 29/35 | 40/48 |

- 本文 17 點的 200% 是 34 點。AX2 的本文是 33 點，還差 1 點；AX3 是 40 點。所以要說能放大到 200%，本文要撐到 AX3。
- 薯記的本文行高用 26（I 筆記第 79 行），系統是 22，字的大小一樣。
- 查證：2026-11-28

### 3-3 App Store 的「支援較大文字」標籤（App Store Connect 說明）

- https://developer.apple.com/help/app-store-connect/manage-app-accessibility/larger-text-evaluation-criteria/
- https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels/
- 規定（官方）：
  - 這類無障礙標籤目前是自願填寫。Apple 寫之後會改成送審新 app 和更新時必填，會給足夠的準備時間，但沒有給日期。
  - 「常用功能」指 app 的主要功能，再加上第一次打開、登入、購買、設定。這些地方都做得到，才能勾。
  - 較大文字：使用者能把字放大到至少 200%，或放大到系統的最大字級，才能勾。主要畫面的本文放大後不能重疊，也不能截斷到看不懂；如果有截斷，要有別的方式看到同樣的資訊；可以讓字換行。
  - 不一定要用 Dynamic Type，用 app 自己的字級設定、放到同樣大也可以，但 Apple 建議偵測系統設定。
  - 不能拿「縮放」「懸停文字」這些系統輔助功能，當作 app 支援較大文字的證明。
  - 小、中、大、特大四級無障礙字級都要設計，也都要測。
  - 分頁列這類元件不會跟著字級放大，可以用放大內容檢視器補上。
  - 標籤如果填得故意誤導，App Review 可以要求開發者修改（依審查準則 2.3，中繼資料要正確）。
- 查證：2026-11-28
- 對薯記：要勾「支援較大文字」的話，第一次打開（地瓜對答）、購買（付費頁）、設定，加上今天頁按住地瓜、田、週報，都要在 AX3 以上走過一遍。目前不勾也不會被退。

### 3-4 放大內容檢視器（SwiftUI 文件）

- https://developer.apple.com/documentation/swiftui/view/accessibilityshowslargecontentviewer()
- 規定（官方）：`accessibilityShowsLargeContentViewer()`（iOS 15 起）是給放大內容檢視器（Large Content Viewer）用的，只在元件因為設計限制必須保持小尺寸時才用，文件舉的例子就是分頁列的按鈕。用 `dynamicTypeSize(_:)` 鎖了字級的元件，可能就需要它。它不能拿來取代 Dynamic Type。
- 查證：2026-11-28
- 對薯記：分頁列鎖在 xLarge（`DomyKit.swift:448`），卻沒有放大內容檢視器。系統分頁列內建這個功能，自己畫的要自己加在每一格按鈕上（`:421-441`）。這個 API 從 iOS 15 就有，薯記最低支援 iOS 17，不用加版本判斷。

---

## 四、沒查到、要上真機看的

- app 讀不讀得到滑桿目前的值（有沒有對應的環境值）：沒查。
- 自訂底色的半高 sheet 在 iOS 27 上會不會內縮：沒上真機看。
- 薯記（用 Xcode 26 建置、iPhone 只開直式）在 iPhone Duo 上的樣子：沒上真機看。
- iOS 27.1、27.2 有沒有再改玻璃：只看到 9to5Mac 報導 27.2 beta 3 改了 Apple Books 的玻璃設計（2026-10-06，https://9to5mac.com/2026/10/06/ios-27-2-beta-3-heres-everything-new/ ，只看了搜尋結果的摘要），分頁列、sheet、選單的改動沒看到。
- 繁中介面上滑桿兩端的文字，還有「更大的輔助使用字級」的中文名稱：沒對過。
- iOS 27 系統分頁列實際的高度、膠囊尺寸、sheet 內縮幾點：HIG 沒給數字。Apple Design Resources 的 iOS 27 Figma 套件（2026-09-17 發布）裡應該有，這次沒下載。
