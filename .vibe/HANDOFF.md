# Handoff：UI 改版十項做進分支 work/redesign-1209，還沒 push、沒編譯過

> 2026-12-09 晚上。repo `E:\習慣地瓜\shuji`，分支 `work/redesign-1209`（從 main e92483a 開，只在本機）。
> 依據：`.uiux/改版研究-2026-11-28/03-改善項目.md`、`00-交付報告.md`，畫布 https://claude.ai/artifact/51bhK5xK1gwND82BRP99Ao 。多米定的：回來卡 A，其他照報告推薦。
> 上一份（研究那段）在 `.vibe/handoff/archive/2026-12-09-uiux-research.md`；app 開發的上一份在 `.vibe/handoff/archive/2026-11-28-app-before-uiux-research.md`。

## 做完的（每片一個 commit）

| commit | 內容 | 對應項目 |
|---|---|---|
| 4b32900 | 研究檔收進 repo | |
| b9d1bef | 彈出卡兩種高度、拿掉把手、頂列圓鈕 RoundIconButton、Garden 角色代號、inputBorder、停用字 fg2、AccentColor 梅紫、小籤可點 44、tel 連結、zh-Hant、VeggieKit 1.0.2、ContrastTests | 7、9、10 |
| 297d152 | 田頂端（竹籃膠囊、分段控制、習慣名）、月格八種狀態、月格下矮卡、直條、週卡、週報比例、四問整頁與七格 | 4、8、5-7、9-3、10-6 |
| 7844435 | 提示條帶復原、收起不問直接做、今天頁空狀態、記好才問、一次一張、回來卡 A、多習慣切換列與選單、提醒／小工具／Siri 各跟各的、每天提醒、鬆土 A、放手兩行 | 1、3、5、9-6、10-1、10-2 |
| ce70446 | 對答：自己填常駐、字帶過去、「⋯」、頂列取消與上一步、同意頁卡內換頁、等 AI 三個空框與出口、偏題只退一步、進度一點一步、錯誤分三句、取消鈕 | 2、6 |
| e06d4cd | HoldButton：外圈不透明深土、深色跳過與放手描邊、「按住」封頂 xxxLarge | 9-2、10-1、10-2 |
| ad0f41c | 整合修正（拿掉對 HoldFX 的依賴等） | |
| 170d87f | CI 拍 12 張改版截圖、上傳 artifact `screenshots`、`docs/改版截圖對照-2026-12-09.md` | |

測試新增：RedesignTodayTests、TalkFlowTests、ContrastTests、ScreenshotTests；FieldReportTests、WeekReviewTests、CoreTests.testAutoAsk、HabitEstimateTests 照新規格改。`node tools/check-ui-tokens.mjs` 全過（檢查器多兩條：插畫色跟介面色不准混用）。

## 還沒做的

1. 本機沒有 Swift 編譯器，整條分支一次都沒編譯過。下一步：多米點頭後 `git push -u origin work/redesign-1209`，再 `gh workflow run ios.yml --ref work/redesign-1209`（repo 是 PUBLIC）。編不過就照錯誤修，同一條分支重推。
2. CI 綠了以後下載 artifact `screenshots`，照 `docs/改版截圖對照-2026-12-09.md` 一張張對畫布，填「對過了沒」那欄。
3. 沒做：第 10 項第 8 點中性色冷暖收一組（要回 domy-design 的 tokens.json 改再產生）；沒有名稱的舊習慣沒遷移（舊存檔沒存第一步打的那句，照舊用最小一步）；鬆土裡土粒密度減半（土粒畫在 VineView）。

## 代決（照最保守、最好改回來的選）

- 回來卡 A 漏兩天以上的標題拿掉「你回來了」，只留「那幾天是？」，避免跟肉心撞字；漏一天答「有做」後肉心的「你回來了」會消失。
- 今天頁「復原」只在撤掉記好的那一節時出「撤掉這一節了／還原」，撤掉跳過不出。
- 首次設定以外的對答第 1 步不放小字（研究檔沒給別的字）。
- 沒網路那句寫「現在沒網路，你先自己填，等一下再試。」，要多米看措辭。
- 月格下矮卡在已記的日子留「復原」（原本點一天那張卡就有）。
- 四問七格讀屏上下滑只移動、點兩下才選定，免得一滑就跳題。
- 等 AI 時地瓜固定 150，沒照畫布放大到 180，免得答案回來版面跳。
- 「AI 點數」卡跟著變照內容高（內容短，最接近原本先停半高的樣子），字和去向沒動。

## 還沒在真機驗的

- 提示條會不會蓋到想按的地瓜（y 712–756 對地瓜外圈 710），讀屏念不念得到、要不要手動收。
- 拿掉把手後看不看得出能往下滑關；照內容高的卡打開那一下會不會跳。
- 深色卡邊、深色跳過與放手的描邊、鬆土在戶外陽光和灰階下的地瓜邊界。
- 分段控制可點範圍、竹籃膠囊、AX3／AX5 大字（今天頁、首次設定、田、設定）、375×667 小手機。
- 切換選單兩行副標在 iOS 17–26 長什麼樣；Siri 兩個以上習慣問「要記哪個？」；兩個習慣各自的提醒；小工具挑沒記的那個。
- 每天提醒先開後問；被拒的「打開設定」。
- 掃描提示、系統確認框是不是變中文（zh-Hant）；App Store Connect 的語言欄要看一次。
- tel 撥號（模擬器不會撥）；VeggieKit 1.0.2 設定頁三個接縫。
- 截圖的一週從星期一開始（程式照回顧日），畫布是星期日開始，田・分析直條數字會跟畫布不同。
- 閘門 2（沒看過的人）一個都還沒測，測法在 03 各項「怎麼驗」。

## 跟 work/hold-fx 的關係

- 同一個資料夾有「按壓特效」會話在 work/hold-fx 上做。這次沒切 HEAD，提交是用暫存 index 寫進分支（腳本做法：`GIT_INDEX_FILE` 指到暫存檔、`read-tree` 分支、`update-index --add` 指定檔、`write-tree`、`commit-tree`、`update-ref`）。
- 工作區的 Swift 檔（HoldButton.swift、HoldFX.swift 以外）跟這條分支一樣；HoldButton 的改版只寫在分支上，工作區那份是 hold-fx 的。
- `git merge-tree` 試過兩條線合併沒有衝突。合併後把 TodayView 記好後等多久才問改回 `max(TodayView.askDelay, HoldFX.burstDuration)`（現在兩個值結果一樣）。

## 定了的（別再問）

- 回來卡只做 A；收起照舊紅字；竹籃不帶數字；整頁卡和沒按鈕的卡才加 xmark；卡底淺色照舊、深色 #1C1C1E；土 A 版；進度膠囊實心。
- 付費頁、點數頁不動（閘門 4）。提交指定檔名；不開 worktree；push 前先問。
