import XCTest
@testable import Shuji

// 2026-11-22 是星期日（預設回顧日）
private let T = DayKey("2026-11-22")!

/// 史萊姆第二批：大家頁（原農場）與每月問一句（docs/史萊姆-農場-規格.md）
@MainActor
final class SlimeFarmTests: XCTestCase {
    // MARK: 小工具

    /// 台北 2026-11-26 中午，編號照順序給
    private func makeStore() -> Store {
        let now = Stamp.date("2026-11-26T04:00:00Z")!
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let s = Store(now: { now }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        var n = 0
        s.makeID = { prefix in
            n += 1
            return "\(prefix)-\(n)"
        }
        return s
    }

    private func habit(_ id: String, floor: String, planted: DayKey = T.adding(-200), name: String = "") -> Habit {
        Habit(floor: floor, trigger: "刷完牙", planted: planted, id: id, name: name)
    }

    /// 挖出來：習慣進 pastHabits，地瓜放竹籃最前面（跟 Store.dig 一樣），編號是 pot-習慣編號
    private func graduate(_ s: inout AppState, _ h: Habit, dug: DayKey) {
        s.pastHabits.append(h)
        s.basket.insert(Potato(floor: h.floor, trigger: h.trigger, nodes: 0, ret: 0,
                               days: DayKey.days(from: h.planted, to: dug) + 1, planted: h.planted, dug: dug,
                               id: "pot-\(h.id)", habit: h.id), at: 0)
    }

    private func check(_ potato: String, _ day: DayKey, still: Bool) -> BasketCheck {
        BasketCheck(id: "chk-\(potato)-\(day.string)", potato: potato, day: day, still: still)
    }

    /// 正在種「坐上蒲團」、這週的四問做過了：竹籃那一句問得出來
    private func asking() -> AppState {
        var s = AppState()
        s.habit = Habit(floor: "坐上蒲團", trigger: "刷完牙", planted: T.adding(-30), id: "now")
        s.reviews = [WeeklyReview(date: T, scores: [4, 4, 4, 4], id: "rev-now", habit: "now")]
        return s
    }

    // MARK: 居民清單

    func testResidentsAreGraduatesWithAHabit() {
        var s = AppState()
        XCTAssertEqual(s.slimeResidents(today: T), [])
        graduate(&s, habit("b", floor: "換上球鞋出門", name: "跑步"), dug: T.adding(-10))
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-40))
        // 舊地瓜沒有習慣編號
        let old = Potato(floor: "舊地瓜", trigger: "刷完牙", nodes: 70, ret: 3, days: 80,
                         planted: T.adding(-400), dug: T.adding(-300), id: "pot-old")
        s.basket.append(old)
        // 有編號但對不到習慣，算不出史萊姆
        let lost = Potato(floor: "不見了", trigger: "刷完牙", nodes: 1, ret: 0, days: 1,
                          planted: T.adding(-90), dug: T.adding(-80), id: "pot-lost", habit: "lost")
        s.basket.append(lost)

        let list = s.slimeResidents(today: T)
        XCTAssertEqual(list.map(\.id), ["a", "b"], "照挖出來的先後，早的在前")
        XCTAssertEqual(list.map(\.potato.id), ["pot-a", "pot-b"])
        XCTAssertEqual(list.map(\.days), [40, 10])
        XCTAssertEqual(list.map(\.stay), ["住了 1 個月", "住了 10 天"])
        XCTAssertEqual(list.map(\.ground), [.forest, .meadow])
        XCTAssertEqual(list.map(\.waiting), [false, false])
        XCTAssertEqual(list[1].slime.title, "跑步")
        XCTAssertEqual(list[0].slime.look.stage, .graduate)
        XCTAssertEqual(list[0].slime, s.slimeProfile("a", today: T))

