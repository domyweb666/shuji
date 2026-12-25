import XCTest
@testable import Shuji

/// 季稽核（完整版，Core/SeasonAudit.swift）：養滿 90 天、四種結果的門檻、分母不含跳過與放手
/// 2026-11-22 是星期日。「幾天前」的 i 是 1 到 90（昨天到 90 天前）
private let seasonToday = DayKey("2026-11-22")!

private struct SeasonField {
    var s = AppState()

    init(plantedDaysAgo: Int = 120, id: String = "hab") {
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "起床喝完第一杯水",
                        planted: seasonToday.adding(-plantedDaysAgo), id: id, name: "每天寫作")
    }

    mutating func add(_ kind: LogKind, daysAgo i: Int, habit: String = "hab") {
        s.records.append(DayRecord(id: "rec-\(s.records.count)", habit: habit, kind: kind,
                                   day: seasonToday.adding(-i), at: nil, tz: "Asia/Taipei", source: .hold,
                                   reason: kind == .leave ? "太累" : nil))
    }

    /// 最近 90 天照 rule 決定：true 做了、false 漏掉、nil 跳過
    mutating func fill(_ rule: (Int) -> Bool?) {
        for i in 1...90 {
            switch rule(i) {
            case .some(true): add(.done, daysAgo: i)
            case .some(false): break
            case .none: add(.leave, daysAgo: i)
            }
        }
    }

    func audit() -> SeasonAudit? { s.seasonAudit("hab", today: seasonToday) }
}

final class SeasonAuditTests: XCTestCase {
    private let t = seasonToday

    // MARK: 養滿 90 天

    func testNeedsNinetyDays() {
        var young = SeasonField(plantedDaysAgo: 89)
        for i in 1...89 { young.add(.done, daysAgo: i) }
        XCTAssertNil(young.audit(), "89 天還沒有")
        XCTAssertFalse(young.s.seasonReady("hab", today: t))

        var ready = SeasonField(plantedDaysAgo: 90)
        ready.fill { _ in true }
        XCTAssertNotNil(ready.audit(), "剛好 90 天就有")
        XCTAssertTrue(ready.s.seasonReady("hab", today: t))
    }

    /// 今天做了沒有不影響：看的是到昨天為止的 90 天
    func testTodayNotCounted() {
        var f = SeasonField()
        f.fill { _ in true }
        let before = f.audit()
        f.add(.done, daysAgo: 0)
        XCTAssertEqual(f.audit(), before)
        XCTAssertEqual(before?.done, 90)
        XCTAssertEqual(before?.days, 90)
    }

    // MARK: 加量／維持

    /// 剛好 80%（72／90），最近 30 天跟前面一樣：加量
    func testExactlyEightyIsMore() {
        var f = SeasonField()
        f.fill { $0 % 5 != 0 }
        let a = f.audit()
        XCTAssertEqual(a?.done, 72)
        XCTAssertEqual(a?.days, 90)
        XCTAssertEqual(a?.advice, .more)
    }

    /// 差一天到 80%（71／90）：維持
    func testJustUnderEightyIsKeep() {
        var f = SeasonField()
        f.fill { $0 % 5 != 0 && $0 != 61 }
        XCTAssertEqual(f.audit()?.done, 71)
        XCTAssertEqual(f.audit()?.advice, .keep)
    }

    /// 80% 以上，但最近 30 天比前面少：維持，不建議加量
    func testHighButSlippingIsKeep() {
        var f = SeasonField()
        f.fill { $0 > 12 }           // 最近 12 天都漏：78／90，最近 30 天 18／30，前面 60／60
        XCTAssertEqual(f.audit()?.done, 78)
        XCTAssertEqual(f.audit()?.advice, .keep)
    }

    /// 80% 以上，最近 30 天比前面多：加量
    func testHighAndRisingIsMore() {
        var f = SeasonField()
        f.fill { $0 <= 30 || $0 % 4 != 0 }   // 前面 60 天漏 15 天，最近 30 天全做：75／90
        XCTAssertEqual(f.audit()?.done, 75)
        XCTAssertEqual(f.audit()?.advice, .more)
    }

