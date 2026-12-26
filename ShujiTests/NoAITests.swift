import XCTest
@testable import Shuji

// 2026-12-25 拿掉 AI 之後，寫死在 app 裡的三樣：習慣範本、卡住時的三問、週回顧那一句。
// 對答寫死版在 TalkFlowTests.swift。

// MARK: - 習慣範本

final class HabitTemplateTests: XCTestCase {
    func testTableIsWellFormed() {
        XCTAssertEqual(HabitTemplates.problems(), [], "表裡有寫錯的")
        XCTAssertFalse(HabitTemplates.all.isEmpty)
        XCTAssertLessThanOrEqual(HabitTemplates.all.count, TemplateCategory.allCases.count * HabitTemplates.perCategory)
    }

    /// 寫滿了：48 個、每一類 8 個、每一類前 2 個免費，習慣那一句沒有重複的
    func testTableIsFull() {
        XCTAssertEqual(HabitTemplates.all.count, 48)
        for c in TemplateCategory.allCases {
            let mine: [HabitTemplate] = HabitTemplates.list(c)
            XCTAssertEqual(mine.count, HabitTemplates.perCategory, c.title)
            XCTAssertEqual(mine.map(\.id), (1...HabitTemplates.perCategory).map { "\(c.rawValue)-\($0)" }, c.title)
            XCTAssertEqual(mine.map { HabitTemplates.isFree($0) },
                           [true, true, false, false, false, false, false, false], c.title)
            XCTAssertEqual(mine.filter { HabitTemplates.isLocked($0, full: false) }.count, 6, c.title)
            XCTAssertEqual(mine.filter { HabitTemplates.isLocked($0, full: true) }.count, 0, c.title)
        }
        XCTAssertEqual(Set(HabitTemplates.all.map(\.name)).count, 48, "習慣那一句有重複的")
    }

    func testSixCategoriesInOrder() {
        XCTAssertEqual(TemplateCategory.allCases.map(\.title), ["運動", "睡眠", "吃", "讀與學", "整理", "心情"])
        for c in TemplateCategory.allCases {
            XCTAssertFalse(HabitTemplates.list(c).isEmpty, "\(c.title) 至少要有一個範本")
        }
    }

    /// 最後一頁會拼成「{trigger}，就{floor}。」：範本的字不能自己帶句號、逗號結尾
    func testSentencesReadWell() {
        for t in HabitTemplates.all {
            for text in [t.name, t.floor, t.trigger, t.backup] {
                XCTAssertFalse(text.hasSuffix("。") || text.hasSuffix("，"), "\(t.id)：\(text)")
                XCTAssertEqual(text, text.trimmingCharacters(in: .whitespacesAndNewlines), t.id)
            }
        }
    }

    /// 免費每一類前 2 個能用，其餘要完整版。用一份 4 個同類的表驗（整張表的在 testTableIsFull）
    func testFirstTwoOfEachCategoryAreFree() {
        let four: [HabitTemplate] = HabitTemplates.all.prefix(4).enumerated().map { i, t in
            HabitTemplate(id: "exercise-\(i + 1)", category: .exercise, name: t.name, floor: t.floor,
                          trigger: t.trigger, backup: t.backup)
        }
        XCTAssertEqual(four.map { HabitTemplates.isFree($0, in: four) }, [true, true, false, false])
        XCTAssertEqual(four.map { HabitTemplates.isLocked($0, full: false, in: four) }, [false, false, true, true])
        XCTAssertEqual(four.map { HabitTemplates.isLocked($0, full: true, in: four) }, [false, false, false, false])
        let stranger = HabitTemplate(id: "nope", category: .exercise, name: "a", floor: "b", trigger: "c", backup: "d")
        XCTAssertFalse(HabitTemplates.isFree(stranger, in: four), "表裡沒有的不算免費")
    }

