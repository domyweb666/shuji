# Handoff：習慣地瓜，史萊姆（孵育加家譜）進行中

> 更新時間：2026-12-21。repo `E:\習慣地瓜\shuji`，分支 `work/slime-1221`（從 `work/feel-1220` 開），都沒併 main。
> 上一份：`.vibe/handoff/archive/2026-12-21-slime-before.md`（手感六點、更新提示、TestFlight 1.0（19）真機要測的清單）。

## 多米 2026-12-21 說的
- 遊戲層先做「孵育加家譜」。史萊姆用 `E:\捏捏史萊姆` 裡的。
- `work/slime-1221` 可以推上 GitHub（repo 公開，圖跟著公開也可以）。不併 main。
- 雲端測試全過、截圖看過，就直接出 TestFlight 1.0（20），不用再問。

## 規格與素材
- `docs/史萊姆-規格.md`：全部定案都在這份。跟設計稿不同的地方以它為準。
- 十隻身體圖在 `Shuji/Assets.xcassets/Slime-*.imageset`，用 `tools/slime/capture.py` 從捏捏史萊姆網頁版 v2.68 拍的（白底、黑底相減得到透明底）。布丁用亂數種子 123、600 格那張，其他是 5000、240 格。捏捏史萊姆那邊只讀，不准改。

## 🧩 剩下的工作
- [x] A：核心、測試、一年模擬（`Shuji/Core/Slime.swift`、`Models.swift`、`Store.swift`、`ShujiTests/SlimeTests.swift`、`tools/slime/sim.mjs`、`docs/史萊姆-數值模擬.md`）｜子代理做
- [x] B：畫面（`SlimeArt.swift`、`NurseryView.swift`、`SlimeFamilyView.swift`、`TodayView.swift`、`RootView.swift`、`SettingsView.swift`、`ScreenshotTests.swift`）｜子代理做
- [ ] C：已推上去，完整的 run 是 50662406200（核心先編的那次是 50662237377）。有編譯錯誤就修，修完再跑
- [ ] D：下載截圖（`gh run download <run> -n screenshots`）逐張看：間距、深淺色、開關關掉跟之前一樣
- [ ] E：`gh workflow run testflight.yml --ref work/slime-1221`，確認建置號
- [ ] F：回報，附模擬表；數值等多米看過再定

## 🚧 等多米
- 1.0（19）真機回饋。
- 史萊姆數值（模擬表）；五個農場區域是第二批，沒做。
- 週末固定不做的人一年畢業 0 隻：漏記讓四問延後，下次離不到 6 天就不問，變兩週一次，湊不齊 21 天內三次。改 `Logic.swift` 的 `reviewPending` 門檻 6 → 4 天，模擬變一年 4.6 隻，`quickDays` 要跟著 77 → 70。這是 app 原本就有的規則，沒動，等多米決定。
- 鉛筆配件幾乎拿不到（時機選項沒有提到公司的句子）、花紋 61% 會滿 6 朵，可改成回來 3 次一朵。沒動。
- 12-13 留下的：「排進排隊」等字要不要統一；5 張貼紙要不要買點數重生。

## 坑
- 提交只 add 自己的檔，不用 `commit -a`；`.claude/` 不提交。`git stash` 有一份 12-13 的舊檔，不要動。
- 這台沒有 Swift 編譯器，只能靠雲端編。非 main 分支 push 不會自動跑，要手動 `gh workflow run`。
- 截圖測試的假紀錄時區要用 `TimeZone.current`（`comeBack`），不然「回來」不算。
