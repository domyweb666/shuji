import XCTest
@testable import Shuji

/// 年度回顧（完整版第 8 項，Core/YearReview.swift）：什麼時候出卡、哪一年、14 天門檻、跨年、每一頁的數字
private struct YearField {
    var s = AppState()

    init() {
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "咖啡端上桌", planted: DayKey("2025-11-01")!,
                        id: "write", name: "每天寫作")
    }

    mutating func add(_ habit: String = "write", _ kind: LogKind = .done, _ d: DayKey, _ reason: String? = nil) {
        s.records.append(DayRecord(id: "rec-\(s.records.count)", habit: habit, kind: kind, day: d,
                                   at: nil, tz: "Asia/Taipei", source: .hold, reason: reason))
    }

    /// 從 first 起連續 n 天都做
    mutating func run(_ habit: String = "write", from first: DayKey, days n: Int) {
        for i in 0..<n { add(habit, .done, first.adding(i)) }
    }
}

final class YearReviewTests: XCTestCase {
    private func day(_ s: String) -> DayKey { DayKey(s)! }

    // MARK: 什麼時候出、哪一年

    func testCardWindow() {
        XCTAssertNil(YearReviewRule.cardYear(today: day("2026-12-19")), "12/19 還沒出")
        XCTAssertEqual(YearReviewRule.cardYear(today: day("2026-12-20")), 2026)
        XCTAssertEqual(YearReviewRule.cardYear(today: day("2026-12-31")), 2026)
        XCTAssertEqual(YearReviewRule.cardYear(today: day("2027-01-01")), 2026, "1 月看到的是去年")
        XCTAssertEqual(YearReviewRule.cardYear(today: day("2027-01-31")), 2026)
        XCTAssertNil(YearReviewRule.cardYear(today: day("2027-02-01")), "過了 1/31 收起來")
        XCTAssertNil(YearReviewRule.cardYear(today: day("2026-06-15")))
    }

    func testArchivedThrough() {
        XCTAssertEqual(YearReviewRule.archivedThrough(today: day("2026-12-25")), 2025)
        XCTAssertEqual(YearReviewRule.archivedThrough(today: day("2027-01-31")), 2025, "2026 的卡還在紀錄頁")
        XCTAssertEqual(YearReviewRule.archivedThrough(today: day("2027-02-01")), 2026)
    }

    // MARK: 14 天門檻