    /// 剛好 50%（45／90）：維持，就算漏的都在同兩個星期幾也一樣
    func testExactlyFiftyIsKeep() {
        var f = SeasonField()
        f.fill { $0 % 2 == 0 }
        XCTAssertEqual(f.audit()?.done, 45)
        XCTAssertEqual(f.audit()?.advice, .keep)
    }

    // MARK: 換一個時機

    /// 做不到 50%，漏的一半以上在星期二、星期四：換時機，寫出星期幾
    func testUnderFiftyFocusedIsRetime() {
        var f = SeasonField()
        // 星期二、星期四全漏；其他日子再漏到一共 46 天（做 44 天，48.9%）
        let focus: (Int) -> Bool = { i in
            let w = seasonToday.adding(-i).weekday
            return w == 2 || w == 4
        }
        let focused: Int = (1...90).filter(focus).count
        var extra: Int = 46 - focused
        var missed = Set<Int>()
        for i in 1...90 {
            if focus(i) {
                missed.insert(i)
            } else if extra > 0 {
                missed.insert(i)
                extra -= 1
            }
        }
        f.fill { !missed.contains($0) }
        let a = f.audit()
        XCTAssertEqual(a?.done, 44)
        XCTAssertEqual(a?.advice, .retime([2, 4]))
        XCTAssertEqual(a.map { SeasonWords.text($0) }?.contains("沒做的日子大多在星期二、星期四"), true)
        XCTAssertEqual(a.map { SeasonWords.text($0) }?.contains("幫星期二、星期四換一個時機試試看"), true)
    }

    /// 做不到 50%，但漏的很平均：規格沒寫，先當維持
    func testUnderFiftySpreadIsKeep() {
        var f = SeasonField()
        f.fill { $0 % 2 == 0 && $0 != 90 }   // 44／90，漏的每個星期幾差不多
        XCTAssertEqual(f.audit()?.done, 44)
        XCTAssertEqual(f.audit()?.advice, .keep)
    }

    func testMissedFocus() {
        XCTAssertEqual(Ledger.missedFocus([0, 0, 10, 0, 10, 0, 0]), [2, 4])
        XCTAssertEqual(Ledger.missedFocus([5, 5, 5, 5, 5, 5, 5]), [], "平均分：最多的兩個才 10／35")
        XCTAssertEqual(Ledger.missedFocus([0, 6, 0, 0, 0, 0, 0]), [1], "只漏一個星期幾就寫一個")
        XCTAssertEqual(Ledger.missedFocus([8, 8, 1, 1, 1, 1, 1]), [1, 0], "照星期一到星期日排，星期日排最後")
        XCTAssertEqual(Ledger.missedFocus([0, 5, 5, 4, 3, 3, 0]), [1, 2], "剛好一半（10／20）也算")
        XCTAssertEqual(Ledger.missedFocus([0, 5, 5, 4, 4, 3, 0]), [], "差一點不到一半（10／21）")
        XCTAssertEqual(Ledger.missedFocus([0, 0, 0, 0, 0, 0, 0]), [])
    }

    // MARK: 退場或放手（優先）

    /// 剛好 30%（27／90）：還不是退場；差一天（26／90）就是
    func testThirtyBoundary() {
        var at = SeasonField()
        at.fill { $0 <= 27 }
        XCTAssertEqual(at.audit()?.done, 27)
        XCTAssertNotEqual(at.audit()?.advice, .stop)

        var under = SeasonField()
        under.fill { $0 <= 26 }
        XCTAssertEqual(under.audit()?.done, 26)
        XCTAssertEqual(under.audit()?.advice, .stop)
    }

    /// 做不到 30%，漏的又集中在同兩個星期幾：照 30% 那一條，不是換時機
    func testStopBeatsRetime() {
        var f = SeasonField()
        // 週末全漏、星期一全跳過（不進分母）、星期三做 10 天，其餘都漏：一共做 10 天
        var left: Int = 10
        f.fill { i in
            let w = seasonToday.adding(-i).weekday
            if w == 0 || w == 6 { return false }      // 週末全漏：漏的一半以上在這兩天
            if left > 0 && w == 3 {
                left -= 1
                return true
            }
            return w == 1 ? nil : false
        }
        let a = f.audit()
        XCTAssertEqual(a?.done, 10)
        XCTAssertEqual(a?.advice, .stop)
    }

