import XCTest
@testable import Shuji

/// 田 → 分析的四張問句卡。2026-11-22 是星期日（預設回顧日），那週是 11/16 到 11/22
private let T = DayKey("2026-11-22")!

private struct Plot {
    var s = AppState()

    init(planted: DayKey) {
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "起床喝完第一杯水", planted: planted, id: "hab")
        s.settings.reviewDay = 0
    }

    mutating func done(_ d: DayKey) { add(.done, d, nil) }

    /// 放手測試從 from 開始，到 to 那天結束（to 那天不算放手）
    mutating func letgo(_ from: DayKey, _ to: DayKey?) {
        s.marks.append(Mark(id: "m-\(s.marks.count)", habit: "hab", kind: .letgoStart, day: from, at: nil, tz: nil, prior: 12))
        if let to {
            s.marks.append(Mark(id: "m-\(s.marks.count)", habit: "hab", kind: .letgoEnd, day: to, at: nil, tz: nil))
        }
    }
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

    /// 最近幾次開始四問，最後一次在 T，一週一次
    mutating func reviews(_ values: [Double]) {
        s.reviews = values.enumerated().map { i, v in
            WeeklyReview(date: T.adding(-7 * (values.count - 1 - i)), scores: [v, v, v, v], id: "rev-\(i)", habit: "hab")
        }
    }

    var cards: FieldCards { s.fieldCards(today: T) }
}

private func isWeekend(_ d: DayKey) -> Bool { d.weekday == 0 || d.weekday == 6 }

final class FieldReportTests: XCTestCase {
    /// 8 週前的星期一種下，一到昨天都記
    private func everyDay() -> Plot {
        var p = Plot(planted: T.adding(-55))
        p.fill(to: T.adding(-1))
        return p
    }

    // MARK: 這週做得多嗎

    func testWeekCard() {
        var p = Plot(planted: T.adding(-55))
        // 平日才記，上上週五漏一天
        p.fill(to: T) { !isWeekend($0) && $0 != T.adding(-9) }
        let w = p.cards.week
        XCTAssertEqual(w?.answer, "5 天，平常 4 到 5 天")
        XCTAssertEqual(w?.rows.map(\.done), [5, 5, 5, 5, 5, 5, 4, 5])
        XCTAssertEqual(w?.from, "七週前", "這週算第 0 週，8 條時最左是七週前（2026-12-09 改版，原本寫八週前）")
        XCTAssertNil(p.cards.few)
    }

    func testWeekCardSameAndEmpty() {
        var p = everyDay()
        XCTAssertEqual(p.cards.week?.answer, "6 天，平常 7 天", "今天還沒記")
        p.done(T)
        XCTAssertEqual(p.s.fieldCards(today: T.adding(1)).week?.answer, "這週還沒做", "新的一週第一天不寫 0")
    }

    /// 這週還沒過完只講到現在幾天，回顧日當天才跟平常比
    func testWeekCardMidWeek() {
        var p = everyDay()
        for i in 1...2 { p.done(T.adding(i)) }
        XCTAssertEqual(p.s.fieldCards(today: T.adding(2)).week?.answer, "這週到現在 2 天")
        for i in 3...5 { p.done(T.adding(i)) }
        XCTAssertEqual(p.s.fieldCards(today: T.adding(6)).week?.answer, "這週到現在 5 天", "星期六還沒過完")
        p.done(T.adding(7))
        XCTAssertEqual(p.s.fieldCards(today: T.adding(7)).week?.answer, "6 天，平常 6 到 7 天")
    }

    func testWeekCardShortHistory() {
        var p = Plot(planted: T.adding(-20))
        p.fill(to: T)
        XCTAssertEqual(p.cards.week?.rows.count, 3)
        // 這週算第 0 週，三條直條最左邊是兩週前（改版跟「七週前」同一個算法）
        XCTAssertEqual(p.cards.week?.from, "二週前")
    }

    // MARK: 哪幾天常漏掉

    func testGapCard() {
        var p = Plot(planted: T.adding(-55))
        p.fill(to: T) { !isWeekend($0) }
        let g = p.cards.gap
        XCTAssertEqual(g?.answer, "週末")
        XCTAssertEqual(g?.weekday, GroupCount(done: 30, days: 30))
        XCTAssertEqual(g?.weekend, GroupCount(done: 0, days: 11), "今天還沒記不算進去")

        var q = Plot(planted: T.adding(-55))
        q.fill(to: T) { isWeekend($0) || $0.weekday == 1 || $0.weekday == 3 }
        XCTAssertEqual(q.cards.gap?.answer, "星期一到五")

        XCTAssertEqual(everyDay().cards.gap?.answer, "看不出差別")
    }

    func testGapCardNeedsDays() {
        var p = Plot(planted: T.adding(-27))
        p.fill(to: T)
        XCTAssertNil(p.cards.gap, "四週只有 8 個週末日")
    }

