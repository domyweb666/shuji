# Handoff：習慣地瓜，更新提示＋手感六點做完，TestFlight 1.0（19）等多米真機

> 產出時間：2026-12-20（上下文到交接線，自動交接）
> repo `E:\習慣地瓜\shuji`，分支 `work/feel-1220`（已 push）。分支順序：`work/digua-1213` → `support-chat` → `work/update-notice-1220` → `work/feel-1220`，都沒併 main。
> 較細的舊紀錄：`.vibe/handoff/archive/2026-12-20-feel-before-ci.md`（手感、更新提示、支援對話、12-13 回饋的細節與坑）。

## ✅ 這次完成了什麼
- 更新提示模組：`Shuji/UpdateNotice/`，整包從茄記搬來。CI run 50574193364 綠，截圖看過。
- 手感六點：commit 0758880，已 push，CI 綠。

## ⏭️ 下一步從哪繼續
1. 等多米真機測 1.0（19）（run 50585301646 上傳成功，程式 commit 0d4ffce）。之後的提交只改截圖測試和這份檔。
2. 多米回報問題就從 `work/feel-1220` 接著修。
3. 都沒問題，問多米要不要把這條分支併進 main（main 的程式停在 11/27）。
4. CI run 50587295535 全綠，338 個測試過，手感五張截圖都看過（含開花全開、收回）。

## 📌 關鍵決策
- 每個動作最多震一次：按下去那一下、回來開花那一下都拿掉，三段漸強算同一次。
- 「啵」在按滿那一刻響，不等放開。
- 烤好剝開和綠勾是多米之前選的，留著，「明天見」加在旁邊。
- 「挖地瓜」按鈕只在開了讀屏或切換控制時出現。
- 更新提示卡片放上面，下面是要按住的地瓜。`WhatsNew.swift` 先空著，1.0 沒上架過。

## 🚧 待決定（等多米）
- 遊戲層（史萊姆農場）：`docs/handoff/gamified-changes.md`，沒定案，動工前先問做哪幾項。
- 12-13 留下的：「排進排隊」等字要不要統一；5 張貼紙要不要買點數重生。

## 📱 真機要測（回報時給多米）
- 三段震動強弱；左右滑換頁有沒有被影響；拔地瓜時卡片會不會跟著動；四問橫滑和直捲；記過再點會晃。
- 更新提示三顆測試鈕（設定頁最下面）；飛航模式啟動沒有錯誤；刪掉重裝第一次開不跳新功能頁。
- 支援對話：送一則、附截圖、後台回覆後出現「1 則新回覆」。

## 📂 重要檔案
- `Shuji/Core/FeelMath.swift`、`Shuji/Views/Tendril.swift`、`PullPotato.swift`、`HoldButton.swift`、`VineView.swift`、`WeekView.swift`（SevenCells）
- `ShujiTests/FeelTests.swift`、`ShujiTests/ScreenshotTests.swift`

## 🧩 剩下的工作
- [x] A：CI 綠、截圖看完
- [x] B：TestFlight 1.0（19）已上傳並回報
- [ ] C：真機回饋修正｜多米說可以｜看回饋｜等多米
- [ ] D：遊戲層｜多米先定做哪幾項｜未定｜等多米

## 坑
- repo 是公開的，新分支第一次推之前先問多米（這條已經問過）。
- 提交只 add 自己的檔，不用 `commit -a`；`.claude/` 不提交。
- `git stash` 裡有一份 12-13 留的舊檔，不要動。
- 截圖測試的假紀錄時區是台北，雲端模擬器不是：要測「回來」得先換成 `TimeZone.current`（`comeBack`），不然漏掉那天會被當成時區跳過日。
