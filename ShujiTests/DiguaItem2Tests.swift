import XCTest
@testable import Shuji

/// 多米 2026-12-10 習慣地瓜第 2 項：預設全部設定好、我的習慣用挑的、成就、田的預計卡
@MainActor
final class DiguaItem2Tests: XCTestCase {
    private func makeStore() -> Store {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 10; c.hour = 12
        let now = Calendar.current.date(from: c)!
        let s = Store(now: { now }, fileURL: nil, backupDir: nil)
        s.screenReaderOn = { false }
        return s
    }

    // MARK: 預設

    func testPlantFillsEveryFieldButKeepsGivenOnes() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團按計時器", trigger: "刷完牙", rival: "滑手機")
        let h = try! XCTUnwrap(s.state.habit)
        XCTAssertEqual(h.rival, "滑手機", "規劃時給的不蓋")
        XCTAssertEqual(h.backup, HabitPresets.mind.backup[0], "照這類（靜坐）補上預設")
        XCTAssertFalse(h.why.isEmpty)
        XCTAssertFalse(h.block.isEmpty)
        XCTAssertFalse(h.reward.isEmpty)
        XCTAssertTrue(h.isOwn(.rival))
        XCTAssertFalse(h.isOwn(.backup), "補上的還算預設")
        XCTAssertEqual(Set(h.presets), ["backup", "why", "block", "reward"])
    }

    func testUnknownHabitGetsGeneralDefaults() {
        let k = HabitPresets.kind(name: "", floor: "摸一下貓")
        XCTAssertTrue(k.keywords.isEmpty, "猜不到用通用的")
        XCTAssertEqual(HabitPresets.kind(name: "寫作", floor: "摸一下貓").backup, HabitPresets.writing.backup, "名稱先看")
    }

    func testPickingAnOptionMakesItOwn() {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let preset = s.state.habit!.backup
        s.setHabitField(.backup, preset)
        XCTAssertTrue(s.state.habit!.isOwn(.backup), "挑了跟預設一樣的也算自己選過")
        XCTAssertEqual(s.state.habit!.backup, preset)
        s.setHabitField(.reward, "  吃一顆糖 ")
        XCTAssertEqual(s.state.habit!.reward, "吃一顆糖")
        XCTAssertEqual(s.state.changes.count, 0, "rival、block、reward 不在改版紀錄的欄位裡；backup 沒變也不記")
        s.setHabitField(.trigger, "刷完牙")
        XCTAssertEqual(s.state.changes.last?.field, .trigger)
        s.setHabitField(.why, "   ")
        XCTAssertFalse(s.state.habit!.why.isEmpty, "空白不收")
    }

    func testOptionsPutCurrentFirstWithoutDuplicates() {
        var h = Habit(floor: "讀一頁書", trigger: "上床前", planted: DayKey(year: 2026, month: 12, day: 1))
        h.backup = "自己寫的備案"
        let o = HabitPresets.options(.backup, for: h)
        XCTAssertEqual(o.first, "自己寫的備案")
        XCTAssertEqual(o.count, Set(o).count)
        XCTAssertLessThanOrEqual(o.count, 6)
        XCTAssertTrue(o.contains(HabitPresets.reading.backup[0]))
    }

    func testMigrationFillsOldHabitsWithoutOverwriting() {
        var st = AppState()
        st.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: DayKey(year: 2026, month: 11, day: 1), why: "自己寫的")
        st.others = [Habit(floor: "換上球鞋出門", trigger: "下班進家門", planted: DayKey(year: 2026, month: 11, day: 2))]
        st.migrateFields()
        XCTAssertEqual(st.habit?.why, "自己寫的")
        XCTAssertTrue(st.habit!.isOwn(.why))
        XCTAssertEqual(st.habit?.backup, HabitPresets.reading.backup[0])
        XCTAssertEqual(st.others.first?.backup, HabitPresets.exercise.backup[0])
        let again = st
        st.migrateFields()
        XCTAssertEqual(st, again, "補過一次就不會再動")
    }

    func testPresetBackupStillGetsTheObstaclePrompt() {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        XCTAssertFalse(s.state.habit!.backup.isEmpty)
        XCTAssertTrue(s.state.obstaclePromptReady(today: s.today.adding(7)), "預設的不順的時候不算想過")
        s.setHabitField(.backup, "睡前聽有聲書")
        XCTAssertFalse(s.state.obstaclePromptReady(today: s.today.adding(7)))
    }

    func testHabitPresetsSurviveCoding() throws {
        var h = Habit(floor: "讀一頁書", trigger: "上床前", planted: DayKey(year: 2026, month: 12, day: 1))
        HabitPresets.fillEmpty(&h)
        let back = try JSONDecoder().decode(Habit.self, from: JSONEncoder().encode(h))
        XCTAssertEqual(back, h)
        let old = #"{"floor":"讀一頁書","trigger":"上床前","planted":"2026-11-01"}"#
        XCTAssertEqual(try JSONDecoder().decode(Habit.self, from: Data(old.utf8)).presets, [])
    }

    // MARK: 成就

    func testFirstNodeUnlocksWithBanner() {
        let s = makeStore()
        XCTAssertEqual(s.achievements.count, 0)
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.logToday()
        XCTAssertTrue(s.achievements.isUnlocked("node1"))
        XCTAssertEqual(s.achievements.banner?.id, "node1")
        s.achievements.dismissBanner()
        XCTAssertNil(s.achievements.banner)
    }

    func testFirstSyncIsSilent() {
        let book = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: nil)
        book.sync(earned: ["node1", "node7"])
        XCTAssertEqual(book.count, 2, "第一次對：已經達成的直接記下")
        XCTAssertNil(book.banner, "但不跳一整排提示")
        book.sync(earned: ["node1", "node7", "return1"])
        XCTAssertEqual(book.banner?.id, "return1")
        book.sync(earned: [])
        XCTAssertEqual(book.count, 3, "拿到的不會被拿走")
    }

    func testEarnedCountsWithoutStreaks() {
        var st = AppState()
        let p = DayKey(year: 2026, month: 11, day: 1)
        st.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: p, id: "h1", estimatedDays: 4)
        for d in [0, 1, 3, 4] {
            st.records.append(DayRecord(id: "r\(d)", habit: "h1", kind: .done, day: p.adding(d), at: nil, tz: nil, source: .hold, reason: nil))
        }
        st.records.append(DayRecord(id: "dup", habit: "h1", kind: .done, day: p, at: nil, tz: nil, source: .hold, reason: nil))
        st.basket = [Potato(floor: "舊的", trigger: "刷完牙", nodes: 10, ret: 2, days: 20, planted: p.adding(-30), dug: p.adding(-5))]
        let e = ShujiAchievements.earned(st, today: p.adding(5))
        XCTAssertEqual(ShujiAchievements.totalNodes(st), 14, "同一天記兩筆算一節；舊竹籃地瓜也算")
        XCTAssertTrue(e.isSuperset(of: ["node1", "node7", "return1", "halfway", "estimate", "potato1"]))
        XCTAssertFalse(e.contains("node30"))
        XCTAssertFalse(e.contains("potato3"))
        XCTAssertFalse(e.contains("twoHabits"))
        XCTAssertFalse(ShujiAchievements.all.contains { $0.id.contains("streak") }, "不數連續")
        XCTAssertEqual(Set(ShujiAchievements.all.map(\.id)).count, ShujiAchievements.all.count, "代號不重複")
    }

    // MARK: 田的預計卡

    func testFieldEstimate() {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前", estimatedDays: 60)
        var e = try! XCTUnwrap(s.state.fieldEstimate(today: s.today))
        XCTAssertEqual(e.dayNumber, 1)
        XCTAssertEqual(e.total, 60)
        XCTAssertFalse(e.guessed)
        XCTAssertEqual(e.stage, 0)
        s.logToday()
        e = s.state.fieldEstimate(today: s.today)!
        XCTAssertEqual(e.done, 1)
        XCTAssertNotNil(e.finish)
        XCTAssertEqual(s.state.fieldEstimate(today: s.today.adding(9))?.dayNumber, 10)
    }

    func testFieldEstimateGuessesForOldHabits() {
        var st = AppState()
        let p = DayKey(year: 2026, month: 11, day: 1)
        st.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: p, id: "h1")
        let e = try! XCTUnwrap(st.fieldEstimate(today: p.adding(20)))
        XCTAssertTrue(e.guessed)
        XCTAssertEqual(e.total, HabitDifficulty.medium.days)
        XCTAssertNotNil(e.finish)
        XCTAssertNil(AppState().fieldEstimate(today: p))
    }
}
