import XCTest
@testable import Shuji

/// 房間三面牆的純函式（Core/RoomRule.swift，docs/房間三面牆-規格.md 第三節）：
/// 草帽 0／6／7／8、罐子在回顧日與隔天、軟木板不足與超過 6 張、木架分層、櫃門貼紙、蠟燭、架上「新」、一疊信
@MainActor
final class RoomRuleTests: XCTestCase {
    private let id = "hab-room"
    /// 2026-11-22 是星期日
    private let D = DayKey("2026-11-22")!

    /// 養了 40 天、回顧日就是 D 那個星期幾
    private func raising() -> AppState {
        var s = AppState()
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "刷完牙", planted: D.adding(-40), id: id)
        s.settings.reviewDay = D.weekday
        return s
    }

    private func feed(_ s: inout AppState, _ day: DayKey) {
        s.records.append(DayRecord(id: "rec-\(day.string)", habit: id, kind: .done, day: day,
                                   at: nil, tz: "Asia/Taipei", source: .hold))
    }

    private func signals(n: Int, s1: Bool = false, s2: Bool = false, s3: Bool = false) -> AppState.Signals {
        AppState.Signals(s1: s1, flatLow: false, s2: s2, s3: s3, n: n)
    }

    // MARK: 草帽

    func testHatStepsZeroSixSevenEight() {
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 0)), 0)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 3)), 3)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 6)), 6)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 20)), 6, "四問做再多次也只算 6 步")
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 6, s1: true)), 7)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 6, s2: true)), 7)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 9, s1: true, s2: true)), 8)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 9, s1: true, s3: true)), 8)
        XCTAssertEqual(RoomRule.hatSteps(signals(n: 9, s1: true, s2: true, s3: true)), 8, "兩個都過也只加一步")
    }

    /// 8 步正好就是畢業判定
    func testHatFullMatchesGrown() {
        for n in [0, 5, 6, 9] {
            for s1 in [false, true] {
                for s2 in [false, true] {
                    for s3 in [false, true] {
                        let sg = signals(n: n, s1: s1, s2: s2, s3: s3)
                        // S1 要至少 6 次四問才會過，n 不到 6 的 s1 不會出現
                        if s1 && n < 6 { continue }
                        XCTAssertEqual(RoomRule.hatSteps(sg) == RoomRule.hatFull, sg.grown, "n=\(n) \(s1) \(s2) \(s3)")
                    }
                }
            }
        }
    }

    func testHatProgress() {
        XCTAssertNil(AppState().hatProgress(today: D), "沒有在養的")
        var s = raising()
        XCTAssertNil(s.hatProgress(today: D), "還是蛋")
        feed(&s, D.adding(-1))
        XCTAssertEqual(s.hatProgress(today: D), 0)

        // 六次四問，最近三次平穩、平均 5：四問那個訊號過了，7 步
        for i in 0..<6 {
            s.reviews.append(WeeklyReview(date: D.adding(-35 + i * 7), scores: [5, 5, 5, 5], id: "rev-\(i)", habit: id))
        }
        XCTAssertTrue(s.signals(today: D).s1)
        XCTAssertEqual(s.hatProgress(today: D) ?? -1, 7.0 / 8.0, accuracy: 0.0001)

        // 壓力週也照做：編好了，跟 grown 同一條
        s.marks.append(Mark(id: "mark-p", habit: id, kind: .pressureYes, day: D.adding(-3), at: nil, tz: nil))
        XCTAssertTrue(s.signals(today: D).grown)
        XCTAssertEqual(s.hatProgress(today: D), 1)

        // 訊號退回去（太久沒做四問），草帽少一圈
        XCTAssertFalse(s.signals(today: D.adding(30)).s1)
        XCTAssertEqual(s.hatProgress(today: D.adding(30)) ?? -1, 7.0 / 8.0, accuracy: 0.0001)
    }

    func testHatLine() {
        XCTAssertNil(RoomRule.hatLine(nil))
        XCTAssertEqual(RoomRule.hatLine(0), "牠長大那天要戴的草帽，剛起頭。")
        XCTAssertEqual(RoomRule.hatLine(0.5), "牠長大那天要戴的草帽，編到一半。")
        XCTAssertEqual(RoomRule.hatLine(1), "草帽編好了。")
    }

    // MARK: 地瓜罐（2026-12-27 收起來了，RoomRule.sillJar 是 false；算法留著）

    func testJarOnReviewDayAndTheDayAfter() {
        XCTAssertEqual(AppState().jarDrops(today: D), 0, "沒有在養的")
        var s = raising()
        // 回顧日往前六天裡做了五天
        for back in [6, 5, 4, 2, 1] { feed(&s, D.adding(-back)) }
        XCTAssertEqual(s.jarDrops(today: D), 5, "回顧日：算到今天為止的七天")
        feed(&s, D)
        XCTAssertEqual(s.jarDrops(today: D), 6)

        // 隔天：新的一週，罐子清空
        let next: DayKey = D.adding(1)
        XCTAssertEqual(s.jarDrops(today: next), 0)
        feed(&s, next)
        XCTAssertEqual(s.jarDrops(today: next), 1)
        feed(&s, next.adding(1))
        XCTAssertEqual(s.jarDrops(today: next.adding(2)), 2, "週間：這一週做了的")
    }

    func testJarNeverMoreThanSeven() {
        var s = raising()
        for back in 0...6 { feed(&s, D.adding(-back)) }
        XCTAssertEqual(s.jarDrops(today: D), RoomRule.jarFull)
        XCTAssertEqual(RoomRule.jarLine(0), "這週還沒有地瓜")
        XCTAssertEqual(RoomRule.jarLine(3), "這週做了 3 天")
    }

    // MARK: 軟木板

    private func cards(_ n: Int) -> [Postcard] {
        (0..<n).map { i in Postcard(spot: HomeSpot.all[i], habit: id, day: D.adding(-20 + i)) }
    }

    func testCorkboardPadsAndKeepsTheLatest() {
        let none: [Postcard?] = RoomRule.corkboard([])
        XCTAssertEqual(none.count, 6)
        XCTAssertTrue(none.allSatisfy { $0 == nil })

        let two: [Postcard] = cards(2)
        let few: [Postcard?] = RoomRule.corkboard(two)
        XCTAssertEqual(few.count, 6)
        XCTAssertEqual(few.compactMap { $0 }, two)
        XCTAssertEqual(few[0], two[0], "有的排前面，空圖釘在後面")
        XCTAssertNil(few[2])

        let eight: [Postcard] = cards(8)
        let many: [Postcard?] = RoomRule.corkboard(eight)
        XCTAssertEqual(many.compactMap { $0 }, Array(eight.suffix(6)), "超過 6 張留最後拿到的 6 張")

        let row: [Postcard?] = RoomRule.corkboard(eight, slots: RoomRule.corkRow)
        XCTAssertEqual(row.compactMap { $0 }, Array(eight.suffix(3)))
        XCTAssertEqual(RoomRule.corkboard(two, slots: 3).count, 3)
    }

    func testPostcardIsNewOnlyTheDayItArrives() {
        let card = Postcard(spot: HomeSpot.all[0], habit: id, day: D.adding(-1))
        XCTAssertTrue(RoomRule.isNew(card, today: D))
        XCTAssertFalse(RoomRule.isNew(card, today: D.adding(1)))
    }

    // MARK: 木架分層

    func testShelfRows() {
        XCTAssertEqual(RoomRule.shelfRows(widths: [], limit: 337), [])
        // 393 寬的手機：層寬 337。112 + 72 + 56 + 56 加三個 8 是 320，放得下
        let top: [CGFloat] = [RoomRule.seatRaising, RoomRule.seatEgg, RoomRule.seatThing, RoomRule.seatThing]
        XCTAssertEqual(RoomRule.shelfRows(widths: top, limit: 337), [[0, 1, 2, 3]])
        // 再多一隻畢業的就換一層
        XCTAssertEqual(RoomRule.shelfRows(widths: top + [RoomRule.seatGraduate], limit: 337), [[0, 1, 2, 3], [4]])
        // 五隻在養的：三隻一層（112 × 3 加兩個 8 是 352 放不下，所以兩隻）
        let five: [CGFloat] = Array(repeating: RoomRule.seatRaising, count: 5)
        XCTAssertEqual(RoomRule.shelfRows(widths: five, limit: 337), [[0, 1], [2, 3], [4]])
        // 比一層還寬的自己一層
        XCTAssertEqual(RoomRule.shelfRows(widths: [400, 56], limit: 337), [[0], [1]])
        // 剛好放滿
        XCTAssertEqual(RoomRule.shelfRows(widths: [100, 100], limit: 208), [[0, 1]])
        XCTAssertEqual(RoomRule.shelfRows(widths: [100, 100], limit: 207), [[0], [1]])
    }

    // MARK: 櫃門貼紙

    func testDoorStickersNewestFirst() {
        let base = Date(timeIntervalSince1970: 1_800_000_000)
        var unlocked: [String: Date] = [:]
        for (i, key) in ["node1", "node7", "node30", "return1", "review1", "node66", "node100", "potato1"].enumerated() {
            unlocked[key] = base.addingTimeInterval(Double(i) * 86_400)
        }
        XCTAssertEqual(RoomRule.doorStickers(unlocked: unlocked), ["potato1", "node100", "node66", "review1", "return1", "node30"])
        XCTAssertEqual(RoomRule.doorStickers(unlocked: unlocked, limit: 2), ["potato1", "node100"])
        // 架子牆矮櫃的小櫃門：平常露 3 張，iPhone SE 露 2 張
        XCTAssertEqual(RoomRule.shelfDoorSlots, 3)
        XCTAssertEqual(RoomRule.shelfDoorSlotsTight, 2)
        XCTAssertEqual(RoomRule.doorStickers(unlocked: unlocked, limit: RoomRule.shelfDoorSlots),
                       ["potato1", "node100", "node66"])
        XCTAssertEqual(RoomRule.doorStickers(unlocked: unlocked, limit: RoomRule.shelfDoorSlotsTight),
                       ["potato1", "node100"])
        XCTAssertEqual(RoomRule.doorStickers(unlocked: [:]), [])
        // 同一刻拿到的照代號排
        XCTAssertEqual(RoomRule.doorStickers(unlocked: ["b": base, "a": base]), ["a", "b"])
    }

    // MARK: 蠟燭

    func testCandle() {
        var s = raising()
        XCTAssertEqual(s.candle(today: D, full: false), .locked)
        XCTAssertEqual(s.candle(today: D, full: true), .out, "還沒做過")
        feed(&s, D.adding(-2))
        feed(&s, D.adding(-1))
        XCTAssertEqual(s.candle(today: D, full: true), .lit(2))
        XCTAssertTrue(s.candle(today: D, full: true).isLit)
        XCTAssertEqual(s.candle(today: D, full: false), .locked)
        s.settings.streakOn = false
        XCTAssertEqual(s.candle(today: D, full: true), .off)
        XCTAssertFalse(s.candle(today: D, full: true).isLit)
        XCTAssertEqual(AppState().candle(today: D, full: true), .out, "沒有在養的")
    }

    /// 2026-12-27 窗台清乾淨：蠟燭、風鈴、地瓜罐都不擺（長到哪看木櫃上的成長條，GrowRuleTests）；
    /// 「今天跳過」的小字不提蠟燭。罐子那一句的算法留著，開關打開就能擺回來
    func testSillIsCleared() {
        XCTAssertFalse(RoomRule.sillCandle)
        XCTAssertFalse(RoomRule.sillChime)
        XCTAssertFalse(RoomRule.sillJar)
        XCTAssertEqual(RoomRule.jarLine(3, streak: nil), "這週做了 3 天")
        XCTAssertEqual(RoomRule.jarLine(3, streak: "連著 12 天"), "這週做了 3 天，連著 12 天")
        XCTAssertEqual(RoomRule.jarLine(0, streak: "連著 2 天"), "這週還沒有地瓜，連著 2 天")
        XCTAssertEqual(RoomRule.skipNote, "連著的天數不會斷")
    }

    // MARK: 架上「新」

    func testNewKeepsakesOnlyTheDayTheyArrive() {
        var s = raising()
        s.outings = [Outing(habit: id, day: D.adding(-9), spot: "haibian.shell"),
                     Outing(habit: id, day: D.adding(-1), spot: "daotian.palm")]
        XCTAssertEqual(s.newKeepsakes(today: D.adding(-8)), [.shell])
        XCTAssertEqual(s.newKeepsakes(today: D.adding(-1)), [])
        XCTAssertEqual(s.newKeepsakes(today: D), [.leaf])
        XCTAssertEqual(s.newKeepsakes(today: D.adding(1)), [])
    }

    // MARK: 一疊信

    func testLettersNewestWeekFirst() {
        XCTAssertEqual(AppState().letters(today: D), [])
        var s = raising()
        for back in 1...20 { feed(&s, D.adding(-back)) }
        XCTAssertEqual(s.letters(today: D), [], "還沒看過週報")
        s.seen = [
            ReportSeen(id: "seen-1", habit: id, week: D.adding(-14), at: nil, tz: nil, from: "review"),
            ReportSeen(id: "seen-2", habit: id, week: D.adding(-7), at: nil, tz: nil, from: "review"),
        ]
        let list: [RoomLetter] = s.letters(today: D)
        XCTAssertEqual(list.count, 2)
        guard list.count == 2, case .week(let first) = list[0], case .week(let second) = list[1] else {
            return XCTFail("應該是兩封週報")
        }
        XCTAssertEqual(first.end, D.adding(-7), "新的在上面")
        XCTAssertEqual(second.end, D.adding(-14))
        XCTAssertEqual(list[0].title, "第 \(first.number) 週")
        XCTAssertEqual(list[0].line, "這週做了 \(first.done) 天。")
        XCTAssertEqual(Set(list.map(\.id)).count, 2)
    }

    /// 12/20 起年度回顧放最上面
    func testYearLetterOnTop() {
        let day = DayKey(year: 2026, month: 12, day: 25)
        var s = AppState()
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "刷完牙", planted: day.adding(-30), id: id)
        for back in 1...20 { feed(&s, day.adding(-back)) }
        s.seen = [ReportSeen(id: "seen-1", habit: id, week: day.adding(-5), at: nil, tz: nil, from: "review")]
        let list: [RoomLetter] = s.letters(today: day)
        XCTAssertEqual(list.count, 2)
        guard let top = list.first, case .year(let review) = top else { return XCTFail("最上面應該是年度回顧") }
        XCTAssertEqual(review.year, 2026)
        XCTAssertEqual(top.title, YearReviewWords.title(2026))
        // 12/19 還沒有
        XCTAssertFalse(s.letters(today: DayKey(year: 2026, month: 12, day: 19)).contains { $0.id == "year-2026" })
    }
}
