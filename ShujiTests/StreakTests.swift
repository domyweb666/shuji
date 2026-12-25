import XCTest
@testable import Shuji

/// 連續天數（完整版第 7 項，Core/Streak.swift）：跳過不算斷也不加一、漏掉才斷、放手不算、今天還沒做不算斷
private let streakToday = DayKey("2026-11-22")!

private struct StreakField {
    var s = AppState()

    init(planted: DayKey) {
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "起床喝完第一杯水", planted: planted, id: "hab")
    }

    mutating func done(_ d: DayKey) { add(.done, d, nil) }
    mutating func leave(_ d: DayKey, _ reason: String = "太累") { add(.leave, d, reason) }

    private mutating func add(_ kind: LogKind, _ d: DayKey, _ reason: String?) {
        s.records.append(DayRecord(id: "rec-\(s.records.count)", habit: "hab", kind: kind, day: d,
                                   at: nil, tz: "Asia/Taipei", source: .hold, reason: reason))
    }

    /// 幾天前到幾天前（含），每天都做
    mutating func doneRun(from a: Int, to b: Int) {
        for i in stride(from: a, through: b, by: -1) { done(streakToday.adding(-i)) }
    }

    mutating func letgo(start: DayKey, end: DayKey?) {
        s.marks.append(Mark(id: "mark-\(s.marks.count)", habit: "hab", kind: .letgoStart, day: start,
                            at: nil, tz: nil, prior: 10))
        if let end {
            s.marks.append(Mark(id: "mark-\(s.marks.count)", habit: "hab", kind: .letgoEnd, day: end,
                                at: nil, tz: nil, prior: 10, recalled: 10, pass: true))
        }
    }

    func streak() -> Int? { s.streak(today: streakToday) }
}

final class StreakTests: XCTestCase {
    private let t = streakToday

    func testNoHabitIsNil() {
        XCTAssertNil(AppState().streak(today: t))
        XCTAssertNil(AppState().streakLine(today: t, full: true))
    }

    /// 今天還沒做：數到昨天為止，不算斷
    func testTodayNotDoneYet() {
        var f = StreakField(planted: t.adding(-12))
        f.doneRun(from: 12, to: 1)
        XCTAssertEqual(f.streak(), 12)
        XCTAssertEqual(f.s.streakLine(today: t, full: true), "連著 12 天")
    }

    /// 今天做了就加一
    func testTodayDoneCounts() {
        var f = StreakField(planted: t.adding(-12))
        f.doneRun(from: 12, to: 0)
        XCTAssertEqual(f.streak(), 13)
    }

    /// 今天跳過：不加一，也不算斷
    func testTodaySkipped() {
        var f = StreakField(planted: t.adding(-5))
        f.doneRun(from: 5, to: 1)
        f.leave(t)
        XCTAssertEqual(f.streak(), 5)
    }

    /// 跳過連在一起（三天）：前後接得起來，那三天不加
    func testSkipsInARow() {
        var f = StreakField(planted: t.adding(-12))
        f.doneRun(from: 12, to: 8)   // 5 天
        f.leave(t.adding(-7))
        f.leave(t.adding(-6))
        f.leave(t.adding(-5))
        f.doneRun(from: 4, to: 1)    // 4 天
        XCTAssertEqual(f.streak(), 9)
    }

    /// 漏掉（沒做也沒跳過）才斷：只數漏掉之後的
    func testMissedBreaks() {
        var f = StreakField(planted: t.adding(-10))
        f.doneRun(from: 10, to: 4)
        // 3 天前漏掉
        f.doneRun(from: 2, to: 1)
        XCTAssertEqual(f.streak(), 2)
    }

    /// 昨天漏掉、今天還沒做：0，那一行不出現；今天做了就是 1
    func testAfterMissStartsOver() {
        var f = StreakField(planted: t.adding(-10))
        f.doneRun(from: 10, to: 2)
        XCTAssertEqual(f.streak(), 0)
        XCTAssertNil(f.s.streakLine(today: t, full: true), "0 天不寫")
        f.done(t)
        XCTAssertEqual(f.streak(), 1)
        XCTAssertEqual(f.s.streakLine(today: t, full: true), "連著 1 天")
    }

    /// 隔天補跳過昨天，接回來
    func testBackfilledSkipReconnects() {
        var f = StreakField(planted: t.adding(-10))
        f.doneRun(from: 10, to: 2)
        XCTAssertEqual(f.streak(), 0)
        f.leave(t.adding(-1), "生病")
        XCTAssertEqual(f.streak(), 9)
    }

    /// 放手結束了：那兩週不算天數也不算斷，前後接起來
    func testLetGoFinished() {
        var f = StreakField(planted: t.adding(-29))
        f.doneRun(from: 29, to: 20)  // 10 天
        f.letgo(start: t.adding(-19), end: t.adding(-5))
        f.doneRun(from: 5, to: 1)    // 5 天（結束那天起照常記）
        XCTAssertEqual(f.streak(), 15)
    }

    /// 放手中：數字停在放手前
    func testLetGoRunning() {
        var f = StreakField(planted: t.adding(-15))
        f.doneRun(from: 15, to: 6)   // 10 天
        f.letgo(start: t.adding(-5), end: nil)
        XCTAssertEqual(f.streak(), 10)
    }

    /// 種下那天之前不數；剛種下還沒做是 0
    func testStopsAtPlanted() {
        var f = StreakField(planted: t.adding(-3))
        XCTAssertEqual(f.streak(), 0)
        f.doneRun(from: 3, to: 0)
        XCTAssertEqual(f.streak(), 4)
    }

    /// 撤銷的那一筆不算
    func testUndoneRecordIgnored() {
        var f = StreakField(planted: t.adding(-4))
        f.doneRun(from: 4, to: 1)
        let i = f.s.records.firstIndex { $0.day == t.adding(-2) }!
        f.s.records[i].deletedAt = "2026-11-21T00:00:00Z"
        XCTAssertEqual(f.streak(), 1)
    }

    /// 只有完整版、設定開著才出那一行
    func testLineNeedsFullAndSetting() {
        var f = StreakField(planted: t.adding(-6))
        f.doneRun(from: 6, to: 1)
        XCTAssertNil(f.s.streakLine(today: t, full: false), "沒買不顯示")
        XCTAssertEqual(f.s.streakLine(today: t, full: true), "連著 6 天")
        f.s.settings.streakOn = false
        XCTAssertNil(f.s.streakLine(today: t, full: true), "設定關掉不顯示")
    }

    /// 那一行只寫數字，不寫斷了、歸零、可惜；也不撞分析頁的禁用詞
    func testLineWords() {
        for n in [1, 2, 12, 100] {
            let line = StreakWords.line(n) ?? ""
            for w in ["斷", "歸零", "可惜", "失敗", "！"] {
                XCTAssertFalse(line.contains(w), "「\(line)」有「\(w)」")
            }
            for w in Copy.forbidden { XCTAssertFalse(line.contains(w), "「\(line)」有禁用詞「\(w)」") }
        }
        XCTAssertNil(StreakWords.line(0))
    }

    /// 成就照舊不數連續
    func testNoStreakAchievement() {
        XCTAssertFalse(ShujiAchievements.all.contains { $0.id.contains("streak") })
    }
}