        XCTAssertTrue(s.isResident(s.basket[0], today: T))
        XCTAssertFalse(s.isResident(old, today: T))
        XCTAssertFalse(s.isResident(lost, today: T))
        XCTAssertEqual(s.slimeResidents(today: T.adding(-60)).map(\.days), [0, 0], "最少 0")
    }

    func testReplantedOneLeaves() {
        var s = AppState()
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-40))
        graduate(&s, habit("b", floor: "換上球鞋出門"), dug: T.adding(-10))
        let a = s.basket[1]
        s.habit = habit("c", floor: "讀一頁書", planted: T.adding(-5))
        XCTAssertEqual(s.slimeResidents(today: T).map(\.id), ["b"], "同一句重新種下去，牠回苗圃了")
        XCTAssertFalse(s.isResident(a, today: T))
        // 放在 others 也一樣
        s.others = [s.habit!]
        s.habit = habit("d", floor: "喝一杯水", planted: T.adding(-3))
        XCTAssertEqual(s.slimeResidents(today: T).map(\.id), ["b"])
        // 換了最小一步就回來
        s.others = []
        XCTAssertEqual(s.slimeResidents(today: T).map(\.id), ["a", "b"])
    }

    func testSameFloorKeepsTheLatest() {
        var s = AppState()
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-40))
        graduate(&s, habit("b", floor: "換上球鞋出門"), dug: T.adding(-10))
        graduate(&s, habit("c", floor: "讀一頁書", planted: T.adding(-39)), dug: T.adding(-2))
        XCTAssertEqual(s.slimeResidents(today: T).map(\.id), ["b", "c"], "再畢業一次，只留最近挖出來的")
        XCTAssertFalse(s.isResident(s.basket[2], today: T))
        XCTAssertTrue(s.isResident(s.basket[0], today: T))
    }

    // MARK: 地、住多久

    func testGround() {
        let cases: [(String, String, SlimeGround)] = [
            ("換上球鞋出門", "", .meadow),
            ("讀一頁書", "", .forest),
            ("背一個單字", "", .forest),
            ("打開檔案寫一句", "", .forest),
            ("喝一杯水", "", .pond),
            ("坐上蒲團按計時器", "", .moonHill),
            ("關燈躺好", "早睡", .moonHill),
            ("十一點前睡覺", "", .moonHill),
            ("掃地", "", .garden),
            ("摸摸貓", "", .garden),
        ]
        for (floor, name, ground) in cases {
            XCTAssertEqual(SlimeRule.ground(for: habit("a", floor: floor, name: name)), ground, floor)
        }
        XCTAssertEqual(SlimeGround.allCases.map(\.name), ["草原", "森林", "月之丘", "池塘", "花園"])
    }

    func testStay() {
        let cases: [(Int, String)] = [
            (0, "住了 0 天"), (12, "住了 12 天"), (29, "住了 29 天"),
            (30, "住了 1 個月"), (59, "住了 1 個月"), (60, "住了 2 個月"), (150, "住了 5 個月"),
        ]
        for (days, text) in cases { XCTAssertEqual(SlimeRule.stay(days: days), text) }
    }

    // MARK: 每月問一句

    /// 沒有在養的、四問也沒做：大家頁照樣看得出誰可以問
    func testDueAfterThirtyDays() {
        var s = AppState()
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-29))
        XCTAssertEqual(s.slimeResidents(today: T).map(\.due), [false])
        XCTAssertEqual(s.slimeResidents(today: T.adding(1)).map(\.due), [true])

        s.checks = [check("pot-a", T.adding(1), still: true)]
        XCTAssertEqual(s.slimeResidents(today: T.adding(30)).map(\.due), [false], "每隻隔 30 天")
        XCTAssertEqual(s.slimeResidents(today: T.adding(31)).map(\.due), [true])

        s.queue = ["讀一頁書"]
        let waiting = s.slimeResidents(today: T.adding(31))
        XCTAssertEqual(waiting.map(\.waiting), [true])
        XCTAssertEqual(waiting.map(\.due), [false], "排著的不再問")

        s.queue = []
        s.checks = [check("pot-a", T.adding(-60), still: false), check("pot-a", T.adding(-30), still: false)]
        XCTAssertEqual(s.slimeResidents(today: T.adding(31)).map(\.due), [false], "連兩次說掉了的照舊不問")
    }

    /// 開關拿掉了（2026-12-22）：舊存檔裡關著的，居民照樣一個月問一次
    func testOldSwitchOffIsIgnoredWhenAsking() {
        var s = asking()
        s.settings.slimeOn = false
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-29))
        XCTAssertNil(s.basketAsk(today: T), "居民挖出來 30 天後才問")
        s.basket[0].dug = T.adding(-30)
        XCTAssertEqual(s.basketAsk(today: T)?.id, "pot-a")

        s.basket[0].dug = T.adding(-90)
        s.checks = [check("pot-a", T.adding(-29), still: true)]
        XCTAssertNil(s.basketAsk(today: T), "每隻隔 30 天")
        s.checks = [check("pot-a", T.adding(-30), still: true)]
        XCTAssertEqual(s.basketAsk(today: T)?.id, "pot-a")
    }

    func testResidentIsAskedMonthly() {
        var s = asking()
        XCTAssertTrue(s.settings.slimeOn)
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-29))
        XCTAssertNil(s.basketAsk(today: T), "居民挖出來 30 天後才問")
        s.basket[0].dug = T.adding(-30)
        XCTAssertEqual(s.basketAsk(today: T)?.id, "pot-a")

        s.basket[0].dug = T.adding(-90)
        s.checks = [check("pot-a", T.adding(-29), still: true)]
        XCTAssertNil(s.basketAsk(today: T), "每隻隔 30 天")
        s.checks = [check("pot-a", T.adding(-30), still: true)]
        XCTAssertEqual(s.basketAsk(today: T)?.id, "pot-a")

        // 其餘條件不動
        s.checks.append(check("pot-x", T, still: true))
        XCTAssertNil(s.basketAsk(today: T), "這個回顧週問過了")
        s.checks.removeLast()
        s.queue = ["讀一頁書"]
        XCTAssertNil(s.basketAsk(today: T), "已經排隊的不問")
        s.queue = []
        s.reviews = []
        XCTAssertNil(s.basketAsk(today: T), "四問還沒做就不問")
    }

    /// 開著的時候，沒有習慣編號的舊地瓜照舊 14 天、7 天
    func testOldPotatoKeepsWeeklyWhenOn() {
        var s = asking()
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-20))
        s.basket.append(Potato(floor: "舊地瓜", trigger: "刷完牙", nodes: 70, ret: 3, days: 80,
                               planted: T.adding(-400), dug: T.adding(-14), id: "pot-old"))
        XCTAssertEqual(s.basketAsk(today: T)?.id, "pot-old", "居民還沒滿 30 天，輪到舊地瓜")
        s.checks = [check("pot-old", T.adding(-7), still: true)]
        XCTAssertEqual(s.basketAsk(today: T)?.id, "pot-old")
        s.checks = [check("pot-old", T.adding(-6), still: true)]
        XCTAssertNil(s.basketAsk(today: T))
    }

    // MARK: 答掉了

    /// 種一個、挖出來、再種別的：竹籃裡有一隻居民
    private func storeWithResident() -> Store {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.dig()
        s.plantNext()
        s.plant(floor: "坐上蒲團按計時器", trigger: "刷完牙")
        return s
    }

    func testResidentFadedOnceGoesToTheQueue() throws {
        let s = storeWithResident()
        s.addQueue("喝一杯水")
        let p = try XCTUnwrap(s.state.basket.first)
        XCTAssertTrue(s.state.isResident(p, today: s.today))
        s.answerBasket(p, still: true)
        XCTAssertEqual(s.state.queue, ["喝一杯水"], "還在就不排")
        s.answerBasket(p, still: false)
        XCTAssertEqual(s.state.queue, ["讀一頁書", "喝一杯水"], "居民說一次掉了就排到最前面")
        XCTAssertEqual(s.state.basket.count, 1, "地瓜留在竹籃")
        let r = try XCTUnwrap(s.state.slimeResidents(today: s.today).first)
        XCTAssertTrue(r.waiting)
        XCTAssertFalse(r.due)
        s.answerBasket(p, still: false)
        XCTAssertEqual(s.state.queue, ["讀一頁書", "喝一杯水"], "不會排兩次")
        XCTAssertEqual(s.state.habit?.floor, "坐上蒲團按計時器", "不搶正在種的")
    }

    /// 開關拿掉了（2026-12-22）：舊存檔裡關著的，居民照樣說一次掉了就排
    func testOldSwitchOffIsIgnoredWhenAnswering() throws {
        let s = storeWithResident()
        s.updateSettings { $0.slimeOn = false }
        let p = try XCTUnwrap(s.state.basket.first)
        s.answerBasket(p, still: false)
        XCTAssertEqual(s.state.queue, ["讀一頁書"])
    }

    // MARK: 回來的小花（第三批）

    /// 從種下那天起連續記 days 天，missing 是漏掉第幾天（0 是種下那天）
    private func log(_ s: inout AppState, _ h: Habit, days: Int, missing: Set<Int> = []) {
        for i in 0..<days where !missing.contains(i) {
            s.records.append(DayRecord(id: "rec-\(h.id)-\(i)", habit: h.id, kind: .done, day: h.planted.adding(i),
                                       at: nil, tz: nil, source: .hold))
        }
    }

    func testFarmFlowersCountEveryReturnOnTheFamilyTree() {
        var s = AppState()
        XCTAssertEqual(s.farmFlowers(today: T), 0, "什麼都沒有")

        // 畢業的：每天都記，一次都沒停過
        let steady = habit("steady", floor: "喝一杯水", planted: T.adding(-300))
        log(&s, steady, days: 61)
        graduate(&s, steady, dug: T.adding(-240))
        XCTAssertEqual(s.farmFlowers(today: T), 0, "沒停過就沒有花")

        // 畢業的：停過兩次（連漏兩天算一次）
        let a = habit("a", floor: "讀一頁書", planted: T.adding(-200))
        log(&s, a, days: 101, missing: [10, 11, 40])
        graduate(&s, a, dug: T.adding(-100))
        XCTAssertEqual(s.farmFlowers(today: T), 2, "畢業的也算")

        // 在養的：停過三次，記到昨天
        let now = habit("now", floor: "坐上蒲團", planted: T.adding(-30))
        s.habit = now
        log(&s, now, days: 30, missing: [5, 12, 20])
        XCTAssertEqual(s.farmFlowers(today: T), 5, "在養的加畢業的")

        // 同時養的另一個
        let other = habit("other", floor: "換上球鞋出門", planted: T.adding(-20))
        s.others = [other]
        log(&s, other, days: 20, missing: [7])
        XCTAssertEqual(s.farmFlowers(today: T), 6)

        // 收起來的（沒有挖出來）不在家譜上，不算
        let gone = habit("gone", floor: "摸摸貓", planted: T.adding(-90))
        s.pastHabits.append(gone)
        log(&s, gone, days: 30, missing: [3, 9])
        XCTAssertEqual(s.farmFlowers(today: T), 6, "收起來的不算")
    }

    /// 最多畫 12 朵是畫面的事，核心照實數
    func testFarmFlowersAreNotCappedInTheCore() {
        var s = AppState()
        let a = habit("a", floor: "讀一頁書", planted: T.adding(-200))
        // 每隔三天漏一天：第 3、6、…、45 天，一共 15 次
        let missing = Set(stride(from: 3, through: 45, by: 3))
        log(&s, a, days: 61, missing: missing)
        graduate(&s, a, dug: T.adding(-140))
        XCTAssertEqual(missing.count, 15)
        XCTAssertEqual(s.farmFlowers(today: T), 15)
        XCTAssertGreaterThan(s.farmFlowers(today: T), FarmView.flowerSlots)
    }

    // MARK: 二次發芽

    func testSecondSprout() {
        var s = AppState()
        graduate(&s, habit("a", floor: "讀一頁書"), dug: T.adding(-40))
        XCTAssertFalse(s.isSecondSprout("a"))
        XCTAssertFalse(s.isSecondSprout("沒有這個"))
        XCTAssertEqual(s.slimeProfile("a", today: T)?.second, false)

        s.habit = habit("c", floor: "讀一頁書", planted: T.adding(-40))
        XCTAssertTrue(s.isSecondSprout("c"), "挖出來那天就種回去也算")
        XCTAssertEqual(s.slimeProfile("c", today: T)?.second, true)
        XCTAssertFalse(s.isSecondSprout("a"), "先來的那隻不是")

        s.habit = habit("c", floor: "讀一頁書", planted: T.adding(-41))
        XCTAssertFalse(s.isSecondSprout("c"), "那顆是它種下去之後才挖的")
        s.habit = habit("c", floor: "讀完一個小節", planted: T.adding(-5))
        XCTAssertFalse(s.isSecondSprout("c"), "不是同一句")
    }

    func testReplantFromTheQueueThenGraduateAgain() throws {
        let s = storeWithResident()
        let p = try XCTUnwrap(s.state.basket.first)
        let first = try XCTUnwrap(p.habit)
        s.answerBasket(p, still: false)
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let second = try XCTUnwrap(s.state.habit?.id)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(s.state.queue, [])
        XCTAssertEqual(s.state.slimeResidents(today: s.today), [], "舊的那隻離開大家頁的架子")
        XCTAssertTrue(s.state.isSecondSprout(second))
        XCTAssertFalse(s.state.isSecondSprout(first))
        XCTAssertEqual(s.state.slimeProfile(second, today: s.today)?.second, true)
        XCTAssertEqual(s.state.slimeProfile(first, today: s.today)?.second, false)

        s.advance(days: 40)
        s.logToday()
        s.dig()
        XCTAssertEqual(s.state.slimeResidents(today: s.today).map(\.id), [second], "剛挖出來就住進去，舊的不回來")
        s.plantNext()
        let list = s.state.slimeResidents(today: s.today)
        XCTAssertEqual(list.map(\.id), [second], "架子上只留最近畢業的那隻")
        XCTAssertEqual(list.first?.slime.second, true)
        XCTAssertEqual(list.first?.days, 0)
    }

    // MARK: 第二批：大家頁＝全部習慣（docs/史萊姆為主-第二批規格.md）

    func testRaisingListsGrowingButNotTheJustGraduated() {
        var s = AppState()
        XCTAssertEqual(s.slimeRaising(today: T), [])
        let reading: Habit = habit("b", floor: "讀一頁書", planted: T.adding(-9), name: "閱讀")
        s.habit = reading
        s.others = [habit("a", floor: "換上球鞋出門", planted: T.adding(-30), name: "跑步")]
        let list: [SlimeRaising] = s.slimeRaising(today: T)
        XCTAssertEqual(list.map(\.id), ["a", "b"], "照種下去的先後")
        XCTAssertEqual(list.map(\.day), [31, 10], "種的那天是第 1 天")
        XCTAssertEqual(list.map(\.ground), [.meadow, .forest])
        XCTAssertEqual(list.map(\.slime.title), ["跑步", "閱讀"])
        XCTAssertEqual(list.map(\.slime.look.stage), [.egg, .egg], "還沒做過是蛋")
        XCTAssertEqual(list.last?.slime, s.slimeProfile("b", today: T))

        // 剛畢業那一刻：習慣還在原位，也在 basket 裡。只算畢業的
        graduate(&s, reading, dug: T)
        s.justDug = s.basket.first
        XCTAssertEqual(s.slimeRaising(today: T).map(\.id), ["a"])
        XCTAssertEqual(s.slimeResidents(today: T).map(\.id), ["b"])
    }

    func testFarmSummarySkipsZeros() {
        XCTAssertEqual(SlimeRule.farmSummary(raising: 1, graduated: 2), "在養 1 隻・畢業 2 隻")
        XCTAssertEqual(SlimeRule.farmSummary(raising: 3, graduated: 0), "在養 3 隻")
        XCTAssertEqual(SlimeRule.farmSummary(raising: 0, graduated: 4), "畢業 4 隻")
        XCTAssertNil(SlimeRule.farmSummary(raising: 0, graduated: 0), "兩個都 0 整行不畫")
    }

    func testFedTextCountsPotatoesNotNodes() {
        XCTAssertEqual(SlimeRule.fedText(nodes: 0), "還沒做過", "蛋")
        XCTAssertEqual(SlimeRule.fedText(nodes: 1), "做了 1 天")
        XCTAssertEqual(SlimeRule.fedText(nodes: 45), "做了 45 天")
    }

    /// 大家頁的木架：在養的一層兩隻、畢業的一層三隻，坐不下往下加一層
    func testShelvesChunkByRow() {
        XCTAssertEqual(FarmView.chunks([1, 2, 3, 4, 5], by: FarmView.raisingPerShelf), [[1, 2], [3, 4], [5]])
        XCTAssertEqual(FarmView.chunks([1, 2, 3, 4], by: FarmView.graduatesPerShelf), [[1, 2, 3], [4]])
        XCTAssertEqual(FarmView.chunks([Int](), by: FarmView.graduatesPerShelf), [])
    }
}
