# Handoff：習慣地瓜，方向改成史萊姆為主，畫布等多米選

> 更新時間：2026-12-22。repo `E:\習慣地瓜\shuji`，分支 `work/slime-1221`，都沒併 main。
> 上一份：`.vibe/handoff/archive/2026-12-22-before-batch3.md`。

## 多米 2026-12-22 說的
「我要把我最開始的點子（蕃薯地瓜生成）打掉，完全以新玩法為主（史萊姆養成習慣，也許地瓜是作為食物），所以我需要你重新規劃。」
接著說：「先畫畫布給我看今天頁、畢業頁、農場。」

## 現在的狀態
- TestFlight 1.0（21）上傳成功（run 50909102446），含第一、二批。等多米真機。
- 第三批（苗圃捏一捏、農場回來的小花）寫完、提交、已推（a062b0c 之後那一筆）。史萊姆三批在新方向下都留用。雲端 run 50913038733 交接時 build-and-test 還在跑，另外兩個工作綠。**還沒看 Farm、Farm-Dark 截圖。**沒出 TestFlight。
- 重新規劃：`docs/史萊姆為主-重新規劃-2026-12-22.md`（舊的每一塊換成什麼、今天頁三種餵法、三頁怎麼排、名字、迴圈合約、分四批、五個要多米決定的題目）。
- 畫布：https://claude.ai/artifact/9PDb67cZdiG1FNqYwXYMa1 六張畫板（今天頁 A 按住下面的地瓜、A 餵完、B 按住牠、C 拖給牠、畢業頁、農場）。產生器與本機預覽在 `.uiux/史萊姆為主-2026-12-22/`（`python gen_canvas.py <預覽輸出資料夾>`，畫板檔輸出在腳本旁的 `canvas/project/`）。
- 地瓜比喻嵌多深的盤點結果寫在重新規劃文件的表格與「會踩到的地方」；重點：畢業現在綁 `Store.dig()`、`settings.slimeOn` 七處判斷、存檔鍵 `basket`／`justDug`／`planted` 不要改名。

## ⏭️ 下一步
1. 確認 run 50913038733：`gh run view 50913038733 --json status,conclusion`。紅了看 `--log-failed`（子代理標了沒把握的五處，在 `NurseryView.swift` 的手勢與 `FarmView` 的 Canvas）。綠了下載截圖看 Farm、Farm-Dark 的花（淺色可能太淡，換 `flowerPetalSmall`）。
2. 等多米看畫布回答（下面五題）。答完才動今天頁，照重新規劃文件的第一批。
3. 第一批動工前先把規格寫成 `docs/史萊姆為主-第一批規格.md`，子代理寫，主對話提交、推、跑雲端、看截圖。

## 🚧 等多米
- 今天頁怎麼餵：A 按住下面的地瓜（我建議）、B 按住牠、C 拖過去。
- 三頁怎麼排：A 農場｜今天｜紀錄，設定收到右上角（我建議）、B 不動。
- 名字：A 留「薯記」換圖示（我建議）、B 改名。
- 16 張貼紙重生成史萊姆版要買 Higgsfield 點數（剩 1.02），或先用程式畫的頂著。
- 第三批要不要出 TestFlight 1.0（22）（新方向定了以後，這版可能直接跳過）。
- 舊題還在：1.0（19）到（21）真機回饋；數值題（週末不做的人一年畢業 0 隻）。

## 新方向的底線（寫程式時守住）
- 沒餵的日子牠不餓、不瘦、不走。不做飢餓、死亡、貨幣、抽蛋、連續天數。
- 習慣追蹤的算法（Ledger、三訊號、四問、回來、放手、排隊）不動，只換畫面與說法。
- 「節」這個字跟著藤走，要換成「顆」或「次」。

## 坑
- 提交只 add 自己的檔，不用 `commit -a`；`.claude/` 不提交。`git stash` 有一份 12-13 的舊檔，不要動。
- 這台沒有 Swift 編譯器，只能靠雲端編。非 main 分支 push 不會自動跑，要手動 `gh workflow run ios.yml --ref work/slime-1221`。
- TestFlight 的版號是 workflow 的第幾次執行，下一次是 22。
- `gh run watch` 要加 `--interval 120`。build-and-test 顯示 cancelled 是沒排到 macOS 機器，`gh run rerun <id> --failed`。
- 內建瀏覽器沒登入 claude.ai，看不到畫布；要自己檢查就開 `.uiux/史萊姆為主-2026-12-22/preview.html`。
- GamRef 的 `plan_ui_kit` 與素材生成對薯記不合，只用做法文件與對照畫面。