    /// 沒買的人第 2 步也列出這一類全部的範本：能用的在前面，鎖著的排後面，一個都不藏
    @MainActor
    func testFreeUserSeesWholeCategoryLockedLast() {
        let four: [HabitTemplate] = HabitTemplates.all.prefix(4).enumerated().map { i, t in
            HabitTemplate(id: "exercise-\(i + 1)", category: .exercise, name: t.name, floor: t.floor,
                          trigger: t.trigger, backup: t.backup)
        }
        let m = TalkModel(templates: four)
        m.pickCategory(.exercise)
        XCTAssertEqual(m.templateOptions.map(\.id), four.map(\.id), "列出來的是全部")
        XCTAssertEqual(m.templateOptions.map { m.isLocked($0, full: false) }, [false, false, true, true])
        XCTAssertEqual(m.templateOptions.map { m.isLocked($0, full: true) }, [false, false, false, false])
    }

    func testProblemsCatchBadRows() {
        let good = HabitTemplates.all[0]
        var bad = good
        bad.floor = "不滑手機"
        XCTAssertEqual(HabitTemplates.problems(in: [good, good]).count, 1, "編號重複")
        XCTAssertFalse(HabitTemplates.problems(in: [bad]).isEmpty, "最小一步是否定句")
        var long = good
        long.trigger = String(repeating: "字", count: HabitTemplates.triggerLimit + 1)
        XCTAssertFalse(HabitTemplates.problems(in: [long]).isEmpty)
    }
}

// MARK: - 卡住時的三問

final class StuckCheckTests: XCTestCase {
    func testThreeQuestionsFourChoicesTwelveAdvice() {
        XCTAssertEqual(StuckCheck.questions.map(\.id), [1, 2, 3])
        var all: [String] = []
        for q in StuckCheck.questions {
            XCTAssertEqual(q.choices.count, 4, q.title)
            XCTAssertEqual(Set(q.choices.map(\.text)).count, 4, "同一題的選項不重複")
            all += q.choices.map(\.advice)
        }
        XCTAssertEqual(Set(all).count, 12, "一個選項對一句，十二句都不一樣")
        for line in all {
            XCTAssertTrue(line.hasSuffix("。"), line)
            for blame in ["斷了", "重新開始", "失敗", "偷懶"] { XCTAssertFalse(line.contains(blame), line) }
        }
    }

    func testEachPickGetsItsOwnLine() {
        XCTAssertEqual(StuckCheck.advice(question: 1, picked: "很少出現"), "換成每天一定會做的事，像刷完牙、晚餐吃完、躺上床。")
        XCTAssertEqual(StuckCheck.advice(question: 2, picked: "太大了"), "砍一半，再砍一半，縮到兩分鐘內做得完。")
        XCTAssertEqual(StuckCheck.advice(question: 3, picked: "手機"), "做之前把手機放到另一個房間，做完再去拿。")
        XCTAssertNil(StuckCheck.advice(question: 3, picked: "太大了"), "別題的選項對不到")
        XCTAssertNil(StuckCheck.advice(question: 9, picked: "手機"))
    }

    func testResultWaitsForAllThree() {
        var picks: [Int: String] = [1: "有，每天都有", 3: "手機"]
        XCTAssertFalse(StuckCheck.complete(picks))
        XCTAssertEqual(StuckCheck.result(picks).map(\.question), [1, 3], "選了的那幾題各一句")
        picks[2] = "累的日子做不到"
        XCTAssertTrue(StuckCheck.complete(picks))
        let lines = StuckCheck.result(picks)
        XCTAssertEqual(lines.map(\.question), [1, 2, 3])
        XCTAssertEqual(lines.map(\.text), [
            "時機沒問題，留著。",
            "縮到最累那天也做得到，像「讀一頁書」改成「把書翻開」。",
            "做之前把手機放到另一個房間，做完再去拿。",
        ])
        picks[2] = "亂填的"
        XCTAssertFalse(StuckCheck.complete(picks))
    }
}

// MARK: - 週回顧那一句