    // MARK: 不用想就會做了嗎

    func testEaseCard() {
        var p = everyDay()
        p.reviews([3, 4])
        XCTAssertNil(p.cards.ease, "不到 3 次不出")
        let cases: [([Double], String)] = [
            ([3, 4, 5], "越來越不用想"),
            ([5, 5, 5], "差不多"),
            ([5, 4, 3], "最近比較要逼自己"),
            ([3, 5, 4], "每次不太一樣"),
            ([2, 2, 2, 2, 2, 2], "還要逼自己"),
        ]
        for (values, answer) in cases {
            p.reviews(values)
            XCTAssertEqual(p.cards.ease?.answer, answer, "\(values)")
        }
        p.reviews(Array(repeating: 4, count: 12))
        XCTAssertEqual(p.cards.ease?.weekly.count, 8)
    }

    // MARK: 跳過都因為什麼

    func testSkipCard() {
        var p = Plot(planted: T.adding(-100))
        p.leave(T.adding(-90), "生病")
        p.leave(T.adding(-30), "旅行")
        p.leave(T.adding(-20), "太累")
        p.leave(T.adding(-10), "")
        XCTAssertNil(p.cards.skips, "有理由的不到 3 次；84 天以前的、沒理由的不算")
        p.leave(T.adding(-9), "旅行 ")
        XCTAssertEqual(p.cards.skips, SkipCard(answer: "旅行", list: "旅行 2 次、太累 1 次"))
        p.leave(T.adding(-8), "太累")
        XCTAssertEqual(p.cards.skips?.answer, "太累", "一樣多取比較近的")
    }

    // MARK: 都還不夠

    func testFewCard() {
        var p = Plot(planted: T.adding(-2))
        p.fill(to: T.adding(-1))
        let c = p.cards
        XCTAssertNil(c.week)
        XCTAssertNil(c.gap)
        XCTAssertNil(c.ease)
        XCTAssertEqual(c.few?.title, "12月7日看得到這週做得多不多", "11/23、11/30 兩個完整週之後")
        XCTAssertEqual(c.few?.progress ?? 0, 2.0 / 17, accuracy: 0.001)

        // 那天真的看得到
        let day = DayKey("2026-12-07")!
        p.s.records = []
        p.fill(to: day.adding(-1))
        XCTAssertNil(p.s.fieldCards(today: day.adding(-1)).week)
        XCTAssertNotNil(p.s.fieldCards(today: day).week)
    }

    func testFewCardPicksReviewWhenSooner() {
        var p = Plot(planted: T.adding(-8))
        p.fill(to: T.adding(-1))
        p.reviews([3, 4])
        XCTAssertEqual(p.cards.few?.title, "11月29日看得到是不是不用想就會做", "下一個回顧日是第 3 次")
    }

    func testFewCardWithoutDate() {
        var p = Plot(planted: T.adding(-2))
        p.s.marks.append(Mark(id: "m", habit: "hab", kind: .letgoStart, day: T.adding(-1), at: nil, tz: nil))
        XCTAssertEqual(p.cards.few, FewCard(title: "再記幾天就看得到", progress: nil))
    }

    /// 停了 20 天今天回來：這週不比較、也不看方向，下一週再出
    func testReturnWeek() {
        var p = Plot(planted: T.adding(-60))
        p.fill(to: T) { $0 <= T.adding(-21) || $0 == T }
        p.reviews([5, 5, 5])
        let c = p.cards
        XCTAssertNil(c.week)
        XCTAssertNil(c.ease)
        XCTAssertEqual(c.few?.title, "11月23日看得到是不是不用想就會做")
        XCTAssertNotNil(p.s.fieldCards(today: T.adding(1)).ease)
    }

    // MARK: 月曆每一格（2026-12-09 改版第 8 項）

    /// 11/2 種下；3 漏、4 回來、5 跳過、10 到 13 放手、14 起照記，今天 22 還沒記
    private func november() -> Plot {
        let d = { (n: Int) in DayKey(year: 2026, month: 11, day: n) }
        var p = Plot(planted: d(2))
        for n in [2, 4, 6, 7, 8, 9] { p.done(d(n)) }
        p.leave(d(5), "出門")
        p.letgo(d(10), d(14))
        for n in 14...21 { p.done(d(n)) }
        return p
    }