    func testThirteenDaysNoCard() {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 13)
        XCTAssertNil(f.s.yearReview(year: 2026, today: day("2026-12-25")))
        XCTAssertNil(f.s.yearCard(today: day("2026-12-25")))
    }

    func testExactlyFourteenDays() {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 14)
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))
        XCTAssertEqual(r?.doneDays, 14)
        XCTAssertEqual(r?.recordDays, 14)
        XCTAssertEqual(f.s.yearCard(today: day("2026-12-25"))?.year, 2026)
    }

    /// 跳過的日子也算有紀錄：12 天做了加 2 天跳過，剛好 14 天
    func testSkipsCountAsRecordDays() {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 12)
        f.add("write", .leave, day("2026-03-13"), "太累")
        f.add("write", .leave, day("2026-03-14"), "太累")
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))
        XCTAssertEqual(r?.doneDays, 12)
        XCTAssertEqual(r?.recordDays, 14)
        XCTAssertEqual(r?.skipCount, 2)
    }

    // MARK: 跨年

    /// 12 月底到 1 月初連著做：各算各的年
    func testAcrossNewYear() {
        var f = YearField()
        f.run(from: day("2025-12-12"), days: 40)   // 2025：12/12 到 12/31 共 20 天；2026：1/1 到 1/20 共 20 天
        let today = day("2026-12-25")
        XCTAssertEqual(f.s.yearReview(year: 2025, today: today)?.doneDays, 20)
        XCTAssertEqual(f.s.yearReview(year: 2026, today: today)?.doneDays, 20)
        XCTAssertEqual(f.s.yearReview(year: 2026, today: today)?.months[0], 20)
        XCTAssertEqual(f.s.yearReview(year: 2025, today: today)?.months[11], 20)
    }

    /// 1 月打開：卡是去年的，1 月做的不算進去
    func testJanuaryShowsLastYear() {
        var f = YearField()
        f.run(from: day("2026-12-01"), days: 31)
        f.run(from: day("2027-01-01"), days: 9)
        let r = f.s.yearCard(today: day("2027-01-10"))
        XCTAssertEqual(r?.year, 2026)
        XCTAssertEqual(r?.doneDays, 31)
        XCTAssertEqual(r?.jellies, 31)
    }

    /// 今天之後的紀錄不算（測試區往後跳過日子）
    func testOnlyUpToToday() {
        var f = YearField()
        f.run(from: day("2026-12-01"), days: 31)
        XCTAssertEqual(f.s.yearReview(year: 2026, today: day("2026-12-20"))?.doneDays, 20)
    }

    // MARK: 每一頁的數字

    /// 兩隻同一天都做：做了的日子算一天，地瓜算兩顆
    func testTwoHabitsSameDay() {
        var f = YearField()
        f.s.others = [Habit(floor: "拉開瑜伽墊", trigger: "上床前", planted: DayKey("2026-02-01")!,
                            id: "stretch", name: "睡前伸展")]
        f.run("write", from: day("2026-03-01"), days: 20)
        f.run("stretch", from: day("2026-03-11"), days: 20)
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))
        XCTAssertEqual(r?.doneDays, 30)
        XCTAssertEqual(r?.jellies, 40)
        XCTAssertEqual(r?.slimes.map(\.id), ["write", "stretch"], "照開始養的先後")
        XCTAssertEqual(r?.slimes.map(\.done), [20, 20])
        XCTAssertEqual(r?.months.reduce(0, +), 30, "十二個月加起來就是做了的天數")
    }

    /// 撤銷的不算；同一天兩筆有效的取後面那筆
    func testUndoneAndLastRecordWins() {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 20)
        f.s.records[0].deletedAt = "2026-03-01T10:00:00Z"
        f.add("write", .leave, day("2026-03-02"), "生病")
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))
        XCTAssertEqual(r?.doneDays, 18)
        XCTAssertEqual(r?.skipCount, 1)
        XCTAssertEqual(r?.recordDays, 19)
    }

    /// 最常跳過的原因：多的在前，一樣多的取比較近的；沒寫原因的不列但算次數
    func testSkipReasons() {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 20)
        f.add("write", .leave, day("2026-04-01"), "太累")
        f.add("write", .leave, day("2026-04-02"), "太忙")
        f.add("write", .leave, day("2026-04-03"), "太累")
        f.add("write", .leave, day("2026-04-04"), "旅行")
        f.add("write", .leave, day("2026-04-05"), "")
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))!
        XCTAssertEqual(r.skipCount, 5)
        XCTAssertEqual(r.skips, [SkipCount(reason: "太累", n: 2), SkipCount(reason: "旅行", n: 1), SkipCount(reason: "太忙", n: 1)])
        XCTAssertEqual(YearReviewWords.skipHead(r), "最常跳過是因為「太累」")
        XCTAssertEqual(YearReviewWords.skipSub(r), "太累 2 次・旅行 1 次・太忙 1 次")
        XCTAssertEqual(YearReviewWords.summarySkip(r), "最常跳過：太累")
    }

    func testNoSkipsWords() {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 20)
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))!
        XCTAssertEqual(YearReviewWords.skipHead(r), "這一年沒有跳過")
        XCTAssertNil(YearReviewWords.summarySkip(r))
    }

    /// 這一年畢業的：算一隻，養過的裡面標畢業；別年畢業的不算
    func testGraduated() {
        var f = YearField()
        let read = Habit(floor: "讀一頁書", trigger: "坐上捷運", planted: day("2026-01-05"), id: "read", name: "看點書")
        f.s.pastHabits = [read]
        f.run("read", from: day("2026-01-05"), days: 60)
        f.s.basket = [
            Potato(floor: read.floor, trigger: read.trigger, nodes: 60, ret: 0, days: 60,
                   planted: read.planted, dug: day("2026-03-05"), id: "pot-read", habit: "read"),
            Potato(floor: "倒一杯水", trigger: "走進廚房", nodes: 70, ret: 1, days: 80,
                   planted: day("2025-03-01"), dug: day("2025-05-20"), id: "pot-old", habit: nil),
        ]
        f.run("write", from: day("2026-06-01"), days: 10)
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))!
        XCTAssertEqual(r.graduated, 1)
        XCTAssertEqual(r.graduatedTitles, ["看點書"])
        XCTAssertEqual(r.slimes.map(\.id), ["write", "read"], "每天寫作 2025-11 就開始養，排前面")
        XCTAssertEqual(r.slimes.first { $0.id == "read" }?.graduated, true)
        XCTAssertEqual(r.slimes.first { $0.id == "write" }?.graduated, false)
        XCTAssertEqual(YearReviewWords.graduatedHead(r), "1 隻畢業了")
    }

    /// 收起來的習慣：天數照算，但沒有史萊姆可以畫，不列在養過的
    func testShelvedHabitCountsDaysOnly() {
        var f = YearField()
        f.s.pastHabits = [Habit(floor: "背五個單字", trigger: "等公車", planted: day("2026-02-01"), id: "words")]
        f.run("words", from: day("2026-02-01"), days: 15)
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))!
        XCTAssertEqual(r.doneDays, 15)
        XCTAssertTrue(r.slimes.isEmpty)
        XCTAssertEqual(YearReviewWords.raisedHead(r), "這一年養的都收起來了")
    }

    /// 牠去過的地方：這一年第一次去的才有明信片；今天去的明天才有
    func testPlaces() throws {
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 20)
        let spots: [HomeSpot] = HomeSpot.of(.daotian)
        try XCTSkipIf(spots.count < 3, "稻田沒有三個落腳處")
        f.s.outings = [
            Outing(habit: "write", day: day("2025-12-30"), spot: spots[0].id),
            Outing(habit: "write", day: day("2026-03-02"), spot: spots[1].id),
            Outing(habit: "write", day: day("2026-03-03"), spot: spots[0].id),
            Outing(habit: "write", day: day("2026-12-25"), spot: spots[2].id),
        ]
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))!
        XCTAssertEqual(r.places.map(\.id), [spots[1].id], "去年去過的、今天才去的都不算")
        XCTAssertEqual(YearReviewWords.placesHead(r), "牠去過 1 個地方")
    }

    // MARK: 以前的回顧

    func testPastYears() {
        var f = YearField()
        f.run(from: day("2024-05-01"), days: 5)     // 不到 14 天，不列
        f.run(from: day("2025-05-01"), days: 20)
        f.run(from: day("2026-05-01"), days: 20)
        XCTAssertEqual(f.s.pastReviewYears(today: day("2026-12-25")), [2025])
        XCTAssertEqual(f.s.pastReviewYears(today: day("2027-01-15")), [2025], "2026 的卡還在紀錄頁")
        XCTAssertEqual(f.s.pastReviewYears(today: day("2027-02-01")), [2026, 2025], "新的在前")
    }

    // MARK: 字

    /// 六頁的小標有六個；標題照年份
    func testWords() {
        XCTAssertEqual(YearReviewWords.captions.count, 6)
        XCTAssertEqual(YearReviewWords.title(2026), "你的 2026")
        var f = YearField()
        f.run(from: day("2026-03-01"), days: 20)
        let r = f.s.yearReview(year: 2026, today: day("2026-12-25"))!
        XCTAssertEqual(YearReviewWords.daysHead(r), "你有 20 天做了")
        XCTAssertEqual(YearReviewWords.daysSub(r), "一共給了 20 顆地瓜。")
        XCTAssertEqual(YearReviewWords.raisedHead(r), "這一年你養過 1 隻")
        XCTAssertEqual(YearReviewWords.graduatedHead(r), "牠們都還在長大")
        XCTAssertEqual(YearReviewWords.placesHead(r), "牠今年都待在窗台上")
    }
}