    // MARK: 分母

    /// 跳過的日子不進分母：30 天跳過，其餘 60 天做 48 天，是 80%
    func testSkipsLeaveDenominator() {
        var f = SeasonField()
        f.fill { i in
            if i > 30 && i <= 60 { return nil }
            return i % 5 != 0
        }
        let a = f.audit()
        XCTAssertEqual(a?.days, 60)
        XCTAssertEqual(a?.done, 48)
        XCTAssertEqual(a?.advice, .more)
    }

    /// 放手的日子不進分母
    func testLetGoLeavesDenominator() {
        var f = SeasonField()
        // 40 天前開始放手，26 天前結束：40 到 27 天前共 14 天不算
        f.s.marks = [
            Mark(id: "m1", habit: "hab", kind: .letgoStart, day: t.adding(-40), at: nil, tz: nil, prior: 12),
            Mark(id: "m2", habit: "hab", kind: .letgoEnd, day: t.adding(-26), at: nil, tz: nil, prior: 12,
                 recalled: 12, pass: true),
        ]
        f.fill { !($0 <= 40 && $0 >= 27) }
        let a = f.audit()
        XCTAssertEqual(a?.days, 76)
        XCTAssertEqual(a?.done, 76)
        XCTAssertEqual(a?.advice, .more)
    }

    /// 90 天全是跳過：沒有分母，不出
    func testAllSkippedIsNil() {
        var f = SeasonField()
        f.fill { _ in nil }
        XCTAssertNil(f.audit())
    }

    // MARK: 哪一隻

    /// 放手中不出；不是在養的不出；另一隻在養的照牠自己的紀錄算
    func testWhichHabit() {
        var f = SeasonField()
        f.fill { _ in true }
        XCTAssertNil(f.s.seasonAudit("nobody", today: t))

        // 另一隻：養了 100 天，一天都沒做
        f.s.others = [Habit(floor: "拉開瑜伽墊", trigger: "上床前", planted: t.adding(-100), id: "stretch")]
        XCTAssertEqual(f.s.seasonAudit("stretch", today: t)?.advice, .stop)
        XCTAssertEqual(f.s.seasonAudit("hab", today: t)?.advice, .more)

        f.s.marks = [Mark(id: "m", habit: "hab", kind: .letgoStart, day: t.adding(-3), at: nil, tz: nil, prior: 14)]
        XCTAssertNil(f.s.seasonAudit("hab", today: t), "放手中不出")
        XCTAssertNotNil(f.s.seasonAudit("stretch", today: t))
    }

    // MARK: 字

    func testWords() {
        XCTAssertEqual(SeasonWords.weekdays([2, 4]), "星期二、星期四")
        XCTAssertEqual(SeasonWords.weekdays([1, 0]), "星期一、星期日")
        let more = SeasonAudit(done: 80, days: 90, advice: .more)
        XCTAssertTrue(SeasonWords.text(more).hasPrefix("這 90 天你做了 80 天，最近一個月也沒有變少。"))
        let keep = SeasonAudit(done: 60, days: 90, advice: .keep)
        XCTAssertEqual(SeasonWords.text(keep), "這 90 天你做了 60 天。現在這樣剛好，什麼都不用改。時機和東西擺的位置都留著。")
        let stop = SeasonAudit(done: 12, days: 90, advice: .stop)
        XCTAssertTrue(SeasonWords.text(stop).contains("可以先放手一陣子，想接再接回來；也可以不養了，把位子留給別的。"))
        // 四段都不責備
        let all: [SeasonAudit] = [more, keep, stop, SeasonAudit(done: 40, days: 90, advice: .retime([3]))]
        for a in all {
            for w in ["失敗", "偷懶", "可惜", "應該", "必須", "！"] {
                XCTAssertFalse(SeasonWords.text(a).contains(w), "「\(SeasonWords.text(a))」有「\(w)」")
            }
        }
    }
}
