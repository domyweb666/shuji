import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 改版 1209 的截圖：CI 拍下來跟 Claude Design 畫布對照（docs/改版截圖對照-2026-12-09.md）。
/// 畫面掛在一個 402×874 的視窗（跟畫布同尺寸），跑一下 RunLoop 讓版面和 onAppear 跑完，
/// 再用 drawHierarchy 存 PNG（分段控制、Menu 這些 UIKit 包的元件才畫得出來）。
/// 只有設了環境變數 SHOT_DIR 才拍；CI 用 TEST_RUNNER_SHOT_DIR 傳進來。本機與一般測試整組跳過。
/// 資料照 .uiux/改版研究-2026-11-28/03-改善項目.md 的「畫面共用規則」。
@MainActor
final class ScreenshotTests: XCTestCase {
    /// 畫布的尺寸（iPhone 16 Pro）
    static let size = CGSize(width: 402, height: 874)
    /// 不管 CI 挑到哪一台模擬器，安全區都照畫布那台：上 62、下 34
    static let safe = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)

    // MARK: 拍

    /// 今天・還沒記（兩個習慣）
    func testMain() throws {
        let s = try makeStore(ShotData.state(second: true))
        try shoot("Main", store: s) { RootView() }
    }

    /// 今天・記好（一個習慣），記好了有「給自己：」那行
    func testTodayDone() throws {
        let s = try makeStore(ShotData.state(reward: "泡一杯喜歡的茶", doneToday: true))
        try shoot("Today-Done", store: s) { RootView() }
    }

    /// 收起最後一個習慣之後：空狀態加提示條「收進竹籃了／復原」
    func testTodayEmpty() throws {
        let s = try makeStore(ShotData.state())
        try shoot("Today-Empty", store: s, prepare: { _ in s.shelveHabit() }) { RootView() }
    }

    /// 回來卡 A：只有 11/27 沒記，今天記好了，卡蓋在今天頁上
    func testTodayBackA() throws {
        let s = try makeStore(ShotData.state(.back, trigger: "起床喝完第一杯水", doneToday: true))
        let yesterday = ShotData.today.adding(-1)
        let gap = s.state.pendingGap(today: s.today) ?? PendingGap(from: yesterday, to: yesterday)
        try shoot("Today-Back-A", store: s) {
            RootView()
                .sheet(isPresented: .constant(true)) { BackSheet(gap: gap).environment(s) }
        }
    }

    /// 今天・放手中（深色、兩個習慣）：11/24 開始放手，節數停在第 43 節
    func testTodayLetGoDark() throws {
        let s = try makeStore(ShotData.state(.letgo, second: true))
        try shoot("Today-LetGo-Dark", store: s, dark: true) { RootView() }
    }

    /// 首次設定第 1 步、沒有 AI：從沒種過就是整頁對答。排隊第一個會先填進輸入框，當成正在打的字。
    /// 鍵盤在另一個視窗，拍不到
    func testTalk1() throws {
        var st = AppState()
        st.queue = ["每天寫一點東西"]
        let s = try makeStore(st)
        try shoot("Talk-1", store: s) { RootView() }
    }

    /// 加一個習慣・第 4 步等 AI。
    /// 測試機沒有 AI：前三步用 arrived 直接餵 AI 的回覆；第 4 步要真的「在等」，
    /// 暫時把伺服器指到一個連不上的位址（連線會卡到逾時），拍完取消、設定還原。
    func testTalkWait() throws {
        let s = try makeStore(ShotData.state())
        s.addingHabit = true
        let m = TalkModel()
        // 沒有 AI 時 submitGoal／choose 只會停在要問同意，下一行直接餵回覆
        m.submitGoal("每天寫作")
        m.arrived(PlanOutput(type: "options", lead: "最累那天也做得到的是？",
                             options: ["打開檔案寫一句", "寫三行日記", "打開檔案看一眼"]), at: .floor)
        m.choose("打開檔案寫一句", at: .floor)
        m.arrived(PlanOutput(type: "options", lead: "每天一定會做的是？",
                             options: ["咖啡端上桌", "刷完牙", "坐上捷運"]), at: .trigger)
        #if DEBUG
        let ai = AIClient.shared
        let oldBase = ai.baseURLOverride
        let oldToken = ai.devTokenSetting
        // https：http 會被 ATS 當場擋下，就等不到了。10.255.255.1 不會回應，連線卡到逾時
        ai.baseURLOverride = "https://10.255.255.1"
        ai.devTokenSetting = "screenshot"
        let consentKey = ai.destination?.consentKey
        let oldConsent: Any? = consentKey.flatMap { UserDefaults.standard.object(forKey: $0) }
        defer {
            m.cancel()
            ai.baseURLOverride = oldBase
            ai.devTokenSetting = oldToken
            if let consentKey {
                if let oldConsent {
                    UserDefaults.standard.set(oldConsent, forKey: consentKey)
                } else {
                    UserDefaults.standard.removeObject(forKey: consentKey)
                }
            }
        }
        ai.hasConsented = true
        m.choose("咖啡端上桌", at: .trigger)
        var waited = true
        try shoot("Talk-Wait", store: s, prepare: { _ in waited = m.phase == .waiting }) {
            ShotAddHabit(model: m)
        }
        if !waited || m.phase != .waiting {
            // 連線馬上失敗（不是卡住）：畫面會是失敗那頁。改拍內建的等待示範（第 2 步），並留一行說明
            try note("Talk-Wait：拍的時候不是在等 AI（phase=\(m.phase)），Talk-Wait.png 不能用；另拍 Talk-Wait-第2步.png（TalkModel.demo(6)）")
            let demo = TalkModel.demo(6)
            try shoot("Talk-Wait-第2步", store: s) { ShotAddHabit(model: demo) }
            demo.cancel()
        }
        #else
        throw XCTSkip("Talk-Wait 要 Debug 建置（用測試區的伺服器網址）")
        #endif
    }

    /// 新手引導第 2 步到最後一頁（2026-12-22 說話的從地瓜換成蛋；第 1 步是 Talk-1）。
    /// 測試機沒有 AI，每一步用內建的示範回覆（TalkModel.demo）。蛋的顏色照答的字先派好。
    /// 最後一頁要看得到那一句「做完第一次，餵我一顆地瓜，我就孵出來。」和按鈕「開始養」
    func testTalkEggSteps() throws {
        #if DEBUG
        let s = try makeStore(AppState())
        let steps: [(name: String, demo: Int)] = [
            (name: "Talk-2-Floor", demo: 2), (name: "Talk-3-Trigger", demo: 3), (name: "Talk-4-Rival", demo: 9),
            (name: "Talk-5-Block", demo: 10), (name: "Talk-6-Reward", demo: 11), (name: "Talk-7-Plan", demo: 4),
        ]
        for step in steps {
            let m: TalkModel = TalkModel.demo(step.demo)
            try shoot(step.name, store: s) { ShotFirstTalk(model: m) }
        }
        let last: TalkModel = TalkModel.demo(4)
        try shoot("Talk-7-Plan-Dark", store: s, dark: true) { ShotFirstTalk(model: last) }
        #else
        throw XCTSkip("新手引導每一步要 Debug 建置（TalkModel.demo）")
        #endif
    }

    /// 跳過單（深色）：今天還沒記，按「跳過」打開的那張
    func testSheetSkipDark() throws {
        let s = try makeStore(ShotData.state(trigger: "起床喝完第一杯水"))
        try shoot("Sheet-Skip-Dark", store: s, dark: true) {
            RootView()
                .sheet(isPresented: .constant(true)) { SkipSheet().environment(s) }
        }
    }

    /// 開始四問（整頁）第 1 題
    func testSheetReview() throws {
        let s = try makeStore(ShotData.state(doneToday: true))
        try shoot("Sheet-Review", store: s) {
            RootView()
                .sheet(isPresented: .constant(true)) { WeekSheet().environment(s) }
        }
    }

    // MARK: 週報：一排七個盤子（2026-12-22，取代藤）

    /// 11/16 到 11/22 那一週，從紀錄頁的週報列打開（只能看）：
    /// 一沒餵（整顆烤地瓜還在）、二回來（空盤旁邊一朵小花）、三到六餵了（剩一片皮）、日跳過（蓋著蓋子）。
    /// 下面土裡是那一句、小小一隻牠、「好」、預估
    func testWeekPotatoes() throws {
        let s = try makeStore(ShotData.state(doneToday: true))
        try shootWeek("Week-Potatoes", store: s, end: DayKey(year: 2026, month: 11, day: 22))
    }

    func testWeekPotatoesDark() throws {
        let s = try makeStore(ShotData.state(doneToday: true))
        try shootWeek("Week-Potatoes-Dark", store: s, end: DayKey(year: 2026, month: 11, day: 22), dark: true)
    }

    /// 這一週（11/23 到 11/29）：一到五餵了，今天六還沒餵、明天日還沒到，那兩個是淡淡的空盤
    func testWeekPotatoesNow() throws {
        let s = try makeStore(ShotData.state())
        try shootWeek("Week-Potatoes-Now", store: s, end: DayKey(year: 2026, month: 11, day: 29))
    }

    /// 四問答完那一張：AI 的句子換上來，下面多一張改法卡（用假的回覆）
    func testWeekPotatoesChange() throws {
        let s = try makeStore(ShotData.state(doneToday: true))
        let reply = WeekReviewOutput(type: "ok", finding: "漏的都在週末。",
                                     change: WeekReviewOutput.Change(field: "backup", label: "下週六日改成", text: "起床就坐上去"))
        try shootWeek("Week-Potatoes-Change", store: s, end: DayKey(year: 2026, month: 11, day: 22), fake: reply)
    }

    /// 週報整頁蓋在今天頁上。假紀錄的時區先換成這台模擬器的，回來那天才算得出來（跟 comeBack 同一個原因）。
    /// 七天各是什麼樣子記一行在 _notes.txt，看圖的時候對得上
    private func shootWeek(_ name: String, store s: Store, end: DayKey, dark: Bool = false,
                           fake: WeekReviewOutput? = nil) throws {
        s.state.records = s.state.records.map {
            DayRecord(id: $0.id, habit: $0.habit, kind: $0.kind, day: $0.day, at: $0.at,
                      tz: TimeZone.current.identifier, source: $0.source, reason: $0.reason)
        }
        let leaves: [WeekLeaf] = s.state.ledger(today: s.today).weekLeaves(end: end)
        let kinds: String = leaves.map { "\($0.day.weekName)\($0.kind)" }.joined(separator: " ")
        try note("\(name)：\(kinds)｜讀屏念「\(WeekPlates.spoken(leaves))」")
        let report: WeekReport = s.state.pastWeekReport(end: end, today: s.today)
        let readOnly: Bool = fake == nil
        try shoot(name, store: s, dark: dark, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) {
                    WeekPotatoesView(report: report, close: {}, fake: fake, readOnly: readOnly)
                        .fullSheet()
                        .environment(s)
                }
        }
    }

    /// 紀錄・月曆（兩個習慣，大標下才寫習慣名）。2026-12-22 三頁重排：紀錄是第 2 頁，標題列右上是獎盃和齒輪
    func testFieldCalendar() throws {
        let s = try makeStore(ShotData.state(second: true), page: 2)
        try shoot("Field-Calendar", store: s) { RootView() }
    }

    /// 田・分析：分段控制切到「分析」，最上面一列是看過的兩週週報
    func testFieldAnalysis() throws {
        let s = try makeStore(ShotData.state(second: true), page: 2)
        var switched = false
        try shoot("Field-Analysis", store: s, prepare: { root in
            switched = self.pickSegment(1, title: "分析", in: root)
        }) { RootView() }
        if !switched { try note("Field-Analysis：找不到「月曆｜分析」分段控制，截圖還停在月曆") }
    }

    /// 設定（兩個習慣）。2026-12-22 三頁重排：設定不是一頁了，從齒輪推進來（Route.settings），標題在導覽列
    func testSettingsMain() throws {
        let s = try makeStore(ShotData.state(second: true))
        try shoot("Settings-Main", store: s) { ShotSettings() }
    }

    /// 農場當成第 0 頁（2026-12-22 三頁重排）：大標「農場」、右上角齒輪，下面是頁點
    func testPageFarm() throws {
        let s = try makeStore(ShotData.slimeFarm(), page: 0)
        try shoot("Page-Farm", store: s) { RootView() }
    }

    func testPageFarmDark() throws {
        let s = try makeStore(ShotData.slimeFarm(), page: 0)
        try shoot("Page-Farm-Dark", store: s, dark: true) { RootView() }
    }

    /// 所有成就（貼紙，2026-12-13）
    func testAchievementsAll() throws {
        let s = try makeStore(ShotData.state(second: true), page: 2)
        try shoot("Achievements-All", store: s) {
            NavigationStack { VeggieAchievementsView(book: s.achievements) }
        }
    }

    /// 原本的「全部習慣」頁收進農場了（2026-12-22 第二批）：Route.basket 畫的也是農場。截圖名字不改。
    /// 在養的一隻、畢業的四隻、之後想養的一籤
    func testBasketAll() throws {
        let s = try makeStore(ShotData.slimeFarm(), page: 0)
        XCTAssertEqual(s.state.slimeRaising(today: s.today).map(\.id), [ShotData.writeID])
        try shoot("Basket-All", store: s) {
            NavigationStack { RouteView(route: .basket) }
        }
    }

    // MARK: 更新提示（2026-12-20）

    /// 「有新版本」卡片：今天頁、還沒記。卡片從上面出來，下面的史萊姆和地瓜圓盤要整個看得到、按得到
    func testUpdateCard() throws {
        let s = try makeStore(ShotData.state(second: true))
        let notice = UpdateNoticeSetup.notice
        defer { notice.dismiss() }
        try shoot("Update-Card", store: s, prepare: { _ in notice.pretendUpdate() }) { RootView() }
    }

    /// 「有新版本」卡片（深色）：第 2 頁（2026-12-22 起是紀錄頁；設定推進第二層時卡片不出現）
    func testUpdateCardDark() throws {
        let s = try makeStore(ShotData.state(second: true), page: 2)
        let notice = UpdateNoticeSetup.notice
        defer { notice.dismiss() }
        try shoot("Update-Card-Dark", store: s, dark: true, prepare: { _ in notice.pretendUpdate() }) { RootView() }
    }

    /// 「新功能」頁：更新後第一次打開升起來的那張（這一版還沒寫內容，拍的是示範文字）。
    /// 畫面出來之後才升起來，多等一下讓它停住；升到哪裡記一行在 _notes.txt（最下面的「好」要在視窗裡）
    func testUpdateWhatsNew() throws {
        let s = try makeStore(ShotData.state(second: true))
        let notice = UpdateNoticeSetup.notice
        defer { notice.whatsNew = nil }
        var seen = "沒有升起來"
        try shoot("Update-WhatsNew", store: s, settle: 3, prepare: { _ in notice.pretendUpdated() }, inspect: { host in
            guard let sheet = host.presentedViewController?.view else { return }
            let box = sheet.convert(sheet.bounds, to: nil)
            seen = "那一頁在視窗裡 y=\(Int(box.minY))…\(Int(box.maxY))，視窗高 \(Int(ScreenshotTests.size.height))"
        }) { RootView() }
        try note("Update-WhatsNew：\(seen)")
    }

    /// 設定頁往下捲一段：「一般」那張卡最後一列是「產品更新」開關
    func testSettingsGeneral() throws {
        let s = try makeStore(ShotData.state(second: true))
        // 設定頁自己不畫大標了，少捲一段
        try shoot("Settings-General", store: s, prepare: { root in self.scrollPage(in: root, to: 292) }) { ShotSettings() }
    }

    /// 設定頁捲到最下面：更新提示的測試區三顆鈕（開發版和 TestFlight 才有）
    func testSettingsBottom() throws {
        let s = try makeStore(ShotData.state(second: true))
        try shoot("Settings-Bottom", store: s, prepare: { root in self.scrollPage(in: root, to: nil) }) { ShotSettings() }
    }

    // MARK: 手感六點（2026-12-20）

    /// 按到七成：外圈跑到七成、肉烤黃、光條聚過來
    func testFeelHold() throws {
        let s = try makeStore(ShotData.state(second: true))
        try shoot("Feel-Hold", store: s) { RootView().environment(\.holdPreview, 0.7) }
    }

    /// 回來那一節：牠頭上的花正在打開（2026-12-22 藤不畫了，花只剩牠頭上那朵）。記好後等 1.7 秒拍
    func testFeelBloom() throws {
        let s = try makeStore(ShotData.state(.back))
        try shoot("Feel-Bloom", store: s, settle: 1.7, prepare: { _ in self.comeBack(s) }) { RootView() }
    }

    /// 記下回來那一節。假紀錄的時區先換成這台模擬器的：不一樣的話，漏掉的那天會被當成換時區跳過，就不算回來、不開花
    private func comeBack(_ s: Store) {
        s.state.records = s.state.records.map {
            DayRecord(id: $0.id, habit: $0.habit, kind: $0.kind, day: $0.day, at: $0.at,
                      tz: TimeZone.current.identifier, source: $0.source, reason: $0.reason)
        }
        XCTAssertTrue(s.logToday(), "要算回來的那一節")
    }

    /// 花全開
    func testFeelBloomFull() throws {
        let s = try makeStore(ShotData.state(.back))
        try shoot("Feel-Bloom-Full", store: s, settle: 2.3, prepare: { _ in self.comeBack(s) }) { RootView() }
    }

    /// 記好了：圓盤沉下去、剩地瓜皮，下面寫「明天見」，牠在打盹（深色）
    func testFeelDoneDark() throws {
        let s = try makeStore(ShotData.state(doneToday: true))
        try shoot("Feel-Done-Dark", store: s, dark: true) { RootView() }
    }

    /// 「養成了」那張卡（原本是往上拖拔地瓜，2026-12-22 換成一顆按鈕「牠長大了」；截圖名字不改）
    func testFeelPull() throws {
        let s = try makeStore(ShotData.state(doneToday: true))
        try shoot("Feel-Pull", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { AskSheet(ask: .dig).environment(s) }
        }
    }

    // MARK: 史萊姆（2026-12-21）

    /// 今天・還沒記：牠站在土面中間，腳下一排格子，下面是地瓜圓盤
    func testSlimeToday() throws {
        let s = try makeStore(ShotData.slimeNow())
        try shoot("Slime-Today", store: s) { RootView() }
    }

    func testSlimeTodayDark() throws {
        let s = try makeStore(ShotData.slimeNow())
        try shoot("Slime-Today-Dark", store: s, dark: true) { RootView() }
    }

    /// 記好了在打盹，是回來的那一節：頭上一朵花
    func testSlimeTodayDone() throws {
        let s = try makeStore(ShotData.state(.back))
        try shoot("Slime-Today-Done", store: s, settle: 4.5, prepare: { _ in self.comeBack(s) }) { RootView() }
    }

    /// 剛種下去還沒記：一顆蛋，沒有格子
    func testSlimeEgg() throws {
        var st = ShotData.slimeFamily()
        let now = st.habit?.id
        st.records.removeAll { $0.habit == now }
        st.reviews.removeAll { $0.habit == now }
        st.habit?.planted = ShotData.today
        let s = try makeStore(st)
        try shoot("Slime-Egg", store: s) { RootView() }
    }

    /// 今天頁點牠彈出來的那張卡（原本拍苗圃，2026-12-22 第二批改成卡；截圖名字不改）：
    /// 繼承的小籤、芋圓、每天寫作、兩條進度「長大」「變自動」、看家譜
    func testSlimeNursery() throws {
        let s = try makeStore(ShotData.slimeFamily())
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        try shoot("Slime-Nursery", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
    }

    func testSlimeNurseryDark() throws {
        let s = try makeStore(ShotData.slimeFamily())
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        try shoot("Slime-Nursery-Dark", store: s, dark: true, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
    }

    /// 蛋的那張卡：「長大」右邊寫「還沒吃過」
    func testSlimeCardEgg() throws {
        var st = ShotData.slimeFamily()
        let now = st.habit?.id
        st.records.removeAll { $0.habit == now }
        st.reviews.removeAll { $0.habit == now }
        st.habit?.planted = ShotData.today
        let s = try makeStore(st)
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        XCTAssertEqual(slime.look.stage, .egg)
        try shoot("Slime-Card-Egg", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
    }

    /// 三代：早睡 → 讀一頁書 → 每天寫作
    func testSlimeFamily() throws {
        let s = try makeStore(ShotData.slimeFamily())
        XCTAssertEqual(s.state.slimeFamily(today: s.today).map(\.generation), [1, 2, 3])
        try shoot("Slime-Family", store: s) { NavigationStack { RouteView(route: .slimeFamily) } }
    }

    /// 只有一隻：沒有線，也沒有「下一顆蛋帶著」
    func testSlimeFamilyOne() throws {
        let s = try makeStore(ShotData.state())
        try shoot("Slime-Family-One", store: s) { NavigationStack { RouteView(route: .slimeFamily) } }
    }

    /// 畢業那頁「牠長大了」：戴草帽，下面一排留下的基因
    func testSlimeDug() throws {
        var st = ShotData.slimeFamily()
        let book = try XCTUnwrap(st.basket.first)
        st.habit = st.pastHabits.first { $0.id == book.habit }
        st.justDug = book
        let s = try makeStore(st)
        try shoot("Slime-Dug", store: s) { RootView() }
    }

    /// 十隻乘五階段
    func testSlimeSheet() throws {
        let s = try makeStore(ShotData.state())
        try shoot("Slime-Sheet", store: s) { ShotSlimeSheet() }
    }

    // MARK: 農場（2026-12-22）

    /// 四隻、四塊地：早睡可以問（右上有圓點）、讀一頁書等著重新種（在打盹）、多喝水和散步不能點。
    /// 卡的最下面一排 7 朵小花（第三批）
    func testFarm() throws {
        let s = try makeStore(ShotData.slimeFarm())
        let residents = s.state.slimeResidents(today: s.today)
        XCTAssertEqual(residents.map(\.id), ["hab-shot-sleep", "hab-shot-read", "hab-shot-water", "hab-shot-walk"])
        XCTAssertEqual(residents.filter { $0.due && !$0.waiting }.map(\.id), ["hab-shot-sleep"])
        XCTAssertEqual(residents.filter { $0.waiting }.map(\.id), ["hab-shot-read"])
        XCTAssertEqual(residents.map(\.ground), [.moonHill, .forest, .pond, .meadow])
        // 最下面一排小花：早睡回來 2 次、讀一頁書 5 次。假紀錄的時區是這台模擬器的（slimeFamily），才算得出回來
        XCTAssertEqual(s.state.farmFlowers(today: s.today), 7)
        try shoot("Farm", store: s) { NavigationStack { RouteView(route: .farm) } }
    }

    func testFarmDark() throws {
        let s = try makeStore(ShotData.slimeFarm())
        try shoot("Farm-Dark", store: s, dark: true) { NavigationStack { RouteView(route: .farm) } }
    }

    /// 四段全空：一張空狀態，下面只剩「加一個」的小籤
    func testFarmEmpty() throws {
        let s = try makeStore(AppState())
        XCTAssertTrue(s.state.slimeResidents(today: s.today).isEmpty)
        XCTAssertTrue(s.state.slimeRaising(today: s.today).isEmpty)
        try shoot("Farm-Empty", store: s) { NavigationStack { RouteView(route: .farm) } }
    }

    /// 只有在養的（還沒有畢業的）：最上面寫「在養 1 隻」
    func testFarmRaisingOnly() throws {
        let s = try makeStore(ShotData.state())
        XCTAssertTrue(s.state.slimeResidents(today: s.today).isEmpty)
        try shoot("Farm-Raising", store: s) { NavigationStack { RouteView(route: .farm) } }
    }

    /// 四段都有：在養的兩隻（一隻是蛋）、畢業的四隻、收起來的一個、之後想養的三籤。一頁放不下，上下各拍一張
    func testFarmAll() throws {
        let s = try makeStore(ShotData.slimeFarmAll())
        XCTAssertEqual(s.state.slimeRaising(today: s.today).map(\.id), [ShotData.writeID, ShotData.stretchID])
        XCTAssertEqual(s.state.slimeResidents(today: s.today).count, 4)
        XCTAssertEqual(s.state.unfinished.map(\.id), ["hab-shot-words"])
        XCTAssertEqual(s.state.queue.count, 3)
        try shoot("Farm-All", store: s) { NavigationStack { RouteView(route: .farm) } }
    }

    func testFarmAllBottom() throws {
        let s = try makeStore(ShotData.slimeFarmAll())
        try shoot("Farm-All-Bottom", store: s, prepare: { root in self.scrollPage(in: root, to: nil) }) {
            NavigationStack { RouteView(route: .farm) }
        }
    }

    func testFarmAllDark() throws {
        let s = try makeStore(ShotData.slimeFarmAll())
        try shoot("Farm-All-Dark", store: s, dark: true) { NavigationStack { RouteView(route: .farm) } }
    }

    /// 問一句的卡：點了早睡那格
    func testFarmAsk() throws {
        let s = try makeStore(ShotData.slimeFarm())
        let asked = try XCTUnwrap(s.state.slimeResidents(today: s.today).first { $0.due && !$0.waiting })
        try shoot("Farm-Ask", store: s) {
            NavigationStack { RouteView(route: .farm) }
                .sheet(isPresented: .constant(true)) {
                    ResidentAskCard(resident: asked, onDone: {}).environment(s)
                }
        }
    }

    // MARK: 名字與「牠會的」（2026-12-22 不無聊五樣）

    /// 每天寫作那隻芋圓只吃過 count 顆（連續到昨天），順便取名字。吃 15 顆是會三個動作
    private func funStore(fed count: Int, name: String?) throws -> Store {
        var st: AppState = ShotData.slimeFamily()
        let first: DayKey = ShotData.today.adding(-count)
        st.records.removeAll { $0.habit == ShotData.writeID && $0.day < first }
        let s: Store = try makeStore(st)
        if let name { s.renameSlime(ShotData.writeID, to: name) }
        return s
    }

    /// 取名字（第一次）：今天餵了第一顆、剛孵出來。小的牠、「牠孵出來了，是一隻芋圓」、輸入框提示字「芋圓」、
    /// 主按鈕「就叫芋圓」、次按鈕「先叫芋圓就好」
    func testFunName() throws {
        var st: AppState = ShotData.slimeFamily()
        st.records.removeAll { $0.habit == ShotData.writeID }
        st.reviews.removeAll { $0.habit == ShotData.writeID }
        st.habit?.planted = ShotData.today
        st.records.append(DayRecord(id: "rec-shot-hatch", habit: ShotData.writeID, kind: .done, day: ShotData.today,
                                    at: nil, tz: TimeZone.current.identifier, source: .hold))
        let s: Store = try makeStore(st)
        XCTAssertEqual(s.state.slimeProfile(ShotData.writeID, today: s.today)?.look.stage, .baby)
        XCTAssertTrue(s.state.slimeShouldAskName(ShotData.writeID, today: s.today))
        // 今天頁自己也會彈這張卡，先記成問過，畫面上才只有這裡掛的這一張
        s.markSlimeAsked(ShotData.writeID)
        try shoot("Fun-Name", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) {
                    SlimeNameSheet(habitID: ShotData.writeID, onDone: {}).environment(s)
                }
        }
    }

    /// 改名字：標題「要叫牠什麼？」、沒有副標、輸入框先填「阿圓」、主按鈕「就叫阿圓」
    func testFunRename() throws {
        let s: Store = try funStore(fed: 15, name: "阿圓")
        try shoot("Fun-Rename", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) {
                    SlimeNameSheet(habitID: ShotData.writeID, renaming: true, onDone: {}).environment(s)
                }
        }
    }

    /// 點牠的卡：最上面「阿圓」、下面「芋圓・每天寫作」、右邊「改名字」；
    /// 兩條進度下面一排「牠會的」：吐泡泡、變扁、打滾，最後一顆虛線「再 10 顆學下一個」
    func testFunCard() throws {
        let s: Store = try funStore(fed: 15, name: "阿圓")
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        XCTAssertEqual(slime.name, "阿圓")
        XCTAssertEqual(slime.kindName, "芋圓")
        XCTAssertEqual(slime.moves, [.bubble, .flat, .roll])
        XCTAssertEqual(SlimeRule.nextMove(nodes: slime.nodes)?.left, 10)
        try shoot("Fun-Card", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
    }

    func testFunCardDark() throws {
        let s: Store = try funStore(fed: 15, name: "阿圓")
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        try shoot("Fun-Card-Dark", store: s, dark: true, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
    }

    /// 七個動作都會了（吃超過 40 顆）：一排七籤，沒有虛線那顆。沒取名字：最上面「芋圓」，下面只寫習慣名
    func testFunCardAllMoves() throws {
        let s: Store = try makeStore(ShotData.slimeNow())
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        XCTAssertEqual(slime.moves, SlimeMove.allCases)
        XCTAssertNil(SlimeRule.nextMove(nodes: slime.nodes))
        XCTAssertEqual(slime.name, slime.kindName)
        try shoot("Fun-Card-AllMoves", store: s, settle: 3) {
            RootView()
                .sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
    }

    // MARK: 不無聊五樣：今天頁（泡泡、你不在的時候、學會動作）

    /// 芋圓吃過 count 顆（連續到昨天），今天再餵一顆。這次打開要自動問的卡先用掉，才不會蓋住今天頁
    private func funFedToday(before count: Int) throws -> Store {
        let s: Store = try funStore(fed: count, name: nil)
        s.state.records.append(DayRecord(id: "rec-shot-fun-today", habit: ShotData.writeID, kind: .done,
                                         day: ShotData.today, at: nil, tz: TimeZone.current.identifier, source: .hold))
        _ = s.takeAsk()
        return s
    }

    /// 餵完牠講一句：牠在打盹，頭上一個白泡泡，腳下那排第 5、10、15 格是大的（前兩個亮了）
    func testFunTalk() throws {
        let s: Store = try funFedToday(before: 12)
        XCTAssertNotNil(s.state.slimeLine(ShotData.writeID, today: s.today))
        try shoot("Fun-Talk", store: s) { RootView() }
    }

    func testFunTalkDark() throws {
        let s: Store = try funFedToday(before: 12)
        try shoot("Fun-Talk-Dark", store: s, dark: true) { RootView() }
    }

    /// 你不在的時候：還沒餵，土上多一樣小東西，上面一行白底小字。哪一種平常是算出來的，這裡直接指定
    private func shootTrace(_ name: String, _ trace: SlimeTrace) throws {
        let s: Store = try funStore(fed: 12, name: nil)
        XCTAssertNil(s.state.log(on: s.today))
        try shoot(name, store: s) { RootView().environment(\.slimeFunPreview, SlimeFunPreview.trace(trace)) }
    }

    /// 洞在牠左邊
    func testFunTraceHole() throws { try shootTrace("Fun-Trace-Hole", .hole) }

    /// 石頭在牠右邊
    func testFunTracePebble() throws { try shootTrace("Fun-Trace-Pebble", .pebble) }

    /// 身上兩塊泥
    func testFunTraceMud() throws { try shootTrace("Fun-Trace-Mud", .mud) }

    /// 頭上一片葉子
    func testFunTraceLeaf() throws { try shootTrace("Fun-Trace-Leaf", .leaf) }

    /// 餵到第 15 顆學會打滾：牠滾到一半，上面一張卡「第 15 顆／芋圓學會打滾了／捏牠的時候，牠會滾給你看。」，
    /// 腳下那排第 15 格（大的）剛亮。卡平常三秒自己收，截圖固定開著
    func testFunLearn() throws {
        let s: Store = try funFedToday(before: 14)
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        XCTAssertEqual(SlimeRule.learned(at: slime.nodes), .roll)
        try shoot("Fun-Learn", store: s) { RootView().environment(\.slimeFunPreview, SlimeFunPreview.learned) }
    }

    func testFunLearnDark() throws {
        let s: Store = try funFedToday(before: 14)
        try shoot("Fun-Learn-Dark", store: s, dark: true) {
            RootView().environment(\.slimeFunPreview, SlimeFunPreview.learned)
        }
    }

    // MARK: 彈出窗外（2026-12-23）

    /// 餵過了、可以彈：窗戶打開、開關句收掉、牠醒著，下面教一句
    func testFlingReady() throws {
        let s: Store = try funFedToday(before: 12)
        XCTAssertTrue(s.state.canFling(ShotData.writeID, today: s.today))
        try shoot("Fling-Ready", store: s) { RootView() }
    }

    /// 拉著：虛線預告（牠自己不會壓扁，手勢假不出來）
    func testFlingPull() throws {
        let s: Store = try funFedToday(before: 40)
        try shoot("Fling-Pull", store: s) {
            RootView().environment(\.slimeFunPreview, SlimeFunPreview.pull(dx: 40, dy: 110))
        }
    }

    /// 今天在外面：窗台空著，窗外小小一隻
    func testFlingOut() throws {
        for dark in [false, true] {
            let s: Store = try funFedToday(before: 12)
            s.sendOut(ShotData.writeID, to: HomeSpot.of(s.homeView)[1])
            try shoot(dark ? "Fling-Out-Dark" : "Fling-Out", store: s, dark: dark) { RootView() }
        }
    }

    /// 十扇窗各五隻一次畫出來，看有沒有切到頭、被墊布擋住、站錯地方
    func testFlingSpots() throws {
        let s: Store = try funFedToday(before: 12)
        let look: SlimeLook = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today)).look
        for view in HomeView.allCases {
            try shoot("Spots-\(view.rawValue)", store: s, settle: 0.4) {
                HomeScene(view: view, sky: 392, width: 402, moving: false, open: true,
                          guests: HomeSpot.of(view).map { HomeGuest(look: look, spot: $0) })
            }
        }
    }

    /// 隔天打開：明信片自己出來
    func testFlingPostcard() throws {
        let s: Store = try funStore(fed: 12, name: nil)
        s.state.outings = [Outing(habit: ShotData.writeID, day: s.today.adding(-1), spot: "jingyu.whale")]
        try shoot("Fling-Postcard", store: s, settle: 2.5) { RootView() }
        XCTAssertNil(s.state.newPostcard(ShotData.writeID, today: s.today), "看過就記起來")
    }

    /// 又去同一個地方：講一句，不出卡
    func testFlingAgain() throws {
        let s: Store = try funStore(fed: 12, name: nil)
        s.state.outings = [Outing(habit: ShotData.writeID, day: s.today.adding(-4), spot: "jingyu.whale", seen: true),
                           Outing(habit: ShotData.writeID, day: s.today.adding(-1), spot: "jingyu.whale")]
        try shoot("Fling-Again", store: s) { RootView() }
    }

    private func postcardStore(page: Int) throws -> Store {
        let s: Store = try funStore(fed: 12, name: nil)
        let ids: [String] = ["baobing.cherry", "baobing.pudding", "jingyu.whale", "jingyu.jelly", "jingyu.coral",
                             "haibian.light", "haibian.umbrella"]
        s.state.outings = ids.enumerated().map { i, id in
            Outing(habit: ShotData.writeID, day: s.today.adding(i - ids.count), spot: id, seen: true)
        }
        s.page = page
        return s
    }

    /// 農場最上面的明信片
    func testFarmPostcards() throws {
        try shoot("Farm-Postcards", store: postcardStore(page: 0)) { RootView() }
        try shoot("Farm-Postcards-Dark", store: postcardStore(page: 0), dark: true) { RootView() }
    }

    /// 全部的明信片
    func testPostcardsAll() throws {
        let s: Store = try postcardStore(page: 0)
        s.route = [.postcards]
        try shoot("Postcards-All", store: s) { RootView() }
    }

    // MARK: 帶東西出門（2026-12-23）

    /// 手上有貝殼和大葉子；away 是幾天前出發的（nil 還沒去）
    private func tripStore(fedToday: Bool, away: Int? = nil, packs: [Lunch] = []) throws -> Store {
        let s: Store = try fedToday ? funFedToday(before: 12) : funStore(fed: 12, name: nil)
        s.state.outings = [Outing(habit: ShotData.writeID, day: s.today.adding(-11), spot: "haibian.shell", seen: true),
                           Outing(habit: ShotData.writeID, day: s.today.adding(-9), spot: "daotian.palm", seen: true)]
        if let away {
            s.state.trips = [Trip(habit: ShotData.writeID, start: s.today.adding(-away),
                                  place: HomeView.jingyu.rawValue, packs: packs)]
        }
        return s
    }

    /// 還沒餵：氣球停在窗外左上，窗台兩邊各一樣東西
    func testTripBalloon() throws {
        for dark in [false, true] {
            let s = try tripStore(fedToday: false)
            XCTAssertFalse(s.tripPlaces.isEmpty)
            try shoot(dark ? "Trip-Balloon-Dark" : "Trip-Balloon", store: s, dark: dark) { RootView() }
        }
    }

    /// 餵過了：窗戶打開，氣球可以點
    func testTripReady() throws {
        try shoot("Trip-Ready", store: tripStore(fedToday: true)) { RootView() }
    }

    func testTripChoose() throws {
        let s = try tripStore(fedToday: true)
        try shoot("Trip-Choose", store: s, settle: 3) {
            RootView().sheet(isPresented: .constant(true)) {
                BalloonSheet(places: s.tripPlaces, chosen: .jingyu, onPick: { _ in }).environment(s)
            }
        }
    }

    /// 坐上氣球：靠過來、跳進去、飛走，各停一格
    func testTripRide() throws {
        let s = try tripStore(fedToday: true)
        let look: SlimeLook = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today)).look
        let place: HomeWindow = try XCTUnwrap(HomeWindow.of(sky: 392, width: 402, open: true))
        let spot: HomeSpot = try XCTUnwrap(HomeSpot.of(.baobing).last)
        let size = CGSize(width: 180, height: SlimeView.height(look.kind, width: 180))
        for (i, t) in [0.3, 0.8, 1.7].enumerated() {
            try shoot("Trip-Ride-\(i + 1)", store: s, settle: 0.4) {
                ZStack(alignment: .top) {
                    HomeScene(view: .baobing, sky: 392, width: 402, moving: false, open: true)
                    SlimeRideView(ride: SlimeRide(spot: spot, start: Date()), look: look, size: size, place: place,
                                  from: place.balloon(.baobing, open: true), frozen: t)
                }
                .frame(width: 402)
            }
        }
    }

    /// 牠不在家、今天還沒做：墊布上立牌子
    func testTripAway() throws {
        try shoot("Trip-Away", store: tripStore(fedToday: false, away: 1)) { RootView() }
    }

    /// 餵完挑便當；挑好之後貝殼不在窗台上
    func testTripLunch() throws {
        for dark in [false, true] {
            let s = try tripStore(fedToday: true, away: 1)
            XCTAssertTrue(s.state.lunchWaiting(ShotData.writeID, today: s.today))
            try shoot(dark ? "Trip-Lunch-Dark" : "Trip-Lunch", store: s, dark: dark) { RootView() }
        }
        let s = try tripStore(fedToday: true, away: 1)
        s.packLunch(ShotData.writeID, .shell)
        try shoot("Trip-Packed", store: s) { RootView() }
    }

    /// 遠門的明信片自己出來：第一張；到家那張多一隻海星
    func testTripFarCards() throws {
        let one = try tripStore(fedToday: false, away: 2, packs: [Lunch(day: ShotData.today.adding(-1), item: .shell)])
        try shoot("Trip-Card", store: one, settle: 2.5) { RootView() }
        XCTAssertNil(one.state.newFarCard(ShotData.writeID, today: one.today), "看過就記起來")
        let home = try tripStore(fedToday: false, away: 3, packs: [Lunch(day: ShotData.today.adding(-2), item: .shell),
                                                                 Lunch(day: ShotData.today.adding(-1), item: .leaf)])
        XCTAssertFalse(home.state.isTraveling(ShotData.writeID, today: home.today))
        try shoot("Trip-Card-Home", store: home, settle: 2.5) { RootView() }
    }

    /// 明信片頁最上面兩塊遠門；窗台擺滿十樣
    func testTripCollection() throws {
        let s = try tripStore(fedToday: false, away: 3, packs: [Lunch(day: ShotData.today.adding(-2), item: .shell),
                                                              Lunch(day: ShotData.today.adding(-1), item: .leaf)])
        s.route = [.postcards]
        try shoot("Trip-Postcards", store: s) { RootView() }
        try shoot("Trip-Shelf", store: s, settle: 0.4) {
            ZStack(alignment: .top) {
                HomeScene(view: .baobing, sky: 392, width: 402, moving: false)
                KeepsakeShelf(items: Keepsake.allCases, sky: 392, width: 402)
            }
            .frame(width: 402)
        }
    }

    /// 八扇有東西的窗
    func testTripThings() throws {
        let s = try funStore(fed: 12, name: nil)
        for view in HomeView.allCases where !HomeThing.left(view, in: s.state).isEmpty {
            try shoot("Things-\(view.rawValue)", store: s, settle: 0.4) {
                HomeScene(view: view, sky: 392, width: 402, moving: false, open: true,
                          things: HomeThing.left(view, in: s.state), balloon: true)
            }
        }
    }

    // MARK: 完整版（2026-12-23）

    /// 付費頁，伺服器還沒接上的樣子：只列 5 隻和窗外風景。價格要看模擬器連不連得到 App Store
    func testPaywall() throws {
        for dark in [false, true] {
            let s = try makeStore(ShotData.state())
            try shoot(dark ? "Paywall-Dark" : "Paywall", store: s, dark: dark) {
                RootView().sheet(isPresented: .constant(true)) { PaywallSheet().environment(s) }
            }
        }
    }

    /// 付費頁，伺服器接上之後：多 AI 規劃和季稽核兩列
    func testPaywallAI() throws {
        #if DEBUG
        let ai = AIClient.shared
        let oldBase: String = ai.baseURLOverride
        let oldToken: String = ai.devTokenSetting
        ai.baseURLOverride = "https://10.255.255.1"
        ai.devTokenSetting = "screenshot"
        defer {
            ai.baseURLOverride = oldBase
            ai.devTokenSetting = oldToken
        }
        XCTAssertTrue(ai.serverReady)
        for dark in [false, true] {
            let s = try makeStore(ShotData.state())
            try shoot(dark ? "Paywall-AI-Dark" : "Paywall-AI", store: s, dark: dark) {
                RootView().sheet(isPresented: .constant(true)) { PaywallSheet().environment(s) }
            }
        }
        #else
        throw XCTSkip("Paywall-AI 要 Debug 建置（用測試區的伺服器網址）")
        #endif
    }

    /// 挑風景：沒買（每週自動換打勾、右邊寫完整版）、買了而且挑了海邊（深色）
    func testHomeViews() throws {
        let free = try makeStore(ShotData.state())
        try shoot("Home-Views", store: free) { ShotHomeViews() }
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        let full = try makeStore(ShotData.state())
        full.state.settings.homeView = HomeView.haibian.rawValue
        try shoot("Home-Views-Full-Dark", store: full, dark: true) { ShotHomeViews() }
        #endif
    }

    // MARK: 工具

    /// 截圖放哪：讀 SHOT_DIR；沒設就整組跳過（本機與一般測試不拍）
    private func shotDir() throws -> URL {
        let env = ProcessInfo.processInfo.environment["SHOT_DIR"] ?? ""
        let dir = env.isEmpty
            ? URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("shots", isDirectory: true)
            : URL(fileURLWithPath: env, isDirectory: true)
        guard !env.isEmpty else { throw XCTSkip("沒有 SHOT_DIR，不拍截圖（要拍就設 SHOT_DIR，例如 \(dir.path)）") }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 今天固定 2026-11-28 中午，不存檔、不寫備份
    private func makeStore(_ state: AppState, page: Int = 1) throws -> Store {
        _ = try shotDir()
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = 28; c.hour = 12
        let now = try XCTUnwrap(Calendar.current.date(from: c))
        let s = Store(now: { now }, fileURL: nil, backupDir: nil)
        s.screenReaderOn = { false }
        s.state = state
        // 正式 app 打開時會補上史萊姆
        s.state.ensureSlimes()
        // 直接塞的資料沒經過存檔，成就要自己對一次（正式 app 存檔後會對）
        s.syncAchievements()
        // 塞資料那一下會跳「拿到新貼紙」那一條，會蓋住大標；截圖先收掉（「新」標籤留著）
        while s.achievements.banner != nil { s.achievements.dismissBanner() }
        s.page = page
        // 今天記好了的話，這次打開要自動問的那張先用掉，RootView 不會自己再跳一張卡
        _ = s.takeAsk()
        return s
    }

    /// 掛上視窗、等畫完、存成 <name>.png
    private func shoot<V: View>(_ name: String, store: Store, dark: Bool = false, settle: TimeInterval = 1.5,
                                prepare: (UIView) -> Void = { _ in },
                                inspect: (UIViewController) -> Void = { _ in },
                                @ViewBuilder _ content: () -> V) throws {
        let dir = try shotDir()
        let host = UIHostingController(rootView: AnyView(
            content()
                .environment(store)
                .safeAreaPadding(ScreenshotTests.safe)
        ))
        // 系統的安全區不算，改用上面 safeAreaPadding 給的（跟畫布同一台）
        host.safeAreaRegions = []
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let window = makeWindow()
        window.overrideUserInterfaceStyle = style
        window.rootViewController = host
        window.makeKeyAndVisible()
        spin(1.0)
        // RootView 出現時會照設定的外觀重設每個視窗（VeggieKit 的 Appearance.apply），這裡再蓋回來
        window.overrideUserInterfaceStyle = style
        turnPage(store.page, in: host.view)
        prepare(host.view)
        spin(settle)
        inspect(host)
        let data = capture(window)
        if host.presentedViewController != nil { host.dismiss(animated: false) }
        window.isHidden = true
        window.rootViewController = nil
        spin(0.3)
        let png = try XCTUnwrap(data, "\(name) 沒拍到")
        try png.write(to: dir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func makeWindow() -> UIWindow {
        let frame = CGRect(origin: .zero, size: ScreenshotTests.size)
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: frame)
        window.frame = frame
        // 蓋在 app 自己那個視窗上面
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        return window
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func capture(_ window: UIWindow) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        let scale = window.traitCollection.displayScale
        format.scale = scale > 0 ? scale : 3
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        let image = renderer.image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        return image.pngData()
    }

    /// 分頁是一條橫向 ScrollView（RootView.pager）。scrollPosition 還沒跟上的話，直接把那一頁捲進來
    private func turnPage(_ page: Int, in root: UIView) {
        guard let pager = find(UIScrollView.self, in: root, where: { v in
            v.bounds.width > 0 && v.contentSize.width > v.bounds.width * 2.5
        }) else { return }
        let x = CGFloat(page) * pager.bounds.width
        if abs(pager.contentOffset.x - x) > 1 {
            pager.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        }
    }

    /// 畫面上那一頁的直向捲動：捲到 y（nil 是捲到最底）。三頁各有一條，只動看得到的那一條
    private func scrollPage(in root: UIView, to y: CGFloat?) {
        var all: [UIScrollView] = []
        collect(UIScrollView.self, in: root, into: &all)
        for v in all where v.contentSize.height > v.bounds.height + 1 {
            let mid = v.convert(v.bounds, to: nil).midX
            guard mid > 0, mid < ScreenshotTests.size.width else { continue }
            let bottom = max(0, v.contentSize.height - v.bounds.height + v.adjustedContentInset.bottom)
            v.setContentOffset(CGPoint(x: 0, y: min(y ?? bottom, bottom)), animated: false)
        }
    }

    private func collect<T: UIView>(_ type: T.Type, in view: UIView, into list: inout [T]) {
        if let v = view as? T { list.append(v) }
        for sub in view.subviews { collect(type, in: sub, into: &list) }
    }

    /// 系統分段控制切到某一段：先照字找，找不到就找兩段的那一個。切到了回 true
    private func pickSegment(_ index: Int, title: String, in root: UIView) -> Bool {
        let titled = find(UISegmentedControl.self, in: root, where: { seg in
            (0..<seg.numberOfSegments).contains { seg.titleForSegment(at: $0) == title }
        })
        guard let seg = titled ?? find(UISegmentedControl.self, in: root, where: { $0.numberOfSegments == 2 }) else {
            return false
        }
        let i = (0..<seg.numberOfSegments).first { seg.titleForSegment(at: $0) == title } ?? index
        seg.selectedSegmentIndex = i
        seg.sendActions(for: .valueChanged)
        return true
    }

    private func find<T: UIView>(_ type: T.Type, in view: UIView, where ok: (T) -> Bool) -> T? {
        if let v = view as? T, ok(v) { return v }
        for sub in view.subviews {
            if let hit = find(type, in: sub, where: ok) { return hit }
        }
        return nil
    }

    /// 拍不到、或拍到的跟要的不一樣：寫一行到 _notes.txt，跟截圖一起上傳
    private func note(_ line: String) throws {
        let url = try shotDir().appendingPathComponent("_notes.txt")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try (old + line + "\n").write(to: url, atomically: true, encoding: .utf8)
    }
}

/// 設定：從齒輪推進去的那一頁（Route.settings）。標題列照 RootView 推進去時的樣子（小標題）
private struct ShotSettings: View {
    var body: some View {
        NavigationStack {
            RouteView(route: .settings)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// 設定 → 窗外風景
private struct ShotHomeViews: View {
    var body: some View {
        NavigationStack {
            RouteView(route: .homeView)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

/// 首次設定那一頁（RootView 還沒養任何習慣時放的 OnboardingView），只是對答的 model 由測試給
private struct ShotFirstTalk: View {
    var model: TalkModel

    var body: some View {
        TalkView(model: model, firstTime: true, onCancel: {}, onManual: {}, onRestore: {}, onDone: {})
            .background(Theme.canvas.ignoresSafeArea())
            .tint(Theme.accent)
    }
}

/// 今天頁切換選單「加一個習慣」整頁蓋上來的那一頁（AddHabitView 的外框），只是對答的 model 由測試給
private struct ShotAddHabit: View {
    var model: TalkModel

    var body: some View {
        TalkView(model: model, firstTime: false, onCancel: {}, onManual: {}, onRestore: {}, onDone: {})
            .background(Theme.canvas.ignoresSafeArea())
            .environment(\.domyBottomInset, Sp.s8)
            .tint(Theme.accent)
    }
}

/// 史萊姆總表：一列一隻，由左到右是蛋、幼體、少年、成體、畢業，特徵輪著放
private struct ShotSlimeSheet: View {
    private static let times: [SlimeTrait] = [.morning, .day, .night]
    private static let places: [SlimeTrait] = [.home, .road, .work]
    private static let eases: [Double] = [0, 0.2, 0.6, 1, 1]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(SlimeKind.allCases.enumerated()), id: \.offset) { row, kind in
                HStack(spacing: 0) {
                    ForEach(SlimeStage.allCases, id: \.rawValue) { stage in
                        cell(kind, stage, row: row)
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.surface.ignoresSafeArea())
    }

    private func cell(_ kind: SlimeKind, _ stage: SlimeStage, row: Int) -> some View {
        let col = stage.rawValue
        var traits: [SlimeTrait] = [ShotSlimeSheet.times[(row + col) % 3]]
        if stage >= .teen {
            traits.append(ShotSlimeSheet.places[(row + col) % 3])
            traits.append(.flowers(row % 6 + 1))
        }
        let look = SlimeLook(kind: kind, stage: stage, ease: ShotSlimeSheet.eases[col], traits: traits)
        return SlimeView(look: look, width: SlimeView.fitted(kind, width: 60, height: 56),
                         asleep: stage == .adult && row % 4 == 1, moving: false)
            .padding(.top, 14)
            .frame(maxWidth: .infinity)
    }
}

/// 畫面共用規則那一套資料。
/// 習慣「每天寫作」2026-10-04（星期日）種下，今天 2026-11-28（星期六）。
/// 11 月：記了 1–8、11、13–15、18–21、23–27；回來 10、17（也算記了）；漏掉 9、16；跳過 12、22；28 還沒記。
/// 10 月研究檔只給每週天數（一週從星期日算 6、7、5、6），漏掉哪幾天是這裡挑的：7、21、22、28。
/// 合計 47 節：還沒記是第 47 節，記好是第 48 節。
enum ShotData {
    enum Scenario {
        /// 照共用資料
        case normal
        /// 回來卡：其他一樣，只有 11/27 沒記（還沒記第 46 節、記好第 47 節）
        case back
        /// 放手中：11/24 開始放手兩週（到 12/8），節數停在第 43 節
        case letgo
    }

    static let writeID = "hab-shot-write"
    static let stretchID = "hab-shot-stretch"
    static let planted = DayKey(year: 2026, month: 10, day: 4)
    static let today = DayKey(year: 2026, month: 11, day: 28)
    static let octoberMissed: Set<Int> = [7, 21, 22, 28]
    static let novemberDone: [Int] = [1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 13, 14, 15, 17, 18, 19, 20, 21, 23, 24, 25, 26, 27]
    static let novemberSkips: [Int: String] = [12: "太累", 22: "太忙"]
    static let letgoStart = DayKey(year: 2026, month: 11, day: 24)

    /// trigger：畫布各張寫的開關不一樣（Main 等是「咖啡端上桌」，Back-A、Skip-Dark 是「起床喝完第一杯水」），照那一張的字
    /// second：多養一個「睡前伸展」（11/16 種下、每天都記，今天也記了）
    static func state(_ scenario: Scenario = .normal, trigger: String = "咖啡端上桌", reward: String = "",
                      doneToday: Bool = false, second: Bool = false) -> AppState {
        var s = AppState()
        var n = 0
        func add(_ habit: String, _ kind: LogKind, _ day: DayKey, _ reason: String? = nil) {
            n += 1
            s.records.append(DayRecord(id: "rec-shot-\(n)", habit: habit, kind: kind, day: day,
                                       at: nil, tz: "Asia/Taipei", source: .hold, reason: reason))
        }

        s.habit = Habit(floor: "打開檔案寫一句", trigger: trigger, planted: planted,
                        id: writeID, reward: reward, name: "每天寫作")

        // 10 月
        for d in 4...31 where !octoberMissed.contains(d) {
            add(writeID, .done, DayKey(year: 2026, month: 10, day: d))
        }
        // 11 月
        for d in novemberDone {
            let day = DayKey(year: 2026, month: 11, day: d)
            switch scenario {
            case .normal: break
            case .back: if d == 27 { continue }
            case .letgo: if day >= letgoStart { continue }
            }
            add(writeID, .done, day)
        }
        for (d, reason) in novemberSkips.sorted(by: { $0.key < $1.key }) {
            add(writeID, .leave, DayKey(year: 2026, month: 11, day: d), reason)
        }
        if doneToday, scenario != .letgo { add(writeID, .done, today) }
        if scenario == .letgo {
            // prior：開始前 14 天（11/10–11/23）記了幾天
            s.marks.append(Mark(id: "mark-shot-letgo", habit: writeID, kind: .letgoStart, day: letgoStart,
                                at: nil, tz: "Asia/Taipei", prior: 11))
        }

        // 看過的兩週週報（田・分析最上面那列）。週報的一週照回顧日（預設星期日）結束
        s.seen = [
            ReportSeen(id: "seen-shot-1", habit: writeID, week: DayKey(year: 2026, month: 11, day: 15),
                       at: nil, tz: nil, from: "review"),
            ReportSeen(id: "seen-shot-2", habit: writeID, week: DayKey(year: 2026, month: 11, day: 22),
                       at: nil, tz: nil, from: "review"),
        ]

        if second {
            let stretchPlanted = DayKey(year: 2026, month: 11, day: 16)
            s.others = [Habit(floor: "拉開瑜伽墊伸展一下", trigger: "躺到床上之前", planted: stretchPlanted,
                              id: stretchID, name: "睡前伸展")]
            var d = stretchPlanted
            while d <= today {
                add(stretchID, .done, d)
                d = d.adding(1)
            }
        }
        return s
    }
}

// MARK: - 史萊姆的假資料

extension ShotData {
    /// 共用資料加一次開始四問：成體、顏色到一半
    static func slimeNow() -> AppState {
        var s = state(second: true)
        s.reviews.append(WeeklyReview(date: today.adding(-6), scores: [3, 3, 3, 3], id: "rev-shot-now", habit: writeID))
        return s
    }

    /// 三代：早睡（仙草，畢業）→ 讀一頁書（蝶豆，畢業）→ 每天寫作（芋圓，31 節、少年）
    static func slimeFamily() -> AppState {
        var s = AppState()
        // 假紀錄的時區跟這台模擬器一樣，漏掉的那天才算得出「回來」
        let zone = TimeZone.current.identifier
        func log(_ habit: String, from: DayKey, to: DayKey, missing: Set<Int>) {
            var d = from
            var i = 0
            while d <= to {
                if !missing.contains(i) {
                    s.records.append(DayRecord(id: "\(habit)-\(i)", habit: habit, kind: .done, day: d,
                                               at: nil, tz: zone, source: .hold))
                }
                d = d.adding(1)
                i += 1
            }
        }
        func retire(_ h: Habit, dug: DayKey, nodes: Int, ret: Int) {
            s.pastHabits.append(h)
            // 竹籃最新的排最前面，跟 Store.dig 一樣
            s.basket.insert(Potato(floor: h.floor, trigger: h.trigger, nodes: nodes, ret: ret,
                                   days: DayKey.days(from: h.planted, to: dug) + 1, planted: h.planted, dug: dug,
                                   id: "pot-\(h.id)", habit: h.id), at: 0)
            s.reviews.append(WeeklyReview(date: dug.adding(-7), scores: [5, 5, 4, 5], id: "rev-\(h.id)", habit: h.id))
        }

        let sleep = Habit(floor: "把手機放到客廳", trigger: "躺上床", planted: DayKey(year: 2026, month: 5, day: 1),
                          id: "hab-shot-sleep", name: "早睡")
        let sleepDug = sleep.planted.adding(57)
        log(sleep.id, from: sleep.planted, to: sleepDug, missing: [12, 13, 30])
        retire(sleep, dug: sleepDug, nodes: 55, ret: 2)

        let read = Habit(floor: "讀一頁書", trigger: "坐上捷運", planted: DayKey(year: 2026, month: 7, day: 5),
                         id: "hab-shot-read")
        let readDug = read.planted.adding(95)
        log(read.id, from: read.planted, to: readDug, missing: [9, 20, 33, 51, 70])
        retire(read, dug: readDug, nodes: 91, ret: 5)

        let write = Habit(floor: "打開檔案寫一句", trigger: "咖啡端上桌", planted: today.adding(-31),
                          id: writeID, name: "每天寫作")
        log(write.id, from: write.planted, to: today.adding(-1), missing: [])
        s.habit = write
        s.reviews.append(WeeklyReview(date: today.adding(-6), scores: [3, 3, 3, 3], id: "rev-shot-write", habit: writeID))

        s.slimes = [
            SlimeBirth(habit: sleep.id, kind: .xiancao),
            SlimeBirth(habit: read.id, kind: .diedou, inherit: GeneRef(habit: sleep.id, gene: .time)),
            SlimeBirth(habit: writeID, kind: .taro, inherit: GeneRef(habit: read.id, gene: .flower)),
        ]
        return s
    }

    /// 農場四隻，在養的還是每天寫作（docs/史萊姆-農場-規格.md）：
    /// 早睡（仙草，月之丘，挖出來 5 個月、沒問過：可以問）、讀一頁書（蝶豆，森林，排在之後想養的：等著重新種）、
    /// 多喝水（汽水，池塘，挖出來 40 天、5 天前問過）、散步（薄荷，草原，挖出來 12 天）
    static func slimeFarm() -> AppState {
        var s = slimeFamily()
        let zone = TimeZone.current.identifier
        func graduate(_ h: Habit, dug: DayKey, kind: SlimeKind) {
            var d = h.planted
            var i = 0
            while d <= dug {
                s.records.append(DayRecord(id: "\(h.id)-\(i)", habit: h.id, kind: .done, day: d,
                                           at: nil, tz: zone, source: .hold))
                d = d.adding(1)
                i += 1
            }
            s.pastHabits.append(h)
            // 竹籃最新的排最前面，跟 Store.dig 一樣
            s.basket.insert(Potato(floor: h.floor, trigger: h.trigger, nodes: i, ret: 0,
                                   days: DayKey.days(from: h.planted, to: dug) + 1, planted: h.planted, dug: dug,
                                   id: "pot-\(h.id)", habit: h.id), at: 0)
            s.reviews.append(WeeklyReview(date: dug.adding(-7), scores: [5, 4, 5, 5], id: "rev-\(h.id)", habit: h.id))
            s.slimes.append(SlimeBirth(habit: h.id, kind: kind))
        }

        let waterDug = today.adding(-40)
        graduate(Habit(floor: "倒一杯水", trigger: "走進廚房", planted: waterDug.adding(-60),
                       id: "hab-shot-water", name: "多喝水"), dug: waterDug, kind: .qishui)
        let walkDug = today.adding(-12)
        graduate(Habit(floor: "穿上球鞋走出門", trigger: "吃完晚餐", planted: walkDug.adding(-66),
                       id: "hab-shot-walk", name: "散步"), dug: walkDug, kind: .mint)

        // 多喝水 5 天前問過，還沒到下一次；早睡沒問過
        s.checks.append(BasketCheck(id: "chk-shot-water", potato: "pot-hab-shot-water", day: today.adding(-5),
                                    still: true, at: nil, tz: nil))
        // 讀一頁書答過「最近掉了，想重新種」，排在之後想養的最前面
        s.checks.append(BasketCheck(id: "chk-shot-read", potato: "pot-hab-shot-read", day: today.adding(-9),
                                    still: false, at: nil, tz: nil))
        s.queue = ["讀一頁書"]
        return s
    }

    /// 農場四段都有（docs/史萊姆為主-第二批規格.md 第 1 項）：slimeFarm 再加
    /// 在養的第二隻（睡前伸展，昨天才種、還沒餵過，是蛋）、收起來的一個（背單字，做了 12 天）、之後想養的三籤
    static func slimeFarmAll() -> AppState {
        var s = slimeFarm()
        let zone = TimeZone.current.identifier
        s.others = [Habit(floor: "拉開瑜伽墊伸展一下", trigger: "躺到床上之前", planted: today.adding(-1),
                          id: stretchID, name: "睡前伸展")]
        let shelved = Habit(floor: "背五個單字", trigger: "等公車的時候", planted: today.adding(-80),
                            id: "hab-shot-words", name: "背單字")
        for i in 0..<12 {
            s.records.append(DayRecord(id: "\(shelved.id)-\(i)", habit: shelved.id, kind: .done,
                                       day: shelved.planted.adding(i), at: nil, tz: zone, source: .hold))
        }
        s.pastHabits.append(shelved)
        s.queue = ["讀一頁書", "早上喝一杯水", "每週打給爸媽"]
        return s
    }
}
