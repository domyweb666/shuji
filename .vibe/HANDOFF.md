# Handoff：習慣地瓜 12-13 回饋，分支 work/digua-1213（全做完、CI 綠，等看截圖與多米真機）

> 2026-12-13。repo `E:\習慣地瓜\shuji`，分支 `work/digua-1213`（從 GitHub 的 `work/digua-item2-1210` 開，已 push），沒併 main。2026-12-13 從這個分支出了 TestFlight 1.0（17）（run 49044704668），等多米真機。
> 上一份在 `.vibe/handoff/archive/2026-12-13-before-digua-1213.md`。
> 本機原本留著 12/9 改版會話的未提交檔（內容 ≈ `work/redesign-holdfx`），收進 `git stash`（訊息「2026-12-13 保留…」），沒丟。

## 12-20 支援對話（分支 support-chat，從 work/digua-1213 接著做，沒併 main）
- 設定頁多了「支援對話」，走 `Route.support`。共用那包在 `Shuji/SupportChat/`（跟豆鍵同一份，改要一起改），接線在 `Shuji/App/SupportChatSetup.swift`，代號 `shuji`。
- TestFlight 1.0（18）已上傳（run 50548442988，程式 commit ba31a82）。流程不查 Apple 處理狀態，要到 App Store Connect 的 TestFlight 頁看。
- 編譯、單元測試（run 50545592302）、淺色／深色／最大字級截圖（run 50545593105）都過；雲端上沒按過傳送。
- 真機要測：送一則文字、附一張截圖、官網後台回覆後設定頁出現「1 則新回覆」、點進去看得到回覆、關掉 app 再開還在、沒網路時送出會標沒送出去並能重送。

## 已做完（最後一次 CI run 49038709161 全綠）
1. 設定「我的習慣」右邊不寫字。
2. 藤的根接到地瓜細根根尖（`PotatoArt.rootTip`、VineView 參數 `potatoCenter`），剝開也畫細根。截圖看過，接上了。
3. 記好打勾改綠（`Theme.garden(scheme).leafDark`）。截圖看過。
4. 拿掉系統分頁列，三頁左右滑，底部 `PageDots`（RootView.swift）。
5. 設定頁成就照豆鍵改貼紙：`Shuji/Achievements/`。貼紙圖是 Higgsfield 生的 16 張（造型 A 圓胖橫躺，多米選的，肚子黃色保留），在 `Shuji/Assets.xcassets/Sticker-<id>.imageset`（480px），原圖、生圖紀錄、總覽在 `.uiux/成就貼紙-2026-12-13/正式/`。Higgsfield 剩 1.02 點。
6. 紀錄頁（原「田」）：預計卡縮一條、月曆 A（月格與三個數字同一張卡、點日子跳 `RecordDayCard` 小卡）、分析 B（每週天數直條、三個數字、星期幾與幾點做兩張小圖、週報改直排）。FieldView.swift、FieldReport.swift、ShujiTests/RecordPageTests.swift。
7. 全部習慣頁（原「竹籃」）：方向 B 地瓜收藏卡片（BasketView.swift、BasketCards.swift），之後想養的改換行小籤；app 裡給人看的「竹籃」字樣都改了。
- 設計畫布 https://claude.ai/artifact/1W1pC1UhYpMuYnHV4HxDXa ，多米選：紀錄、全部習慣、月曆 A、分析 B、全部習慣 B。

## 12-13 早上補的（接續會話）
- 截圖看過：紀錄月曆、分析、設定、所有成就都對；沒拿到的貼紙剪影是照貼紙本身輪廓遮的，形狀不同是正常的。
- 截圖測試塞資料會跳「拿到新貼紙」提示條蓋住大標，`makeStore` 改成先收掉（只影響測試）。
- 補全部習慣頁截圖 `Basket-All`（CI 49042407865 綠，看過）（`RouteView(route: .basket)`，兩顆挖好的＋兩顆在長＋三個之後想養的）。
- 已回報多米：跟畫布不同的地方（全部習慣用小導覽標題、分析 B 拿掉開始四問折線與平日週末比較、週報直排）。

## 下一步
1. 等多米真機測 1.0（17）（看下面 5），並回答 3、4。
3. 還沒統一的字：UnfinishedSheet「排進排隊」「會收進種到一半的」、Store「已經在排隊了。」，畫布改叫「之後想養的／先停下來的」，等多米說要不要改。
4. 貼紙自評還不夠好的 5 張（review1、node365、return5、estimate、skipReason），重生要再買點數，先問多米。
5. 真機要看：左右滑換頁、設定頁貼紙那排橫滑會不會搶換頁、紀錄頁點日子小卡、根線。
6. 1.0（17）已出（2026-12-13）。下一版一樣 `gh workflow run testflight.yml --ref <分支>`，建置編號自動用 run 編號。

## 坑
- 子代理盲寫 Swift 容易撞名（這次 FieldView 的 private DaySheet 撞 Sheets.swift 的 DaySheet）。推之前跑：`grep -rhoE "^(private |fileprivate )?(struct|enum|class) [A-Za-z0-9_]+" Shuji Shared --include=*.swift | awk '{print $NF}' | sort | uniq -d`。
- 截圖測試直接塞 state 要先 `store.syncAchievements()`（makeStore 已加）。
- 非 main 分支 push 不跑 CI，要 `gh workflow run ios.yml --ref work/digua-1213`；等結果用 `gh run watch <id> --interval 120`。
- 編譯錯誤在 log 的「Testing failed:」下面一行，不在 error: 開頭的行。