/// 2026-11-22 是星期日（預設回顧日），那一週是 11/16 星期一到 11/22 星期日
private let weekEnd = DayKey("2026-11-22")!

final class WeekRecapTests: XCTestCase {
    private let hid = "hab-test"

    private func state(planted: DayKey) -> AppState {
        var s = AppState()
        s.habit = Habit(floor: "坐上蒲團", trigger: "刷完牙", planted: planted, id: hid)
        return s
    }

    private func fill(_ s: inout AppState, to last: DayKey, _ rule: (DayKey) -> Bool) {
        guard var d = s.habit?.planted else { return }
        while d <= last {
            if rule(d) {
                s.records.append(DayRecord(id: "rec-\(s.records.count)", habit: hid, kind: .done, day: d,
                                           at: nil, tz: "Asia/Taipei", source: .hold, reason: nil))
            }
            d = d.adding(1)
        }
    }

    // MARK: 句子

    func testCountLines() {
        XCTAssertEqual(WeekRecap.text(.init(done: 4, variant: 0)), "這週做了 4 天。")
        XCTAssertEqual(WeekRecap.text(.init(done: 4, variant: 1)), "這週有 4 天，牠吃到地瓜。")
        XCTAssertEqual(WeekRecap.text(.init(done: 7, variant: 0)), "這週七天都做了。")
        XCTAssertEqual(WeekRecap.text(.init(done: 7, variant: 1)), "這週每一天，牠都吃到地瓜。")
        XCTAssertEqual(WeekRecap.text(.init(done: 0, variant: 0)), "這週沒有紀錄。")
        XCTAssertEqual(WeekRecap.text(.init(done: 0, variant: 1)), "這週先休息，牠還在窗台上。")
        XCTAssertEqual(WeekRecap.text(.init(done: 0, skipped: 2, variant: 0)), "這週先休息，牠還在窗台上。", "有跳過就不是沒有紀錄")
    }

