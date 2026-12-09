# 交接：薯記 UI 改版研究（Mobbin＋Claude Design）

> 2026-11-28 下午。這份只管這次研究，不是 app 開發的交接（那份在 .vibe/HANDOFF.md，沒動）。
> 多米的任務原文：用 Mobbin MCP 研究、找 5～10 個改善項目、用 Claude Design 做至少 3 個主要頁面的改版原型與前後對比；只研究與出原型，**不改 SwiftUI、不影響 app 功能**，等多米看過再實作。

## 交付清單（多米要的五樣）
1. Mobbin 參考案例與來源（每筆：App、畫面／流程、借鑒細節、為什麼適合、Mobbin 原始連結，連結只能用 MCP 回傳的）
2. 現有 UI 主要問題分析 → `01-現況分析.md`
3. 優化方向與設計理由（5～10 項排序，不為改而改、不照抄、保留品牌）→ `03-改善項目.md`
4. Claude Design 畫布（Design 類型 artifact），至少 3 個主要頁面，接近真實 iPhone、完整視覺不是線框
5. 原始 vs 改版差異比較（畫布上並排＋報告）

## 進度
- ✅ 找到專案：repo 在 `E:\習慣地瓜\shuji`（分支 work/ai-guard，乾淨，不要動），上層 `E:\習慣地瓜` 放截圖與設計探索。
- ✅ Mobbin 已由多米在 claude.ai 連上；session 內狀態 pending，下一輪才有工具（search_screens／search_flows／search_sections）。
- 🔄 理解 workflow `wf_4f4c1f6a-0f3`（script：`C:\Users\fcharlie\.claude\projects\E------\893fa591-03f1-4132-b619-e6c031346c9e\workflows\scripts\shuji-ui-understand-wf_4f4c1f6a-0f3.js`），產出 `筆記/A～I-*.md` 與 `01-現況分析.md`。
- ⏭ Mobbin 研究 workflow → `02-Mobbin參考.md`（六個畫面領域＋一個查 iOS 27 慣例的；策展去重；連結只收工具回傳的）
- ⏭ 改善項目：三個不同視角提案（體驗／品牌／iOS 原生與準則）→ 評審整合 → 反方逐條質疑 → `03-改善項目.md`＋畫面規格
- ⏭ 畫布：先做共用元件規格（色、字、狀態列、分頁列、地瓜與藤 SVG），再平行做各畫面 .dc.html，本機預覽截圖檢查間距，再一張一張發布
- ⏭ `00-交付報告.md`；`.uiux/審查紀錄.md` 追加一段；`.uiux/閘門紀錄.md` 追加「閘門 2 未驗」

## 已定的（別再問）
- 不改 repo 程式、不 commit、不 push、不跑 CI。研究檔都放 `.uiux/改版研究-2026-11-28/`（未提交）。
- 不套「Domy 桌面設計系統」artifact（桌面元件）；顏色字體照 app 的 DomyTokens（I 筆記會確認兩者關係）。
- 畫面尺寸 402×874（iPhone 16 Pro／17，跟現有截圖同），boards 加 `radius: 55`。
- 狀態列：Design 類型規則說不畫假狀態列，但多米要「接近真實 iPhone」，而且「改版前」是真截圖有狀態列 → 畫簡單狀態列（9:41、訊號、Wi-Fi、電池），報告裡說明，可拿掉。
- UIUX Agent 約束：審查照七層歸因順序（流程→可發現性→觸控→情感→動機→付費→視覺），不准先講配色；不准自評「這樣比較好」，方向好不好要閘門 2（沒看過的人）與閘門 3（真機）；付費畫面只記錄、標閘門 4；禁用 🔴 說法（拇指熱區圖定位置、三次點擊、7±2、21 天…，清單在 domi-uiux-control/references/guardrails.md）。
- 多米品味：懶人化、低資訊密度、不要說明文字、不自創術語、間距三級 8／12／20、設定頁照 E:\多米ios開發準則 與 VeggieKit。
- iOS 27（2026-09）是 Liquid Glass 微調：搜尋回到分頁列、有玻璃強度滑桿、分頁列變得比較不透明（9to5Mac、MacRumors、MacStories），引用前標查證日期。

## 路徑
- 研究資料夾：`E:\習慣地瓜\shuji\.uiux\改版研究-2026-11-28\`
- 畫布原始檔根目錄（Design 類型要求 project/ 結構）：`C:\Users\fcharlie\AppData\Local\Temp\claude\76cd8714ebb655cf\893fa591-03f1-4132-b619-e6c031346c9e\scratchpad\canvas\`
- 本機預覽：`node <scratchpad>\tools\dc-preview.mjs <scratchpad>\canvas` 產 `canvas\preview\*.html`；伺服器是 `E:\習慣地瓜\.claude\launch.json` 的 design-preview（python http.server，port 18791，根目錄 scratchpad），網址 `http://localhost:18791/canvas/preview/<名>.html`
- Design 類型：type_url `https://claude.ai/artifact/QKN21svewxgyPb6SYRqWnd`；規格 format.md／craft.md 讀過：每個畫面一個 `project/<名>.dc.html`，head 要原樣保留 `<script src="./support.js"></script>`，內容包在 `<x-dc>`，一定要有 `data-dc-script` 區塊，圖片要先上傳成 asset 用 `/_blob/<id>`，不能用 data URI。
- B 地瓜 SVG：`E:\習慣地瓜\地瓜B-1126\預覽.html`；Domy CSS 變數範例：`E:\習慣地瓜\QC-0011\長好的習慣.html`
- 最新截圖：`E:\習慣地瓜\D造型-1126\shots\`（11-26）；其他 `回來與放手-1125`、`懶人化-1125`、`完成形狀`、`QC-0004-截圖`
- 以前的比較頁：今天頁三方向 13zweNPDDmp2J9fDrm1Dq2（選 C）、記好的樣子 YGYgSPzPEMFESfPjbvrJYD（選 C 烤好剝開、田 A 豆帳式月曆）、四組比較 6Lb2CczhJG9BNGdpwhcz5u
- UIUX 書：`C:\Users\fcharlie\AppData\Local\Claude-Data\claude_pzs8sxrjxfjjc\rpm\3335d168\0178d673\plugin_01L6c3BSZNRpaAHzZCPGRZij\skills\domi-uiux-review\references\`

## 進度更新（2026-11-28 交付完成）
- ✅ 全部完成：`01-現況分析.md`、`02-Mobbin參考.md`、`03-改善項目.md`、`00-交付報告.md`（給多米讀的總報告）。
- ✅ 畫布已發布：https://claude.ai/artifact/51bhK5xK1gwND82BRP99Ao （14 張改版＋5 張現況，五列：今天頁、對答、彈出卡、田、設定）；檢查那一輪修了 7 處。
- ✅ `.uiux/審查紀錄.md` 新建並寫一段；`.uiux/閘門紀錄.md` 追加「2026-11-28｜閘門 2、3｜未驗」一行（這行改的是 repo 既有檔，沒 commit）。
- ⏭ 下一步：等多米看畫布選方向，回 `03-改善項目.md` 開頭「要你定的」10 題（回來卡 A／B、土 A／B、紅字、竹籃數字等），選完才改 SwiftUI。之後閘門 2 找沒看過的人看、閘門 3 上真機；付費頁閘門 4 沒碰。
- 注意：畫布原始檔在 scratchpad `canvas\project\`，重開機可能被清，要留得搬進研究資料夾。
