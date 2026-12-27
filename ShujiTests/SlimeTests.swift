import XCTest
@testable import Shuji

private let T = DayKey("2026-11-26")!

/// 史萊姆：孵育加家譜（docs/史萊姆-規格.md）
@MainActor
final class SlimeTests: XCTestCase {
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

    private func habit(_ id: String, floor: String = "摸摸貓", trigger: String = "刷完牙",
                       planted: DayKey = T.adding(-60), name: String = "") -> Habit {
        Habit(floor: floor, trigger: trigger, planted: planted, id: id, name: name)
    }

    private func done(_ id: String, _ days: [DayKey]) -> [DayRecord] {
        days.map { DayRecord(id: "rec-\(id)-\($0.string)", habit: id, kind: .done, day: $0, at: nil, tz: nil, source: .hold) }
    }

    private func graduate(_ s: inout AppState, _ h: Habit, dug: DayKey) {
        s.pastHabits.append(h)
        s.basket.insert(Potato(floor: h.floor, trigger: h.trigger, nodes: 0, ret: 0,
                               days: DayKey.days(from: h.planted, to: dug) + 1, planted: h.planted, dug: dug,
                               id: "pot-\(h.id)", habit: h.id), at: 0)
    }

    private func birth(_ s: AppState, _ id: String) -> SlimeBirth? { s.slimes.first { $0.habit == id } }