    func testCompareWithLastWeek() {
        XCTAssertEqual(WeekRecap.lines(.init(done: 5, lastDone: 3, variant: 0)), ["這週做了 5 天。", "比上週多 2 天。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 5, lastDone: 3, variant: 1)),
                       ["這週有 5 天，牠吃到地瓜。", "上週 3 天，這週 5 天，多了一點。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 3, lastDone: 5, variant: 0)), ["這週做了 3 天。", "比上週少 2 天。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 3, lastDone: 5, variant: 1)),
                       ["這週有 3 天，牠吃到地瓜。", "上週 5 天，這週 3 天。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 4, lastDone: 4, variant: 0)), ["這週做了 4 天。", "跟上週一樣，都是 4 天。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 4, lastDone: 4, variant: 1)), ["這週有 4 天，牠吃到地瓜。", "天數跟上週一樣。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 4, lastDone: nil, variant: 0)), ["這週做了 4 天。"], "沒有上週就不比")
        XCTAssertEqual(WeekRecap.lines(.init(done: 0, lastDone: 5, variant: 0)), ["這週沒有紀錄。"], "這週一天都沒有就不比")
    }

    func testCrowdedLine() {
        XCTAssertEqual(WeekRecap.lines(.init(done: 5, crowded: [6, 0], variant: 0)),
                       ["這週做了 5 天。", "沒做的那幾天，大多是星期六、日。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 5, crowded: [3], variant: 1)),
                       ["這週有 5 天，牠吃到地瓜。", "星期三比較常空著。"])
        XCTAssertEqual(WeekRecap.lines(.init(done: 7, crowded: [3], variant: 0)), ["這週七天都做了。"], "七天都做了就不講")
        XCTAssertEqual(WeekRecap.text(.init(done: 5, lastDone: 6, crowded: [6, 0], variant: 0)),
                       "這週做了 5 天。沒做的那幾天，大多是星期六、日。比上週少 1 天。")
    }

    /// 只講做了幾天，不講漏了幾天，也沒有責備的字
    func testNoBlameWords() {
        var all: [String] = []
        for done in 0...7 {
            for last in [nil, 0, 3, 7] as [Int?] {
                for v in 0...1 {
                    all += WeekRecap.lines(.init(done: done, lastDone: last, crowded: [6, 0], variant: v))
                }
            }
        }
        for line in all {
            for word in ["漏", "斷了", "重新開始", "失敗", "可惜", "歸零"] { XCTAssertFalse(line.contains(word), line) }
            XCTAssertTrue(line.hasSuffix("。"), line)
        }
    }

    // MARK: 集中在星期幾

    func testCrowdedDays() {
        let sat = DayKey("2026-11-21")!
        let sun = DayKey("2026-11-22")!
        let wed = DayKey("2026-11-18")!
        XCTAssertEqual(sat.weekday, 6)
        XCTAssertEqual(WeekRecap.crowdedDays([]), [])
        XCTAssertEqual(WeekRecap.crowdedDays([sat]), [], "只有一次不算")
        XCTAssertEqual(WeekRecap.crowdedDays([sat, sat.adding(-7)]), [6])
        XCTAssertEqual(WeekRecap.crowdedDays([sun, sun.adding(-7), sat, sat.adding(-7), wed]), [6, 0], "照一到日排，星期日在最後")
        // 每個星期幾各一次：看不出來
        XCTAssertEqual(WeekRecap.crowdedDays((0..<7).map { sun.adding(-$0) }), [])
        // 星期三兩次，但其他散的更多：不到一半就不講
        XCTAssertEqual(WeekRecap.crowdedDays([wed, wed.adding(-7), sat, sun, sun.adding(-6), sun.adding(-5), sun.adding(-3)]), [])
        XCTAssertEqual(WeekRecap.weekdayText([6, 0]), "星期六、日")
        XCTAssertEqual(WeekRecap.weekdayText([3]), "星期三")
    }

    // MARK: 從紀錄算

    /// 種了六週多，平日都做、週末都沒做；隔天看
    func testInputFromRecords() throws {
        var s = state(planted: weekEnd.adding(-48))
        fill(&s, to: weekEnd) { $0.weekday != 0 && $0.weekday != 6 }
        let i = try XCTUnwrap(s.weekRecapInput(end: weekEnd, today: weekEnd.adding(1)))
        XCTAssertEqual(i.done, 5)
        XCTAssertEqual(i.skipped, 0)
        XCTAssertEqual(i.lastDone, 5)
        XCTAssertEqual(i.crowded, [6, 0])
        XCTAssertTrue(WeekRecap.text(i).contains("星期六、日"))
        // 同一週再算一次，句子一樣
        XCTAssertEqual(WeekRecap.text(i), WeekRecap.text(try XCTUnwrap(s.weekRecapInput(end: weekEnd, today: weekEnd.adding(1)))))
    }

    /// 剛養的第一週：沒有上週可以比
    func testFirstWeekHasNothingToCompare() throws {
        var s = state(planted: weekEnd.adding(-3))
        fill(&s, to: weekEnd) { _ in true }
        let i = try XCTUnwrap(s.weekRecapInput(end: weekEnd, today: weekEnd.adding(1)))
        XCTAssertEqual(i.done, 4)
        XCTAssertNil(i.lastDone)
        XCTAssertEqual(i.crowded, [])
        XCTAssertEqual(WeekRecap.lines(i).count, 1)
    }

    /// 七天都做：不看集中在星期幾
    func testFullWeek() throws {
        var s = state(planted: weekEnd.adding(-20))
        fill(&s, to: weekEnd) { _ in true }
        let i = try XCTUnwrap(s.weekRecapInput(end: weekEnd, today: weekEnd.adding(1)))
        XCTAssertEqual(i.done, 7)
        XCTAssertEqual(i.lastDone, 7)
        XCTAssertEqual(i.crowded, [])
        XCTAssertNil(AppState().weekRecapInput(end: weekEnd, today: weekEnd), "沒有在養的不出")
    }
}
