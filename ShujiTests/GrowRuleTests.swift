import XCTest
@testable import Shuji

/// 成長線的純函式（Core/GrowRule.swift）：里程碑的順序與合併、還差幾天、這一段走了幾成、
/// 第 45 天之後轉成畢業進度、邊界 0／1／21／45、在養與畢業的那一隻
@MainActor
final class GrowRuleTests: XCTestCase {
    private let id = "hab-grow"
    private let D = DayKey("2026-11-22")!

    /// 從 D 往前連做 count 天（含 D）；today: false 就是到昨天為止
    private func raising(_ count: Int, today: Bool = true) -> AppState {
        var s = AppState()
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "刷完牙", planted: D.adding(-80), id: id)
        let last: Int = today ? 0 : 1
        for i in 0..<count {
            let day: DayKey = D.adding(-(i + last))
            s.records.append(DayRecord(id: "rec-\(day.string)", habit: id, kind: .done, day: day,
                                       at: nil, tz: "Asia/Taipei", source: .hold))
        }
        return s
    }

    // MARK: 里程碑表

    func testStepsAreSortedAndMerged() {
        let days: [Int] = GrowRule.steps.map(\.at)
        XCTAssertEqual(days, [1, 5, 7, 10, 15, 21, 25, 30, 35, 40, 45])
        XCTAssertEqual(days, days.sorted())
        XCTAssertEqual(Set(days).count, days.count, "同一天只有一個里程碑")
        XCTAssertEqual(GrowRule.giftDays, [7, 21, 45])
    }

    func testSameDayPicksTheBiggest() throws {
        // 第 7 天：穿戴和時段的光，講穿戴
        let seven: GrowStep = try XCTUnwrap(GrowRule.reached(at: 7))
        XCTAssertEqual(seven.events, [.gift, .trait(.time)])
        XCTAssertEqual(seven.main, .gift)
        // 第 21 天：長大、穿戴、頭上的配件，講長大
        let teen: GrowStep = try XCTUnwrap(GrowRule.reached(at: 21))
        XCTAssertEqual(teen.events, [.stage(.teen), .gift, .trait(.place)])
        XCTAssertEqual(teen.main.ahead, "長大")
        // 第 45 天：長大、穿戴
        let adult: GrowStep = try XCTUnwrap(GrowRule.reached(at: 45))
        XCTAssertEqual(adult.events, [.stage(.adult), .gift])
        // 只有一件事的
        XCTAssertEqual(GrowRule.reached(at: 1)?.events, [.stage(.baby)])
        XCTAssertEqual(GrowRule.reached(at: 15)?.events, [.move(.roll)])
        XCTAssertNil(GrowRule.reached(at: 0))
        XCTAssertNil(GrowRule.reached(at: 20))
    }

    func testEveryMoveIsOnTheTable() {
        for move in SlimeMove.allCases {
            XCTAssertEqual(GrowRule.reached(at: move.at)?.events.contains(.move(move)), true, move.label)
        }
    }

    func testWords() {
        XCTAssertEqual(GrowEvent.stage(.baby).ahead, "孵出來")
        XCTAssertEqual(GrowEvent.stage(.adult).ahead, "長大")
        XCTAssertEqual(GrowEvent.move(.roll).ahead, "學會打滾")
        XCTAssertEqual(GrowEvent.gift.ahead, "拿到小禮物")
        XCTAssertEqual(GrowEvent.move(.roll).reached, "今天學會打滾了")
        XCTAssertEqual(GrowRule.line(left: 3, .move(.roll)), "再 3 天　學會打滾")
        XCTAssertEqual(GrowRule.reached(at: 15)?.row, "第 15 天　學會打滾")
        XCTAssertEqual(GrowRule.reached(at: 15)?.spoken, "第 15 天，學會打滾")
    }

    // MARK: 下一個、還差幾天、走了幾成

    func testNextAndUpcoming() {
        XCTAssertEqual(GrowRule.next(nodes: 0)?.at, 1)
        XCTAssertEqual(GrowRule.next(nodes: 1)?.at, 5)
        XCTAssertEqual(GrowRule.next(nodes: 20)?.at, 21)
        XCTAssertEqual(GrowRule.next(nodes: 21)?.at, 25)
        XCTAssertEqual(GrowRule.next(nodes: 44)?.at, 45)
        XCTAssertNil(GrowRule.next(nodes: 45))
        XCTAssertEqual(GrowRule.upcoming(nodes: 12).map(\.at), [15, 21, 25])
        XCTAssertEqual(GrowRule.upcoming(nodes: 40).map(\.at), [45])
        XCTAssertTrue(GrowRule.upcoming(nodes: 45).isEmpty)
        XCTAssertTrue(GrowRule.upcoming(nodes: 3, limit: 0).isEmpty)
    }

    func testPartRunsFromThePreviousStepToTheNext() {
        XCTAssertEqual(GrowRule.part(nodes: 0), 0, accuracy: 0.001)
        XCTAssertEqual(GrowRule.part(nodes: 1), 0, accuracy: 0.001, "剛到里程碑，下一段從頭開始")
        XCTAssertEqual(GrowRule.part(nodes: 3), 0.5, accuracy: 0.001, "1 到 5 走了一半")
        XCTAssertEqual(GrowRule.part(nodes: 18), 0.5, accuracy: 0.001, "15 到 21 走了一半")
        XCTAssertEqual(GrowRule.part(nodes: 44), 0.8, accuracy: 0.001, "40 到 45 走了四格")
        XCTAssertEqual(GrowRule.part(nodes: 45), 1, accuracy: 0.001)
        XCTAssertEqual(GrowRule.part(nodes: 99), 1, accuracy: 0.001)
        // 每多做一天，同一段裡只會往前
        for n in 0..<44 where GrowRule.reached(at: n + 1) == nil {
            XCTAssertGreaterThan(GrowRule.part(nodes: n + 1), GrowRule.part(nodes: n), "第 \(n + 1) 天")
        }
    }

    // MARK: 成長條

    func testStatusBeforeTheNextStep() {
        let egg: GrowStatus = GrowRule.status(nodes: 0, hat: 0, fedToday: false)
        XCTAssertEqual(egg.text, "再 1 天　孵出來")
        XCTAssertEqual(egg.spoken, "再 1 天，孵出來")
        XCTAssertEqual(egg.left, 1)
        XCTAssertEqual(egg.part, 0, accuracy: 0.001)

        let roll: GrowStatus = GrowRule.status(nodes: 12, hat: 0, fedToday: true)
        XCTAssertEqual(roll.text, "再 3 天　學會打滾")
        XCTAssertEqual(roll.left, 3)
        XCTAssertEqual(roll.part, 0.4, accuracy: 0.001)

        XCTAssertEqual(GrowRule.status(nodes: 5, hat: 0, fedToday: false).text, "再 2 天　拿到小禮物")
        XCTAssertEqual(GrowRule.status(nodes: 20, hat: 0, fedToday: true).text, "再 1 天　長大")
        XCTAssertEqual(GrowRule.status(nodes: 44, hat: 3, fedToday: false).text, "再 1 天　長大")
        XCTAssertEqual(GrowRule.status(nodes: -3, hat: 0, fedToday: false).text, "再 1 天　孵出來", "負的當成 0")
    }

    func testStatusOnTheDayItGetsThere() {
        // 今天剛好做到：條是滿的，講到了什麼
        let hatched: GrowStatus = GrowRule.status(nodes: 1, hat: 0, fedToday: true)
        XCTAssertEqual(hatched.text, "今天孵出來了")
        XCTAssertEqual(hatched.part, 1, accuracy: 0.001)
        XCTAssertNil(hatched.left)
        XCTAssertEqual(GrowRule.status(nodes: 7, hat: 0, fedToday: true).text, "今天拿到小禮物了")
        XCTAssertEqual(GrowRule.status(nodes: 21, hat: 0, fedToday: true).text, "今天長大了")
        XCTAssertEqual(GrowRule.status(nodes: 45, hat: 2, fedToday: true).text, "今天長大了")
        // 隔天（還沒做）：換成下一段，從頭開始
        let next: GrowStatus = GrowRule.status(nodes: 21, hat: 0, fedToday: false)
        XCTAssertEqual(next.text, "再 4 天　學會彈高")
        XCTAssertEqual(next.part, 0, accuracy: 0.001)
        XCTAssertEqual(GrowRule.status(nodes: 1, hat: 0, fedToday: false).text, "再 4 天　學會吐泡泡")
    }

    func testAfterFortyFiveItShowsGraduation() {
        // 第 45 天的隔天起：看草帽那 8 步
        let start: GrowStatus = GrowRule.status(nodes: 45, hat: 0, fedToday: false)
        XCTAssertEqual(start.text, "離畢業　0／8")
        XCTAssertEqual(start.part, 0, accuracy: 0.001)
        XCTAssertNil(start.left)
        XCTAssertEqual(GrowRule.status(nodes: 46, hat: 3, fedToday: true).text, "離畢業　3／8")
        let close: GrowStatus = GrowRule.status(nodes: 60, hat: 5, fedToday: true)
        XCTAssertEqual(close.text, "快畢業了　5／8")
        XCTAssertEqual(close.spoken, "快畢業了，8 步走了 5 步")
        XCTAssertEqual(close.part, 0.625, accuracy: 0.001)
        XCTAssertEqual(GrowRule.status(nodes: 60, hat: 4, fedToday: false).text, "快畢業了　4／8")
        let done: GrowStatus = GrowRule.status(nodes: 70, hat: 8, fedToday: true)
        XCTAssertEqual(done.text, "可以畢業了")
        XCTAssertEqual(done.part, 1, accuracy: 0.001)
        XCTAssertEqual(GrowRule.graduating(hat: 99).text, "可以畢業了", "超過 8 當成 8")
        XCTAssertEqual(GrowRule.graduating(hat: -1).text, "離畢業　0／8")
        // 草帽 8 步就是畢業判定那一條，這裡不另外算
        XCTAssertEqual(RoomRule.hatFull, 8)
    }

    // MARK: 從紀錄算

    func testGrowStatusReadsTheRecords() {
        XCTAssertNil(AppState().growStatus(id, today: D), "沒有在養的")
        XCTAssertNil(raising(3).growStatus("hab-other", today: D), "找不到的")
        XCTAssertEqual(raising(0).growStatus(id, today: D)?.text, "再 1 天　孵出來")
        XCTAssertEqual(raising(12).growStatus(id, today: D)?.text, "再 3 天　學會打滾")
        XCTAssertEqual(raising(15).growStatus(id, today: D)?.text, "今天學會打滾了")
        XCTAssertEqual(raising(15, today: false).growStatus(id, today: D)?.text, "再 6 天　長大")
        XCTAssertEqual(raising(50).growStatus(id, today: D)?.text, "離畢業　0／8")
    }

    func testGraduatesHaveNoGrowStatus() {
        var s: AppState = raising(50)
        s.basket.append(Potato(floor: "打開檔案寫一句", trigger: "刷完牙", nodes: 50, ret: 0, days: 81,
                               planted: D.adding(-80), dug: D, id: "pot-grow", habit: id))
        XCTAssertNil(s.growStatus(id, today: D))
    }
}
