# Handoff：習慣地瓜，史萊姆第一批出 TestFlight，第二批等多米選

> 更新時間：2026-12-22。repo `E:\習慣地瓜\shuji`，分支 `work/slime-1221`（從 `work/feel-1220` 開），都沒併 main。
> 上一份：`.vibe/handoff/archive/2026-12-21-slime-coded.md`。

## 現在的狀態
- 第一批「孵育加家譜」：雲端編譯與測試全綠（run 50662530585），十二張截圖 12-22 逐張看過，沒有要修的。
- TestFlight 1.0（20）：12-22 從 `work/slime-1221` 觸發，run 50893691175。**接手時先確認這個 run 是綠的**：`gh run view 50893691175 --json status,conclusion`。
- 遊戲化後續規劃：`docs/遊戲化規劃-2026-12-22.md`（還沒提交時先提交，只 add 這一個檔和 HANDOFF）。裡面有 GamRef 的研究結果、迴圈合約、第二三批內容。

## ⏭️ 下一步
1. 等多米真機看 1.0（20）。
2. 等多米回答規劃檔第五節的四題，答完才動第二批（農場與每月問一句）。
3. 第二批動工前先讀竹籃每週問一句的程式（`Logic.swift` 的 `reviewPending` 附近），確認跟每月問居民怎麼並存。

## 🚧 等多米
- 農場做成一片地（建議）還是五區。
- 露水和擴建砍掉（建議砍）。
- 史萊姆開著時，竹籃每週問那句讓位給每月問居民（建議）。
- 12-21 留下的數值題：週末固定不做的人一年畢業 0 隻（`reviewPending` 門檻 6 → 4 天，`quickDays` 77 → 70）；鉛筆配件幾乎拿不到；花紋 61% 會滿 6 朵。
- 1.0（19）、1.0（20）真機回饋。
- 12-13 留下的：「排進排隊」等字要不要統一；5 張貼紙要不要買點數重生。

## 看截圖時記下的
- 總表裡湯圓臉中間有一塊灰影，是捏捏史萊姆原圖的芝麻餡透出來，不是拍壞。多米如果覺得髒再換圖。
- 開關關掉那張跟 12-20 的今天頁一樣。

## GamRef（2026-12-22 第一次用）
- 做法文件（`list_skills`／`get_skill`）和找對照畫面（`search_games`、`list_game_screens`、`get_screen_image`）有用。
- `plan_ui_kit` 和素材生成對薯記不合：給的是橫版戰鬥寵物、Cocos／Unity 的色票、金框遊戲皮。不要用它出薯記的畫面或素材。
- 對照畫面：Livly Island（寵物住一座島）、Amaru（回來帶小禮）、陰陽師妖怪屋。

## 坑
- 提交只 add 自己的檔，不用 `commit -a`；`.claude/` 不提交。`git stash` 有一份 12-13 的舊檔，不要動。
- 這台沒有 Swift 編譯器，只能靠雲端編。非 main 分支 push 不會自動跑，要手動 `gh workflow run`。
- TestFlight 的版號是 workflow 的第幾次執行（`github.run_number`），下一次是 21。
- 截圖測試的假紀錄時區要用 `TimeZone.current`（`comeBack`），不然「回來」不算。
- `gh run watch` 要加 `--interval 120`。
