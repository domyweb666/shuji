# Handoff：習慣地瓜，1.0（21）上傳中，第三批（捏一捏、回來的小花）還沒動工

> 更新時間：2026-12-22 晚。repo `E:\習慣地瓜\shuji`，分支 `work/slime-1221`（a3882ba 之後只有這份 handoff），都沒併 main。
> 上一份：`.vibe/handoff/archive/2026-12-22-farm-done.md`。這次是上下文滿了自動交接。

## 多米 2026-12-22 最後說的
「出 1.0（21），第三批也一起做」。我的理解：第二批先出 1.0（21）（已觸發），第三批接著做；第三批做完要不要出 1.0（22）還沒問過，出之前先問。

## 現在的狀態
- 第一批「孵育加家譜」：TestFlight 1.0（20）已上傳，等多米真機。
- 第二批「農場與每月問一句」：雲端全綠（run 50903990297），截圖看過。**TestFlight 1.0（21）已觸發，run 50909102446，交接時還在跑**。
- 第三批：一行都還沒寫，規格也還沒寫，下面是定好的做法。

## ⏭️ 下一步從哪繼續
1. 確認 1.0（21）：`gh run view 50909102446 --json status,conclusion`。綠了回報多米；紅了看 `--log-failed`。build 那個工作顯示 cancelled 是沒排到 macOS 機器，`gh run rerun 50909102446 --failed`。
2. 做第三批（下面），交給一個子代理從核心寫到截圖測試，主對話只管提交、推、跑雲端、看截圖。
3. 推上去 `gh workflow run ios.yml --ref work/slime-1221`，全綠後下載截圖看 Farm、Farm-Dark。
4. 回報多米，問要不要出 1.0（22）。

## 第三批要做的（多米點過頭的範圍：`docs/遊戲化規劃-2026-12-22.md` 第四節）
先把這段寫進 `docs/史萊姆-農場-規格.md` 最後面當第三批規格，再動工。

### 捏一捏
- 苗圃（`Shuji/Views/NurseryView.swift`）大卡裡那隻可以按住捏：手指按著拖，身體跟著壓扁、拉寬，底貼著土不動；放開彈回來（`Feel.open`）。
- 純好玩，不給任何東西、不記次數、不存檔。
- 按下去那一下最多震一次（用現有的 `Haptic`，跟著 app 的震動開關）；不出聲。減少動態時不變形。
- 壓多扁的算法寫成純函式放 `Shuji/Core/FeelMath.swift`（拖多遠 → x、y 倍率，有上下限），加單元測試。
- 手感參考 `E:\捏捏史萊姆`（只讀，不准改）。
- 不擋「看家譜」和捲動：手勢只掛在史萊姆身上。

### 回來的小禮
- 停了一陣子再回來記的那一節（`Ledger.isReturn`），農場多一朵花當裝飾。花不能換東西。
- 核心：`Shuji/Core/SlimeFarm.swift` 加 `func farmFlowers(today: DayKey) -> Int`，把家譜上每一隻（在養的加畢業的）回來的次數加起來。`Slime.swift` 的 `slimeLedger` 是 private，要用就拿掉 private。
- 畫面：`FarmView` 大卡最下面一排小花，最多畫 12 朵，位置固定不亂數；顏色用 `Theme.garden(scheme).flowerPetal`／`flowerCore`。0 朵就不畫。讀屏念「花 N 朵」。不放說明文字。
- 測試：`ShujiTests/SlimeFarmTests.swift` 加 `farmFlowers`；截圖 Farm、Farm-Dark 會多那排花。

### 一樣的規矩
- 開關關掉什麼都不出現。沒有隨機、貨幣、倒退。
- 畫面只用 Domy 代號，`node tools/check-ui-tokens.mjs` 要過；間距 8／12／20。
- 這台沒有 Swift 編譯器，子代理用到的既有 API 都要先 Grep 確認。

## 第二批跟規格字面不同的兩處（已跟多米講過）
- 剛挖出來、還沒按「種下一個」那一刻就算居民。
- 農場裡「可以問」不要求現在有在種的習慣；自動跳卡那邊還是要有。

## 🚧 等多米
- 第三批做完要不要出 1.0（22）。
- 「二次發芽」要不要畫在史萊姆身上（現在只有小籤）。
- 花園那塊粉色的地沒有截圖看過，可能跟卡片底色太近。
- 12-21 留下的數值題：週末固定不做的人一年畢業 0 隻（`reviewPending` 門檻 6 → 4 天，`quickDays` 77 → 70）；鉛筆配件幾乎拿不到；花紋 61% 會滿 6 朵。
- 1.0（19）、（20）、（21）真機回饋。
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
- TestFlight 的版號是 workflow 的第幾次執行（`github.run_number`），下一次是 22。
- 截圖測試的假紀錄時區要用 `TimeZone.current`（`comeBack`），不然「回來」不算。
- `gh run watch` 要加 `--interval 120`。
- 雲端的 build-and-test 偶爾排不到 macOS 機器會顯示 cancelled（整次算 failure），不是程式錯，`gh run rerun <id> --failed` 重跑。
