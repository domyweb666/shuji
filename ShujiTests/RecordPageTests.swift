import XCTest
@testable import Shuji

/// 紀錄頁（原本的田，2026-12-13 多米選：月曆 A、分析 B）要的新數字。
/// 2026-11-22 是星期日（預設回顧日），那週是 11/16 到 11/22
private let T = DayKey("2026-11-22")!

private struct Field {
    var s = AppState()

    init(planted: DayKey) {
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "起床喝完第一杯水", planted: planted, id: "hab")
        s.settings.reviewDay = 0
    }

    mutating func done(_ d: DayKey) { add(.done, d, nil) }
    mutating func leave(_ d: DayKey, _ reason: String) { add(.leave, d, reason) }

    private mutating func add(_ kind: LogKind, _ d: DayKey, _ reason: String?) {
        s.records.append(DayRecord(id: "rec-\(s.records.count)", habit: "hab", kind: kind, day: d,
                                   at: nil, tz: "Asia/Taipei", source: .hold, reason: reason))
    }

    /// 從種下那天到 last，照 rule 決定記不記
    mutating func fill(to last: DayKey, _ rule: (DayKey) -> Bool = { _ in true }) {
        var d = s.habit!.planted
        while d <= last {
            if rule(d) { done(d) }
            d = d.adding(1)
        }
    }
}

private func isWeekend(_ d: DayKey) -> Bool { d.weekday == 0 || d.weekday == 6 }

final class RecordPageTests: XCTestCase {
    /// 8 週前的星期一種下，平日才記，上上週五漏一天
    private func weekdays() -> Field {
        var f = Field(planted: T.adding(-55))
        f.fill(to: T) { !isWeekend($0) && $0 != T.adding(-9) }
        return f
    }

    // MARK: 右上「全部習慣」的數字

    func testAllHabitsCount() {
        let p = DayKey("2026-11-01")!
        var s = AppState()
        s.habit = Habit(floor: "寫一句", trigger: "起床", planted: p.adding(10), id: "now")
        XCTAssertEqual(s.allHabitsCount, 0, "沒有就是 0，膠囊不寫數字")
        s.pastHabits = [Habit(floor: "讀一頁書", trigger: "上床前", planted: p, id: "old")]
        s.queue = ["跑步", "伸展"]
        s.basket = [Potato(floor: "喝水", trigger: "起床", nodes: 60, ret: 0, days: 60, planted: p, dug: p,
                           id: "pt", habit: "dug")]
        XCTAssertEqual(s.allHabitsCount, 4, "竹籃 1＋種到一半 1＋排隊 2")
    }

    // MARK: 大標題下面那一行（2026-12-23 介面重新規劃：第一行直接講答案）

    func testAnswerLine() {
        var e = FieldEstimate(dayNumber: 24, done: 20, total: 66, guessed: false, finish: DayKey("2027-02-14")!,
                              recentDone: 12, recentDays: 14)
        XCTAssertEqual(RecordWords.answer(e, today: T), "照這樣做下去，明年 2 月中會養成。", "跨年要寫明年")
        e.finish = DayKey("2026-12-03")!
        XCTAssertEqual(RecordWords.answer(e, today: T), "照這樣做下去，12 月初會養成。")
        e.finish = DayKey("2026-12-28")!
        XCTAssertEqual(RecordWords.answer(e, today: T), "照這樣做下去，12 月底會養成。")
        XCTAssertEqual([1, 10, 11, 20, 21, 31].map { RecordWords.part($0) }, ["初", "初", "中", "中", "底", "底"])

        e.recentDays = 0
        XCTAssertNil(RecordWords.answer(e, today: T), "種下第一天還沒有步調，不寫")
        e.recentDays = 14
        e.finish = nil
        XCTAssertNil(RecordWords.answer(e, today: T), "推不出日期，不寫")

        e.done = 66
        XCTAssertEqual(RecordWords.answer(e, today: T), "預計的 66 天走完了。")
        e.guessed = true
        XCTAssertNil(RecordWords.answer(e, today: T), "天數是猜的（舊習慣沒有預估），走完了也不寫")
    }

    /// 從真的紀錄算出來的那一句：種了 8 週、平日才記，一定推得出日期
    func testAnswerLineFromRecords() {
        let s = weekdays().s
        let e = s.fieldEstimate(today: T)!
        XCTAssertNotNil(e.finish)
        let line = RecordWords.answer(e, today: T)
        XCTAssertEqual(line?.hasPrefix("照這樣做下去，"), true)
        XCTAssertEqual(line?.hasSuffix("養成。"), true)
        for w in Copy.forbidden { XCTAssertEqual(line?.contains(w), false, "有禁用詞「\(w)」") }

        var first = Field(planted: T)
        first.done(T)
        XCTAssertNil(RecordWords.answer(first.s.fieldEstimate(today: T)!, today: T), "種下當天不寫")
    }

