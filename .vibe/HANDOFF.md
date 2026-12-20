# Handoff：習慣地瓜，手感六點 CI 綠，TestFlight 1.0（19）已上傳

> 產出時間：2026-12-20（上下文到交接線，自動交接）
> repo `E:\習慣地瓜\shuji`，分支 `work/feel-1220`（已 push）。分支順序：`work/digua-1213` → `support-chat` → `work/update-notice-1220` → `work/feel-1220`，都沒併 main。
> 較細的舊紀錄：`.vibe/handoff/archive/2026-12-20-feel-before-ci.md`（手感、更新提示、支援對話、12-13 回饋的細節與坑）。

## ✅ 這次完成了什麼
- 更新提示模組：`Shuji/UpdateNotice/`，整包從茄記搬來。CI run 50574193364 綠，截圖看過。
- 手感六點：commit 0758880，已 push，CI 綠。

## ⏭️ 下一步從哪繼續
1. CI run 50583561594（322b148）全綠，337 個測試過。`Feel-Hold`、`Feel-Done-Dark`、`Feel-Pull`、`Main`、`Today-Done`、`Sheet-Review` 看過都對。
2. TestFlight 1.0（19）已上傳成功（run 50585301646，程式 commit 0d4ffce）。不要再觸發。
3. 開花截圖：前兩次沒有花，原因是假紀錄寫台北時區、雲端模擬器是別的時區，漏掉那天被當成「時區跳過日」。已改測試（`comeBack`），重跑後看 `Feel-Bloom`、`Feel-Bloom-Full`。
4. 回報多米：build 號、真機要測什麼、替他決定了什麼。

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
- [ ] A：CI 已綠，剩開花兩張截圖要看｜三個工作全綠、四張截圖正常｜上面那幾個檔｜無
- [ ] B：出 TestFlight 並回報｜上傳成功、有 build 號｜`.vibe/HANDOFF.md`｜依賴 A

## 坑
- repo 是公開的，新分支第一次推之前先問多米（這條已經問過）。
- 提交只 add 自己的檔，不用 `commit -a`；`.claude/` 不提交。
- `git stash` 裡有一份 12-13 留的舊檔，不要動。