    func testMonthKinds() {
        let m = november().s.monthReport(today: T, back: 0)!
        let kinds = m.days.map(\.kind)
        XCTAssertEqual(kinds[0], .before, "11/1 種下之前")
        XCTAssertEqual(kinds[1], .done)
        XCTAssertEqual(kinds[2], .missed)
        XCTAssertEqual(kinds[3], .back, "漏了一天之後回來")
        XCTAssertEqual(kinds[4], .leave)
        XCTAssertEqual(kinds[5], .done, "跳過隔天不算回來")
        XCTAssertEqual(Array(kinds[9...12]), [.letgo, .letgo, .letgo, .letgo])
        XCTAssertEqual(kinds[13], .done, "放手結束那天不算回來")
        XCTAssertEqual(kinds[21], .pending, "今天還沒記")
        XCTAssertEqual(kinds[22], .future)
        XCTAssertEqual(kinds[29], .future)
        XCTAssertEqual(m.done, 14)
        XCTAssertEqual(m.back, 1)
        XCTAssertEqual(m.leave, 1)
        XCTAssertTrue(MonthDay.Kind.before.faint)
        XCTAssertTrue(MonthDay.Kind.future.faint)
        XCTAssertFalse(MonthDay.Kind.missed.faint, "漏掉的數字照 fg")
        XCTAssertEqual(RecordWords.missed(m), 1, "三個數字的「漏掉」：只有 11/3；放手那四天、今天還沒記都不算")
    }

    func testMonthDaySpoken() {
        let m = november().s.monthReport(today: T, back: 0)!
        XCTAssertEqual(m.days[21].spoken(today: T), "11月22日 星期日，今天，還沒做")
        XCTAssertEqual(m.days[3].spoken(today: T), "11月4日 星期三，回來")
        XCTAssertEqual(m.days[2].spoken(today: T), "11月3日 星期二，沒做")
        XCTAssertEqual(m.days[10].spoken(today: T), "11月11日 星期三，放手試試")
        XCTAssertEqual(m.days[0].spoken(today: T), "11月1日 星期日", "種下之前只念日期")
        XCTAssertEqual(m.days[25].spoken(today: T), "11月26日 星期四")
    }

    func testDayCard() {
        let p = november()
        let d = { (n: Int) in DayKey(year: 2026, month: 11, day: n) }
        XCTAssertEqual(p.s.dayCard(T, today: T, editable: true), DayCard(title: "今天", status: "還沒做", action: .goToday))
        XCTAssertEqual(p.s.dayCard(d(21), today: T, editable: true), DayCard(title: "昨天", status: "做了", action: .undo))
        XCTAssertEqual(p.s.dayCard(d(3), today: d(4), editable: true), DayCard(title: "昨天", status: "沒做", action: .answer),
                       "昨天沒記：跳過、有做")
        XCTAssertEqual(p.s.dayCard(d(3), today: T, editable: false), DayCard(title: "11月3日 星期二", status: "沒做", action: .none),
                       "前天以前只寫狀態")
        XCTAssertEqual(p.s.dayCard(d(5), today: T, editable: false).status, "跳過，出門")
        XCTAssertEqual(p.s.dayCard(d(4), today: T, editable: false).status, "回來")
        XCTAssertEqual(p.s.dayCard(d(11), today: T, editable: false).status, "放手試試")
        XCTAssertEqual(p.s.dayCard(T, today: T, editable: false).action, .none, "放手測試中、剛挖出來：今天也不給按")
    }

    func testFieldHabitName() {
        var p = Plot(planted: T)
        XCTAssertNil(p.s.fieldHabitName, "只有一個習慣不寫")
        p.s.others = [Habit(floor: "伸展一下", trigger: "洗完澡", planted: T, id: "hab-2")]
        XCTAssertEqual(p.s.fieldHabitName, "打開檔案寫一句", "沒取名用最小一步")
        p.s.habit?.name = " 每天寫作 "
        XCTAssertEqual(p.s.fieldHabitName, "每天寫作")
        p.s.habit = nil
        XCTAssertNil(p.s.fieldHabitName)
    }

    // MARK: 直條：放手的週畫沙漏、這週畫虛框

    func testWeekBarStyles() {
        var p = Plot(planted: T.adding(-55))
        // 上週（11/9 到 11/15）整週放手
        p.letgo(T.adding(-13), T.adding(-6))
        p.fill(to: T) { $0 < T.adding(-13) || $0 > T.adding(-7) }
        let rows = p.s.weekBars(today: T)
        XCTAssertEqual(rows.count, 8)
        XCTAssertEqual(rows.last?.style, .ongoing, "這週還沒過完")
        XCTAssertEqual(rows[6].style, .letgo)
        XCTAssertEqual(rows[0].style, .past)
        XCTAssertEqual(rows.last?.spoken, "這週到現在 7 天")
        XCTAssertEqual(rows[6].spoken, "11/9那週，放手試試")
        XCTAssertEqual(rows[5].spoken, "11/2那週，7 天")
        let letgoNow = WeekBarData(start: T.adding(-6), done: 0, current: true, letgo: true)
        XCTAssertEqual(letgoNow.style, .letgo)
        XCTAssertEqual(letgoNow.spoken, "這週，放手試試")
        for r in rows + [letgoNow] {
            for w in Copy.forbidden { XCTAssertFalse(r.spoken.contains(w), "「\(r.spoken)」有禁用詞「\(w)」") }
        }
    }
}
