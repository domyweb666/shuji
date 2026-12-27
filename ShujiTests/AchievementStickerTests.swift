import XCTest
@testable import Shuji

/// 成就貼紙（2026-12-13，照豆鍵）：進度環的數字、「新」的標記、設定頁那一排怎麼挑
@MainActor
final class AchievementStickerTests: XCTestCase {
    private let p = DayKey(year: 2026, month: 11, day: 1)

    /// 一個習慣、預計 4 天、記了 4 天（第一天重複記一筆），竹籃一顆舊地瓜（10 節、回來 2 次）
    private func sampleState() -> AppState {
        var st = AppState()
        st.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: p, id: "h1", estimatedDays: 4)
        for d in [0, 1, 3, 4] {
            st.records.append(DayRecord(id: "r\(d)", habit: "h1", kind: .done, day: p.adding(d), at: nil, tz: nil, source: .hold, reason: nil))
        }
        st.records.append(DayRecord(id: "dup", habit: "h1", kind: .done, day: p, at: nil, tz: nil, source: .hold, reason: nil))
        st.basket = [Potato(floor: "舊的", trigger: "刷完牙", nodes: 10, ret: 2, days: 20, planted: p.adding(-30), dug: p.adding(-5))]
        return st
    }

    // MARK: 進度

    func testPercentIsCappedAndSafe() {
        XCTAssertEqual(VeggieProgress(value: 14, goal: 30).percent, 46)
        XCTAssertEqual(VeggieProgress(value: 1, goal: 3).percent, 33)
        XCTAssertEqual(VeggieProgress(value: 40, goal: 30).percent, 100, "數超過只到 100")
        XCTAssertEqual(VeggieProgress(value: 40, goal: 30).shownValue, 30, "畫面上寫到目標為止")
        XCTAssertEqual(VeggieProgress(value: -2, goal: 5).percent, 0)
        XCTAssertEqual(VeggieProgress(value: 3, goal: 0).percent, 0, "目標 0 不會除以零")
    }

    func testProgressCountsNodesReturnsAndBasket() {
        let st = sampleState()
        let prog = ShujiAchievements.progress(st, today: p.adding(5))
        XCTAssertEqual(ShujiAchievements.totalNodes(st), 14)
        XCTAssertEqual(prog["node30"], VeggieProgress(value: 14, goal: 30))
        XCTAssertEqual(prog["node30"]?.percent, 46)
        XCTAssertEqual(prog["node365"]?.goal, 365)
        XCTAssertEqual(prog["potato3"], VeggieProgress(value: 1, goal: 3))
        XCTAssertEqual(prog["return5"]?.goal, 5)
        XCTAssertEqual(prog["estimate"], VeggieProgress(value: 4, goal: 4))
        XCTAssertEqual(prog["halfway"]?.goal, 2, "預計 4 天，一半是 2")
    }

    func testOneShotAchievementsHaveNoRing() {
        let prog = ShujiAchievements.progress(sampleState(), today: p.adding(5))
        for id in ["node1", "return1", "skipReason", "review1", "letgoPass", "twoHabits", "potato1"] {
            XCTAssertNil(prog[id], "\(id) 做過一次就算，沒有進度環")
        }
        let ids = Set(ShujiAchievements.all.map(\.id))
        XCTAssertTrue(Set(prog.keys).isSubset(of: ids), "進度只給有的成就")
    }

    func testProgressAgreesWithEarned() {
        let t = p.adding(5)
        let st = sampleState()
        let earned = ShujiAchievements.earned(st, today: t)
        for (id, pr) in ShujiAchievements.progress(st, today: t) {
            XCTAssertEqual(pr.percent >= 100, earned.contains(id), "\(id)：進度滿了就是拿到了，沒滿就是沒拿到")
        }
    }

    func testHalfwayUsesFurthestHabitWithOddDays() {
        var st = AppState()
        st.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: p, id: "h1", estimatedDays: 5)
        for d in [0, 1, 2] {
            st.records.append(DayRecord(id: "r\(d)", habit: "h1", kind: .done, day: p.adding(d), at: nil, tz: nil, source: .hold, reason: nil))
        }
        let t = p.adding(3)
        let prog = ShujiAchievements.progress(st, today: t)
        XCTAssertEqual(prog["halfway"], VeggieProgress(value: 3, goal: 3), "預計 5 天，記到 3 天算一半")
        XCTAssertTrue(ShujiAchievements.earned(st, today: t).contains("halfway"))
        XCTAssertEqual(prog["estimate"], VeggieProgress(value: 3, goal: 5))
    }

    func testNoEstimateMeansNoHalfwayRing() {
        var st = AppState()
        st.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: p, id: "h1")
        let prog = ShujiAchievements.progress(st, today: p.adding(2))
        XCTAssertNil(prog["halfway"], "舊的習慣沒有預計天數，不畫環")
        XCTAssertNil(prog["estimate"])
    }

    // MARK: 新拿到的

    func testFreshAfterSyncUntilSeen() {
        let book = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: nil)
        book.sync(earned: ["node1"])
        XCTAssertFalse(book.isFresh("node1"), "第一次對：舊的不標新")
        book.sync(earned: ["node1", "node7"])
        XCTAssertTrue(book.isFresh("node7"))
        book.markSeen("node7")
        XCTAssertFalse(book.isFresh("node7"))
        book.sync(earned: ["node1", "node7", "potato1"])
        book.reset()
        XCTAssertTrue(book.fresh.isEmpty, "全部清除也清掉「新」")
    }

    func testFreshIsSaved() {
        let suite = "shuji.test.stickers.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let book = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: defaults)
        book.sync(earned: [])
        book.sync(earned: ["node1"])
        let again = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: defaults)
        XCTAssertTrue(again.isFresh("node1"), "關掉再開還是新的")
        again.markSeen("node1")
        let third = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: defaults)
        XCTAssertFalse(third.isFresh("node1"))
    }

    // MARK: 設定頁那一排

    func testStripOrderNewThenRecentThenNear() {
        let book = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: nil)
        let day1 = Date(timeIntervalSince1970: 1_000_000)
        let day2 = Date(timeIntervalSince1970: 2_000_000)
        book.sync(earned: [], now: day1)
        book.sync(earned: ["node1"], now: day1)
        book.markSeen("node1")
        book.sync(earned: ["node1", "return1"], now: day2)
        book.markSeen("return1")
        book.sync(earned: ["node1", "return1", "node7"], now: day2)
        let progress = [
            "node30": VeggieProgress(value: 14, goal: 30),
            "potato3": VeggieProgress(value: 2, goal: 3),
            "node365": VeggieProgress(value: 0, goal: 365),
        ]
        let ids = book.strip(progress: progress).map(\.id)
        XCTAssertEqual(ids, ["node7", "return1", "node1", "potato3", "node30"],
                       "新的最前面，再來最近拿到的，再來快拿到的（數到 0 的不放）")
    }

    func testStripNeverEmptyForNewUser() {
        let book = VeggieAchievementBook(app: "test", all: ShujiAchievements.all, defaults: nil)
        let ids = book.strip(progress: [:]).map(\.id)
        XCTAssertEqual(ids, ["node1", "node7", "node30"], "什麼都還沒有：放最前面三張還沒拿到的")
    }

    func testEveryAchievementHasAKnownGroupNote() {
        for a in ShujiAchievements.all {
            XCTAssertNotNil(ShujiAchievements.groupNotes[a.group], "\(a.group) 要有小字")
        }
    }

    // MARK: 徽章（2026-12-27 貼紙改素徽章，全部程式畫）

    func testEveryAchievementHasItsOwnBadge() {
        var seen: [BadgeSpec] = []
        for a in ShujiAchievements.all {
            let spec: BadgeSpec? = StickerArt.known(a.id)
            XCTAssertNotNil(spec, "\(a.id) 要有自己的徽章")
            if let spec {
                XCTAssertFalse(seen.contains(spec), "\(a.id) 跟別的徽章長得一樣")
                seen.append(spec)
            }
        }
        XCTAssertNil(StickerArt.known("沒有這個代號"))
        XCTAssertEqual(StickerArt.spec("沒有這個代號"), StickerArt.fallback, "不認得的代號用保底那一枚")
    }

    func testBadgeFormFollowsGroup() {
        let forms: [String: BadgeForm] = ["一天一天": .coin, "回來": .shield, "長大": .hexagon, "養成了": .plate]
        for a in ShujiAchievements.all {
            XCTAssertEqual(StickerArt.spec(a.id).form, forms[a.group], "\(a.id) 的形狀照分組")
        }
    }

    func testDayBadgesShowTheirNumber() {
        for g in ShujiAchievements.nodeGoals {
            XCTAssertEqual(StickerArt.spec(g.id).mark, BadgeMark.number("\(g.goal)"), "\(g.id) 中間是天數")
        }
    }
}
