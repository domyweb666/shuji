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

## ⏭️ 下一步從哪繼續
1. 看 run 50662406200（程式 commit 是「史萊姆畫面」那筆，完整編譯＋測試＋截圖）。紅的就照錯誤修；綠的先下載截圖看。
   - 看錯誤：`gh run view 50662406200 --log-failed | grep -E "error:|failed"`
   - 截圖：`gh run download 50662406200 -n screenshots -D <暫存資料夾>`
2. 本機比遠端多兩筆還沒推：handoff，和 `aa7d2e6`（苗圃進度條對著成體 45 節走）。推上去再跑一次 `gh workflow run ios.yml --ref work/slime-1221`，拿最後那次的截圖驗收。
3. 截圖逐張看：Slime-Today、Slime-Today-Dark、Slime-Today-Done、Slime-Egg、Slime-Nursery、Slime-Nursery-Dark、Slime-Family、Slime-Family-One、Slime-Dug、Slime-Off、Slime-Sheet，加上 Settings-Main。看間距（8／12／24）、深淺色、Slime-Off 跟 12-20 的 Main 一樣。
4. 全綠、圖看過，直接出 TestFlight（多米已同意）：`gh workflow run testflight.yml --ref work/slime-1221`，確認是 1.0（20）。
5. 回報多米：附截圖、`docs/史萊姆-數值模擬.md` 的重點，再問「等多米」那幾題。

## 🧩 剩下的工作
- [x] A：核心、測試、一年模擬（寫完，還沒確認編得過）
- [x] B：畫面（寫完，還沒確認編得過）
- [ ] C：雲端編譯與測試全綠｜看上面第 1、2 步｜主對話
- [ ] D：截圖逐張看過，有問題就修｜主對話
- [ ] E：TestFlight 1.0（20）｜主對話
- [ ] F：回報與提問｜主對話

## 編譯紅了先看這幾處
- `SlimeFigure` 同時是 `View` 和 `Equatable`，可能有隔離警告。擋住就把 `Equatable` 和 `.equatable()` 一起拿掉，畫面不變。
- `Slime.swift` 的 `why` 屬性跟 `why(days:)` 同名；`SlimeTests.testFlowersComeFromReturns` 裡帶 nil 的元組陣列。
- `SlimeSpot` 建構式的結尾閉包。

## 做的時候定的小事（回報時講一句）
- 自動繼承挑那隻自己新長出來的那一種，一代多帶一種；選過的那一籤一定亮著。
- 史萊姆畫在藤後面，點的按鈕另外疊在前面；平常 20fps，低電量停。
- 記好之後打盹；苗圃不寫分數和門檻。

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
