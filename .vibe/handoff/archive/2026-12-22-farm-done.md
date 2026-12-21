# Handoff：習慣地瓜，史萊姆第二批（農場）寫完全綠，等多米說要不要出 TestFlight

> 更新時間：2026-12-22。repo `E:\習慣地瓜\shuji`，分支 `work/slime-1221`（從 `work/feel-1220` 開），都沒併 main。
> 上一份：`.vibe/handoff/archive/2026-12-21-slime-coded.md`。

## 現在的狀態
- 第一批「孵育加家譜」：TestFlight 1.0（20）已上傳（run 50893691175，綠），等多米真機。
- 第二批「農場與每月問一句」：多米 12-22 說照建議做。規格 `docs/史萊姆-農場-規格.md`。程式寫完，雲端編譯與測試全綠（run 50903990297），Farm、Farm-Dark、Farm-Empty、Farm-Ask、Slime-Family 截圖看過。**還沒出 TestFlight**（第二批沒有問過多米，出之前先問；下一個版號是 21）。
- 後續規劃：`docs/遊戲化規劃-2026-12-22.md`。

## 第二批做了什麼
- 畢業的史萊姆住農場（家譜最下面「去農場」），一片地，腳下那塊地的顏色看習慣類型（草原、森林、月之丘、池塘、花園）。
- 每月問一句沿用 `AutoAsk.basket` 和 `checks`，存檔格式沒變。史萊姆開著、那顆是居民：30 天後才問、每隻隔 30 天、卡上畫史萊姆；其他照舊 14／7 天畫地瓜。農場裡可以問的那隻名字旁有小圓點，點了也能答。
- 答「最近掉了，想重新種」一次就排到之後想養的最前面，農場裡打盹、寫「等著重新種」。
- 重新種回來的多一個「二次發芽」小籤（苗圃、家譜）。身上沒有多畫東西。
- 新檔：`Shuji/Core/SlimeFarm.swift`、`Shuji/Views/FarmView.swift`、`ShujiTests/SlimeFarmTests.swift`。

## 跟規格字面不同的兩處（回報多米時講）
- 剛挖出來、還沒按「種下一個」那一刻就算居民。
- 農場裡「可以問」不要求現在有在種的習慣；自動跳卡那邊還是要有。

## ⏭️ 下一步
1. 問多米第二批要不要出 TestFlight 1.0（21）：`gh workflow run testflight.yml --ref work/slime-1221`。
2. 等真機回饋。
3. 第三批（捏一捏、回來的小禮）等多米說。

## 🚧 等多米
- 第二批要不要出 TestFlight。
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
- 雲端的 build-and-test 偶爾排不到 macOS 機器會顯示 cancelled（整次算 failure），不是程式錯，`gh run rerun <id> --failed` 重跑。