    private func json(_ s: AppState) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any])
    }

    private func decode(_ obj: [String: Any]) throws -> AppState {
        try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: obj))
    }

    // MARK: 今天頁的格子

    func testGrowthDots() {
        XCTAssertNil(SlimeRule.growthDots(nodes: 0), "蛋沒有格子")
        let expect: [(nodes: Int, filled: Int, total: Int)] = [
            (1, 1, 20), (20, 20, 20), (21, 1, 24), (44, 24, 24), (45, 24, 24), (100, 24, 24),
        ]
        for e in expect {
            let dots = SlimeRule.growthDots(nodes: e.nodes)
            XCTAssertEqual(dots?.filled, e.filled, "第 \(e.nodes) 次亮幾格")
            XCTAssertEqual(dots?.total, e.total, "第 \(e.nodes) 次一共幾格")
        }
        // 格數從門檻算：幼體是到少年前的次數，少年和成體是到成體前的次數
        XCTAssertEqual(SlimeRule.growthDots(nodes: SlimeRule.babyNodes)?.total, SlimeRule.teenNodes - SlimeRule.babyNodes)
        XCTAssertEqual(SlimeRule.growthDots(nodes: SlimeRule.teenNodes)?.total, SlimeRule.adultNodes - SlimeRule.teenNodes)
    }

    // MARK: 存檔

    func testOldSaveWithoutSlimeFields() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.updateSettings { $0.slimeOn = false }
        var obj = try json(s.state)
        obj.removeValue(forKey: "slimes")
        obj.removeValue(forKey: "nextGene")
        var settings = try XCTUnwrap(obj["settings"] as? [String: Any])
        settings.removeValue(forKey: "slimeOn")
        obj["settings"] = settings
        var old = try decode(obj)
        XCTAssertTrue(old.slimes.isEmpty)
        XCTAssertNil(old.nextGene)
        XCTAssertTrue(old.settings.slimeOn, "預設開")
        XCTAssertEqual(old.habit?.floor, "讀一頁書")
        XCTAssertTrue(old.ensureSlimes())
        XCTAssertEqual(old.slimes.map(\.kind), [.diedou])
    }

    func testRoundTrip() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.dig()
        s.plantNext()
        s.plant(floor: "打開檔案寫一句", trigger: "坐到書桌前")
        s.chooseNextGene(GeneRef(habit: s.state.slimes[0].habit, gene: .speed))
        s.updateSettings { $0.slimeOn = false }
        let back = try decode(json(s.state))
        XCTAssertEqual(back.slimes, s.state.slimes)
        XCTAssertEqual(back.nextGene, s.state.nextGene)
        XCTAssertFalse(back.settings.slimeOn)
    }

    func testBrokenSlimeDoesNotBreakTheFile() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.logToday()
        let id = try XCTUnwrap(s.state.habit?.id)
        var obj = try json(s.state)
        obj["slimes"] = [["habit": 3], ["habit": id, "kind": "diedou"], ["habit": "x", "kind": "沒有這隻"]] as [[String: Any]]
        obj["nextGene"] = "壞的"
        var back = try decode(obj)
        XCTAssertEqual(back.slimes, [SlimeBirth(habit: id, kind: .diedou, inherit: nil)])
        XCTAssertNil(back.nextGene)
        XCTAssertEqual(back.records.count, 1)

        obj["slimes"] = "整欄壞掉"
        back = try decode(obj)
        XCTAssertTrue(back.slimes.isEmpty)
        XCTAssertEqual(back.habit?.id, id)
    }

    func testImportFillsSlimesAndUndoBringsThemBack() throws {
        let a = makeStore()
        a.state = AppState.demo(today: T)
        let text = a.exportJSON()
        XCTAssertTrue(a.state.slimes.isEmpty, "直接塞的資料還沒派")

        let b = makeStore()
        b.plant(floor: "讀一頁書", trigger: "上床前")
        let before = b.state.slimes
        XCTAssertTrue(b.importJSON(text))
        XCTAssertEqual(b.state.slimes.map(\.kind), [.taro], "舊地瓜沒有習慣編號，不派")
        XCTAssertEqual(b.state.slimeFamily(today: T).count, 1)
        b.undoImport()
        XCTAssertEqual(b.state.slimes, before)
    }

    // MARK: 體型、顏色

    func testStageBoundaries() {
        let expected: [(Int, SlimeStage, Int?)] = [
            (0, .egg, 1), (1, .baby, 20), (20, .baby, 1), (21, .teen, 24), (44, .teen, 1), (45, .adult, nil),
        ]
        for (n, stage, next) in expected {
            var s = AppState()
            let h = habit("a")
            s.habit = h
            s.records = done("a", (0..<n).map { h.planted.adding($0) })
            let p = s.slimeProfile("a", today: T)
            XCTAssertEqual(p?.nodes, n)
            XCTAssertEqual(p?.look.stage, stage, "\(n) 節")
            XCTAssertEqual(p?.nodesToNext, next, "\(n) 節")
            // 天天做，沒有回來過：時段第 7 次、地點第 21 次
            let own: [SlimeTrait] = (n >= 7 ? [.day] : []) + (n >= 21 ? [.home] : [])
            XCTAssertEqual(p?.own, own, "第 \(n) 次長出來的")
            XCTAssertEqual(p?.look.traits, own)
        }
    }

    func testUndoneAndDoubleRecordsCountOnce() {
        var s = AppState()
        s.habit = habit("a")
        s.records = done("a", [T, T, T.adding(-1)])
        s.records[2].deletedAt = "2026-11-26T04:00:00Z"
        XCTAssertEqual(s.slimeProfile("a", today: T)?.nodes, 1)
    }

    func testEaseRange() {
        XCTAssertEqual(SlimeRule.ease(score: nil), 0)
        XCTAssertEqual(SlimeRule.ease(score: 1), 0)
        XCTAssertEqual(SlimeRule.ease(score: 2.5), 0.5, accuracy: 0.0001)
        XCTAssertEqual(SlimeRule.ease(score: 4), 1)
        XCTAssertEqual(SlimeRule.ease(score: 7), 1)
    }

    func testEaseNeverGoesDown() {
        var s = AppState()
        s.habit = habit("a")
        s.others = [habit("b")]
        XCTAssertNil(s.slimeProfile("a", today: T)?.score)
        s.reviews = [
            WeeklyReview(date: T.adding(-14), scores: [4, 4, 4, 4], habit: "a"),
            WeeklyReview(date: T.adding(-7), scores: [2, 2, 2, 2], habit: "a"),
        ]
        XCTAssertEqual(s.slimeProfile("a", today: T)?.look.ease, 1)
        XCTAssertEqual(s.slimeProfile("a", today: T)?.score, 4)
        XCTAssertEqual(s.slimeProfile("b", today: T)?.look.ease, 0, "別人的四問不算")
    }

    // MARK: 基因

    func testTimeAndPlaceWords() {
        let cases: [(String, SlimeTrait, SlimeTrait)] = [
            ("上床前", .night, .home),
            ("坐上捷運", .day, .road),
            ("咖啡端上桌", .morning, .home),
            ("午餐吃完", .day, .home),
            ("起床喝完第一杯水", .morning, .home),
            ("晚餐後喝咖啡", .night, .home),
            ("早上開會前", .morning, .work),
            ("開車到公司", .day, .road),
        ]
        for (trigger, time, place) in cases {
            XCTAssertEqual(SlimeRule.time(trigger: trigger), time, trigger)
            XCTAssertEqual(SlimeRule.place(trigger: trigger), place, trigger)
        }
    }

    func testFlowersComeFromReturns() {
        for (returns, trait) in [(0, nil), (3, SlimeTrait.flowers(3)), (9, SlimeTrait.flowers(6))] as [(Int, SlimeTrait?)] {
            var s = AppState()
            let h = habit("a")
            // 隔一天做一次：第一節不算回來，後面每一節都算
            s.records = done("a", (0...returns).map { h.planted.adding($0 * 2) })
            graduate(&s, h, dug: T.adding(-1))
            let own = s.slimeProfile("a", today: T)?.own ?? []
            XCTAssertEqual(own.first { $0.gene == .flower }, trait, "回來 \(returns) 次")
        }
        XCTAssertEqual(SlimeTrait.flowers(3).label, "花紋 3 朵")
        XCTAssertEqual(SlimeTrait.flowers(3).why, "回來過 3 次")
        XCTAssertEqual(SlimeTrait.flowers(6).why, "回來過 6 次以上")
    }

    func testSpeedBoundary() {
        for (days, trait) in [(SlimeRule.quickDays, SlimeTrait.quick), (SlimeRule.quickDays + 1, SlimeTrait.steady)] {
            var s = AppState()
            graduate(&s, habit("a", planted: T.adding(-(days - 1))), dug: T)
            let p = s.slimeProfile("a", today: T.adding(30))
            XCTAssertEqual(p?.days, days, "挖出來之後天數不再長")
            XCTAssertEqual(p?.own.last, trait)
        }
        XCTAssertEqual(SlimeTrait.quick.why(days: 56), "56 天就養成")
        XCTAssertEqual(SlimeTrait.steady.why(days: 120), "養了 120 天")
    }

    // MARK: 養的時候長出來（2026-12-26）

    /// 剛好那一次才出卡；前一次、後一次、沒做的那天都沒有
    func testSproutOnTheExactDay() {
        let expected: [(Int, SlimeTrait?)] = [(1, nil), (6, nil), (7, .night), (8, nil), (20, nil), (21, .road), (22, nil)]
        for (n, trait) in expected {
            var s = AppState()
            let h = habit("a", trigger: "搭捷運回家睡覺前", planted: T.adding(-(n - 1)))
            s.habit = h
            s.records = done("a", (0..<n).map { h.planted.adding($0) })
            XCTAssertEqual(s.slimeSprout("a", today: T), trait, "第 \(n) 次")
            XCTAssertNil(s.slimeSprout("a", today: T.adding(1)), "還沒做就沒有")
        }
        XCTAssertNil(AppState().slimeSprout("沒有這個", today: T))
    }

    /// 中斷再回來：當天就多一朵，滿 6 朵不再講
    func testFlowerOnTheDayYouComeBack() {
        for returns in 1...8 {
            var s = AppState()
            // 每次回來都隔一天；前面不連著做，才不會剛好碰到第 7 次
            let h = habit("a", planted: T.adding(-returns * 2))
            s.habit = h
            s.records = done("a", (0...returns).map { h.planted.adding($0 * 2) })
            let p = s.slimeProfile("a", today: T)
            let shown = min(SlimeRule.maxFlowers, returns)
            XCTAssertEqual(p?.own.first { $0.gene == .flower }, .flowers(shown))
            // 第 7 次剛好也是回來：先講時段
            let card: SlimeTrait? = returns == 6 ? .day : (returns > 6 ? nil : .flowers(returns))
            XCTAssertEqual(s.slimeSprout("a", today: T), card, "回來第 \(returns) 次")
        }
    }

    /// 繼承了時段：養的時候一直是繼承的，不出卡；花紋兩邊加起來，畢業也不變少
    func testInheritedStaysWhileRaising() {
        var s = AppState()
        let a = habit("a", trigger: "上床前", planted: T.adding(-200), name: "早睡")
        s.records = done("a", [0, 2, 4].map { a.planted.adding($0) })
        graduate(&s, a, dug: T.adding(-100))
        let b = habit("b", trigger: "咖啡端上桌", planted: T.adding(-6))
        s.habit = b
        s.records += done("b", (0..<7).map { b.planted.adding($0) })
        s.slimes = [SlimeBirth(habit: "a", kind: .buding), SlimeBirth(habit: "b", kind: .taro, inherit: GeneRef(habit: "a", gene: .time))]
        XCTAssertEqual(s.slimeProfile("b", today: T)?.look.traits, [.night])
        XCTAssertNil(s.slimeSprout("b", today: T))

        s.slimes[1].inherit = GeneRef(habit: "a", gene: .flower)
        XCTAssertEqual(s.slimeProfile("b", today: T)?.look.traits, [.morning, .flowers(2)])
        // 停一天再回來：2 朵加 1 朵
        let back = T.adding(2)
        s.records += done("b", [back])
        XCTAssertEqual(s.slimeSprout("b", today: back), .flowers(1))
        XCTAssertEqual(s.slimeProfile("b", today: back)?.look.traits, [.morning, .flowers(3)])
        XCTAssertEqual(s.slimeProfile("b", today: back)?.inherited, [SlimeInherited(trait: .flowers(2), from: "早睡")])
        s.habit = nil
        graduate(&s, b, dug: back)
        XCTAssertTrue(s.slimeProfile("b", today: back)?.look.traits.contains(.flowers(3)) ?? false, "畢業不會變少")
        XCTAssertNil(s.slimeSprout("b", today: back), "畢業了不出卡")
    }

    // MARK: 繼承

    func testPlantTakesNextGeneAndClearsIt() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前", name: "閱讀")
        let first = try XCTUnwrap(s.state.habit?.id)
        XCTAssertNil(birth(s.state, first)?.inherit, "沒有畢業的，第一隻不帶")
        XCTAssertNil(s.state.nextInherit(today: s.today))
        s.dig()
        XCTAssertEqual(s.state.nextInherit(today: s.today), GeneRef(habit: first, gene: .time), "沒選過用第一個")
        s.chooseNextGene(GeneRef(habit: first, gene: .place))
        XCTAssertEqual(s.state.nextInherit(today: s.today)?.gene, .place, "選過的優先")
        s.plantNext()
        s.plant(floor: "打開檔案寫一句", trigger: "坐到書桌前")
        let second = try XCTUnwrap(s.state.habit?.id)
        XCTAssertEqual(birth(s.state, second)?.inherit, GeneRef(habit: first, gene: .place))
        XCTAssertNil(s.state.nextGene, "種下去就清掉")
        let p = try XCTUnwrap(s.state.slimeProfile(second, today: s.today))
        XCTAssertEqual(p.look.stage, .egg)
        XCTAssertEqual(p.generation, 2)
        XCTAssertEqual(p.inherited, [SlimeInherited(trait: .home, from: "閱讀")])
        XCTAssertEqual(p.look.traits, [.home])
    }

    func testChosenGeneThatIsGoneFallsBack() {
        var s = AppState()
        graduate(&s, habit("a"), dug: T.adding(-20))
        graduate(&s, habit("b"), dug: T.adding(-2))
        s.nextGene = GeneRef(habit: "沒有這個", gene: .time)
        XCTAssertEqual(s.nextInherit(today: T), GeneRef(habit: "b", gene: .time), "用最近畢業那隻")
        s.nextGene = GeneRef(habit: "a", gene: .flower)
        XCTAssertEqual(s.nextInherit(today: T)?.habit, "b", "沒有花紋可以給")
        s.nextGene = GeneRef(habit: "a", gene: .speed)
        XCTAssertEqual(s.nextInherit(today: T), GeneRef(habit: "a", gene: .speed))
    }

    /// 一路都不挑：每一代多帶一種，不會永遠只傳時段
    func testAutomaticInheritanceAddsUp() {
        var s = AppState()
        graduate(&s, habit("a", trigger: "上床前", planted: T.adding(-300), name: "甲"), dug: T.adding(-200))
        graduate(&s, habit("b", trigger: "坐上捷運", planted: T.adding(-199), name: "乙"), dug: T.adding(-150))
        s.slimes = [
            SlimeBirth(habit: "a", kind: .honey),
            SlimeBirth(habit: "b", kind: .mint, inherit: GeneRef(habit: "a", gene: .time)),
        ]
        let next = s.nextInherit(today: T)
        XCTAssertEqual(next?.habit, "b")
        XCTAssertNotNil(next)
        XCTAssertNotEqual(next?.gene, .time, "時段是繼承來的，換一種給")
    }

    /// 選過的基因，後來有同標籤的新畢業生，清單上還是選過的那一個
    func testChosenGeneStaysOnTheList() {
        var s = AppState()
        graduate(&s, habit("a", trigger: "上床前"), dug: T.adding(-20))
        graduate(&s, habit("b", trigger: "上床前"), dug: T.adding(-2))
        let chosen = GeneRef(habit: "a", gene: .time)
        s.nextGene = chosen
        let list = s.inheritable(today: T)
        XCTAssertTrue(list.contains { $0.ref == chosen })
        XCTAssertEqual(list.filter { $0.trait == .night }.count, 1, "同一個標籤還是只有一個")
        XCTAssertEqual(s.nextInherit(today: T), chosen)
    }

    func testOwnGeneCoversInheritedOfSameKind() {
        var s = AppState()
        graduate(&s, habit("a", trigger: "上床前", name: "早睡"), dug: T.adding(-30))
        s.habit = habit("b", trigger: "咖啡端上桌", planted: T.adding(-29))
        s.slimes = [SlimeBirth(habit: "a", kind: .buding), SlimeBirth(habit: "b", kind: .taro, inherit: GeneRef(habit: "a", gene: .time))]
        XCTAssertEqual(s.slimeProfile("b", today: T)?.look.traits, [.night], "還沒畢業，帶著繼承的")
        let b = s.habit!
        s.habit = nil
        graduate(&s, b, dug: T)
        let p = s.slimeProfile("b", today: T)
        XCTAssertEqual(p?.inherited, [])
        XCTAssertEqual(p?.look.traits.filter { $0.gene == .time }, [.morning])
        XCTAssertEqual(p?.generation, 2, "蓋過了還是第 2 代")
    }

    func testThreeGenerationsUp() {
        var s = AppState()
        graduate(&s, habit("a", trigger: "上床前", planted: T.adding(-300), name: "甲"), dug: T.adding(-200))
        graduate(&s, habit("b", trigger: "坐上捷運", planted: T.adding(-199), name: "乙"), dug: T.adding(-150))
        graduate(&s, habit("c", trigger: "咖啡端上桌", planted: T.adding(-149), name: "丙"), dug: T.adding(-100))
        s.habit = habit("d", planted: T.adding(-99))
        s.slimes = [
            SlimeBirth(habit: "a", kind: .honey),
            SlimeBirth(habit: "b", kind: .mint, inherit: GeneRef(habit: "a", gene: .time)),
            SlimeBirth(habit: "c", kind: .taro, inherit: GeneRef(habit: "b", gene: .place)),
            SlimeBirth(habit: "d", kind: .peach, inherit: GeneRef(habit: "c", gene: .speed)),
        ]
        let p = s.slimeProfile("d", today: T)
        XCTAssertEqual(p?.generation, 4)
        XCTAssertEqual(p?.inherited, [
            SlimeInherited(trait: .quick, from: "丙"),
            SlimeInherited(trait: .road, from: "乙"),
            SlimeInherited(trait: .night, from: "甲"),
        ])
        // 同一種只留最近的
        s.slimes[3].inherit = GeneRef(habit: "c", gene: .time)
        XCTAssertEqual(s.slimeProfile("d", today: T)?.inherited, [
            SlimeInherited(trait: .morning, from: "丙"),
            SlimeInherited(trait: .road, from: "乙"),
        ])
    }

    func testLoopsAndMissingSourcesAreQuiet() {
        var s = AppState()
        graduate(&s, habit("a"), dug: T.adding(-20))
        graduate(&s, habit("b"), dug: T.adding(-10))
        s.habit = habit("c")
        s.slimes = [
            SlimeBirth(habit: "a", kind: .honey, inherit: GeneRef(habit: "b", gene: .time)),
            SlimeBirth(habit: "b", kind: .mint, inherit: GeneRef(habit: "a", gene: .time)),
            SlimeBirth(habit: "c", kind: .taro, inherit: GeneRef(habit: "c", gene: .time)),
        ]
        XCTAssertEqual(s.slimeProfile("a", today: T)?.generation, 2)
        XCTAssertEqual(s.slimeProfile("c", today: T)?.generation, 1, "指到自己")
        s.slimes[2].inherit = GeneRef(habit: "刪掉了", gene: .time)
        XCTAssertEqual(s.slimeProfile("c", today: T)?.generation, 1)
        XCTAssertEqual(s.slimeProfile("c", today: T)?.inherited, [])
        XCTAssertEqual(s.slimeFamily(today: T).count, 3)
    }

    func testInheritableKeepsTheLatestOfEachLabel() {
        var s = AppState()
        graduate(&s, habit("a", trigger: "上床前", planted: T.adding(-200), name: "舊"), dug: T.adding(-20))
        graduate(&s, habit("b", trigger: "午餐吃完", planted: T.adding(-199), name: "新"), dug: T.adding(-2))
        s.basket.append(Potato(floor: "舊地瓜", trigger: "刷完牙", nodes: 70, ret: 3, days: 80,
                               planted: T.adding(-400), dug: T.adding(-1)))
        let list = s.inheritable(today: T)
        XCTAssertEqual(list.map(\.trait), [.day, .home, .steady, .night], "沒有習慣編號的舊地瓜跳過")
        XCTAssertEqual(list.map(\.from), ["新", "新", "新", "舊"])
        XCTAssertEqual(Set(list.map(\.id)).count, 4)
    }

    // MARK: 派角色

    func testKindFollowsCategory() {
        let cases: [(String, SlimeKind)] = [
            ("打開檔案寫一句", .taro), ("讀一頁書", .diedou), ("換上球鞋出門", .mint), ("坐上蒲團按計時器", .xiancao),
            ("背一個單字", .qishui), ("掃地", .peach), ("喝一杯水", .buding), ("摸摸貓", .honey),
        ]
        for (floor, kind) in cases { XCTAssertEqual(SlimeRule.kind(for: habit("a", floor: floor)), kind, floor) }
    }

    func testTenKindsThenBackToCategory() {
        var s = AppState()
        s.others = (0..<11).map { habit("h\($0)", floor: "寫第 \($0) 句", planted: T.adding($0 - 60)) }
        XCTAssertTrue(s.ensureSlimes())
        XCTAssertEqual(s.slimes.map(\.habit), (0..<11).map { "h\($0)" }, "照種下去的先後")
        XCTAssertEqual(s.slimes.map(\.kind), [.taro, .honey, .mint, .peach, .xiancao, .diedou, .qishui, .buding, .tangyuan, .zhennai, .taro])
        let first = s
        XCTAssertFalse(s.ensureSlimes())
        XCTAssertEqual(s, first, "跑兩次一樣")
    }

    func testRenameKeepsKindAndReplantReusesIt() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.updateHabit { $0.name = "跑步" }
        let id = try XCTUnwrap(s.state.habit?.id)
        s.state.ensureSlimes()
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.look.kind, .diedou)
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.title, "跑步")
        s.shelveHabit()
        s.plant(floor: "讀完一個小節", trigger: "上床前")
        XCTAssertEqual(s.state.slimes.last?.kind, .honey, "青金石用過了")
        s.plant(floor: "讀一頁書", trigger: "上床前")
        XCTAssertEqual(s.state.slimes.last?.kind, .diedou, "同一句種回來，沿用原來那隻")
        XCTAssertEqual(s.state.slimes.count, 3)
    }

    // MARK: 畢業、家譜

    func testDigGraduatesRightAway() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.logToday()
        let id = try XCTUnwrap(s.state.habit?.id)
        s.dig()
        XCTAssertNotNil(s.state.justDug)
        let p = try XCTUnwrap(s.state.slimeProfile(id, today: s.today))
        XCTAssertEqual(p.look.stage, .graduate)
        XCTAssertEqual(p.nodes, 1)
        XCTAssertNil(p.nodesToNext)
        XCTAssertEqual(p.days, s.state.justDug?.days)
        XCTAssertEqual(p.own, [.night, .home, .quick])
        XCTAssertEqual(s.state.slimeFamily(today: s.today).map(\.id), [id], "不會列兩次")
        s.plantNext()
        XCTAssertNil(s.state.habit)
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today), p, "換走之後一樣")
        s.advance(days: 30)
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today), p, "過一個月也一樣")
    }

    func testFamilyOrderAndShelvedAreLeftOut() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let first = try XCTUnwrap(s.state.habit?.id)
        s.addingHabit = true
        s.plant(floor: "換上球鞋出門", trigger: "刷完牙")
        let second = try XCTUnwrap(s.state.habit?.id)
        XCTAssertEqual(s.state.slimeFamily(today: s.today).map(\.id), [first, second], "同一天種的也照先後")
        s.shelveHabit()
        XCTAssertEqual(s.state.slimeFamily(today: s.today).map(\.id), [first])
        XCTAssertNil(s.state.slimeProfile(second, today: s.today))
        s.undoShelve()
        XCTAssertEqual(s.state.slimeFamily(today: s.today).map(\.id), [first, second])
        XCTAssertEqual(s.state.slimes.count, 2)
    }

    func testSwitchOffKeepsTheSameData() {
        func run(_ on: Bool) -> AppState {
            let s = makeStore()
            s.updateSettings { $0.slimeOn = on }
            s.plant(floor: "讀一頁書", trigger: "上床前")
            s.logToday()
            s.dig()
            s.chooseNextGene(GeneRef(habit: s.state.slimes[0].habit, gene: .speed))
            s.plantNext()
            s.plant(floor: "打開檔案寫一句", trigger: "坐到書桌前")
            return s.state
        }
        let on = run(true)
        var off = run(false)
        XCTAssertFalse(off.settings.slimeOn)
        off.settings.slimeOn = true
        XCTAssertEqual(on, off, "開關不影響資料（2026-12-22 起畫面也不看它了）")
        XCTAssertEqual(off.slimes.count, 2)
    }
}