    // MARK: 分析 B 的大圖

    func testRecordChart() {
        let c = weekdays().s.recordChart(today: T)!
        XCTAssertEqual(c.rows.count, RecordChart.weeks)
        XCTAssertEqual(c.rows.map(\.done), [5, 5, 4, 5])
        XCTAssertEqual(c.rows.map(\.start.short), ["10/26", "11/2", "11/9", "11/16"])
        XCTAssertEqual(c.rows.map(\.current), [false, false, false, true])
        XCTAssertEqual(c.usualText, "4–5")
        XCTAssertEqual(c.thisWeek, 5)
        XCTAssertEqual(c.total, 39, "8 週 40 個平日漏 1 天")
    }

    func testRecordChartSameAndShort() {
        var f = Field(planted: T.adding(-55))
        f.fill(to: T.adding(-1))
        let c = f.s.recordChart(today: T)!
        XCTAssertEqual(c.usualText, "7", "一樣多只寫一個數字")
        XCTAssertEqual(c.thisWeek, 6, "今天還沒記")

        var g = Field(planted: T.adding(-10))
        g.fill(to: T.adding(-1))
        let short = g.s.recordChart(today: T)!
        XCTAssertEqual(short.rows.count, 2, "種下不到 4 週，條數照實際")
        XCTAssertNil(short.usualText, "前面沒有完整週，平常那格不出")
        XCTAssertNil(AppState().recordChart(today: T))
    }

    // MARK: 星期幾

    func testWeekdayRates() {
        let r = weekdays().s.weekdayRates(today: T)!
        XCTAssertEqual(r.map(\.name), ["一", "二", "三", "四", "五", "六", "日"])
        XCTAssertEqual(r.map(\.low), [false, false, false, false, false, true, true], "週末明顯少")
        XCTAssertEqual(r[4].done, 7, "漏了一個星期五")
        XCTAssertEqual(r[4].days, 8)
        XCTAssertEqual(r[6].days, 7, "今天星期日還沒記，不算")
    }

    func testWeekdayRatesEvenOrFew() {
        var f = Field(planted: T.adding(-55))
        f.fill(to: T.adding(-1))
        XCTAssertEqual(f.s.weekdayRates(today: T)?.contains { $0.low }, false, "每天差不多就不標")

        var g = Field(planted: T.adding(-5))
        g.fill(to: T.adding(-1))
        XCTAssertNil(g.s.weekdayRates(today: T), "每個星期幾至少兩天才出")
    }

    // MARK: 跳過原因那一列

    func testSkipLine() {
        var f = weekdays()
        f.leave(T.adding(-15), "出門")
        f.leave(T.adding(-8), "加班")
        XCTAssertNil(f.s.skipLine(today: T), "不到 3 次不出")
        f.leave(T.adding(-1), "加班")
        XCTAssertEqual(f.s.skipLine(today: T), "加班 2・出門 1")
        XCTAssertEqual(f.s.skipCounts(today: T), [SkipCount(reason: "加班", n: 2), SkipCount(reason: "出門", n: 1)])
        XCTAssertEqual(f.s.fieldCards(today: T).skips, SkipCard(answer: "加班", list: "加班 2 次、出門 1 次"),
                       "舊的跳過卡照舊")
    }

    // MARK: 幾點做的圓圈

    func testClockLabels() {
        // 早上 7 點（從凌晨四點起算 180 分）
        let morning = UsualTime(points: Array(repeating: 180, count: 10))!
        XCTAssertEqual(morning.text, "早上 7 點多")
        XCTAssertEqual(morning.hourLabel, "7 點")
        XCTAssertEqual(morning.dayPart, "早上")
        XCTAssertEqual(morning.clockStart, 0.25, accuracy: 1e-9, "6 點到 8 點那段，從 6 點開始")
        XCTAssertEqual(morning.clockLength, 120.0 / 1440, accuracy: 1e-9)

        // 半夜 12 點半：那段跨過半夜 12 點
        let night = UsualTime(points: Array(repeating: 1230, count: 10))!
        XCTAssertEqual(night.hourLabel, "12 點")
        XCTAssertEqual(night.dayPart, "半夜")
        XCTAssertEqual(night.clockStart, 1410.0 / 1440, accuracy: 1e-9)
        XCTAssertGreaterThan(night.clockStart + night.clockLength, 1)
    }
}
