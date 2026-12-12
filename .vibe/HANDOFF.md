# Handoff：習慣地瓜 12-13 回饋，分支 work/digua-1213（全做完、CI 綠，等看截圖與多米真機）

> 2026-12-13。repo `E:\習慣地瓜\shuji`，分支 `work/digua-1213`（從 GitHub 的 `work/digua-item2-1210` 開，已 push），沒併 main、沒出 TestFlight。
> 上一份在 `.vibe/handoff/archive/2026-12-13-before-digua-1213.md`。
> 本機原本留著 12/9 改版會話的未提交檔（內容 ≈ `work/redesign-holdfx`），收進 `git stash`（訊息「2026-12-13 保留…」），沒丟。

## 已做完（最後一次 CI run 49038709161 全綠）
1. 設定「我的習慣」右邊不寫字。
2. 藤的根接到地瓜細根根尖（`PotatoArt.rootTip`、VineView 參數 `potatoCenter`），剝開也畫細根。截圖看過，接上了。
3. 記好打勾改綠（`Theme.garden(scheme).leafDark`）。截圖看過。
4. 拿掉系統分頁列，三頁左右滑，底部 `PageDots`（RootView.swift）。
5. 設定頁成就照豆鍵改貼紙：`Shuji/Achievements/`。貼紙圖是 Higgsfield 生的 16 張（造型 A 圓胖橫躺，多米選的，肚子黃色保留），在 `Shuji/Assets.xcassets/Sticker-<id>.imageset`（480px），原圖、生圖紀錄、總覽在 `.uiux/成就貼紙-2026-12-13/正式/`。Higgsfield 剩 1.02 點。
6. 紀錄頁（原「田」）：預計卡縮一條、月曆 A（月格與三個數字同一張卡、點日子跳 `RecordDayCard` 小卡）、分析 B（每週天數直條、三個數字、星期幾與幾點做兩張小圖、週報改直排）。FieldView.swift、FieldReport.swift、ShujiTests/RecordPageTests.swift。
7. 全部習慣頁（原「竹籃」）：方向 B 地瓜收藏卡片（BasketView.swift、BasketCards.swift），之後想養的改換行小籤；app 裡給人看的「竹籃」字樣都改了。
- 設計畫布 https://claude.ai/artifact/1W1pC1UhYpMuYnHV4HxDXa ，多米選：紀錄、全部習慣、月曆 A、分析 B、全部習慣 B。

## 下一步
1. 看最後一輪截圖（還沒看）：`gh run download 49038709161 -n screenshots -D <scratchpad>`，重點 Settings-Main、Achievements-All、Field-Calendar、Field-Analysis。全部習慣頁沒有截圖測試，要的話在 ShujiTests/ScreenshotTests.swift 加一個（`NavigationStack { BasketView() }`）。
2. 跟多米回報上一段沒講的：紀錄頁與全部習慣頁的截圖、跟畫布不同的地方（全部習慣用小導覽標題不是大標；分析 B 拿掉了開始四問折線與平日週末比較；週報改直排列在稽核上面）。
3. 還沒統一的字：UnfinishedSheet「排進排隊」「會收進種到一半的」、Store「已經在排隊了。」，畫布改叫「之後想養的／先停下來的」，等多米說要不要改。
4. 貼紙自評還不夠好的 5 張（review1、node365、return5、estimate、skipReason），重生要再買點數，先問多米。
5. 真機要看：左右滑換頁、設定頁貼紙那排橫滑會不會搶換頁、紀錄頁點日子小卡、根線。
6. 多米說要才出 TestFlight：`gh workflow run testflight.yml --ref work/digua-1213`。

## 坑
- 子代理盲寫 Swift 容易撞名（這次 FieldView 的 private DaySheet 撞 Sheets.swift 的 DaySheet）。推之前跑：`grep -rhoE "^(private |fileprivate )?(struct|enum|class) [A-Za-z0-9_]+" Shuji Shared --include=*.swift | awk '{print $NF}' | sort | uniq -d`。
- 截圖測試直接塞 state 要先 `store.syncAchievements()`（makeStore 已加）。
- 非 main 分支 push 不跑 CI，要 `gh workflow run ios.yml --ref work/digua-1213`；等結果用 `gh run watch <id> --interval 120`。
- 編譯錯誤在 log 的「Testing failed:」下面一行，不在 error: 開頭的行。
