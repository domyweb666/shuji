import XCTest
@testable import Shuji

// 2026-11-26 是星期四，2026-11-23 是星期一
private let T = DayKey("2026-11-26")!
private let Monday = DayKey("2026-11-23")!

/// 不無聊五樣的資料：名字、會的動作、牠講的話、你不在的時候（docs/史萊姆-不無聊五樣-規格.md）
@MainActor
final class SlimeFunTests: XCTestCase {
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

    private func habit(_ id: String, floor: String = "打開檔案寫一句", planted: DayKey = T.adding(-200)) -> Habit {
        Habit(floor: floor, trigger: "刷完牙", planted: planted, id: id)
    }

    private func done(_ id: String, _ days: [DayKey]) -> [DayRecord] {
        days.map { DayRecord(id: "rec-\(id)-\($0.string)", habit: id, kind: .done, day: $0, at: nil, tz: nil, source: .hold) }
    }

    /// 連續 n 天，最後一天是 end
    private func run(_ n: Int, endingAt end: DayKey) -> [DayKey] {
        (0..<n).map { end.adding($0 - (n - 1)) }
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

    // MARK: 名字

    func testRenameTrimsCapsAndClears() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        XCTAssertNil(birth(s.state, id)?.name)
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.name, "青金石", "沒取就是角色名")
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.kindName, "青金石")

        s.renameSlime(id, to: "  小芋頭 \n")
        XCTAssertEqual(birth(s.state, id)?.name, "小芋頭", "去頭尾空白")
        XCTAssertEqual(birth(s.state, id)?.asked, true, "取了就算問過")
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.name, "小芋頭")
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.kindName, "青金石", "角色名不變")
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.look.kind, .diedou)

        s.renameSlime(id, to: "一二三四五六七八九十")
        XCTAssertEqual(birth(s.state, id)?.name, "一二三四五六七八", "最長 8 個字")

        s.renameSlime(id, to: "   ")
        XCTAssertNil(birth(s.state, id)?.name, "空的就清掉")
        XCTAssertEqual(s.state.slimeProfile(id, today: s.today)?.name, "青金石", "回到角色名")

        s.renameSlime("沒有這個", to: "阿土")
        XCTAssertEqual(s.state.slimes.count, 1, "對不到的不動")
    }

    func testCleanNameAndDisplayName() {
        XCTAssertEqual(SlimeRule.cleanName(" 阿土 "), "阿土")
        XCTAssertNil(SlimeRule.cleanName(""))
        XCTAssertNil(SlimeRule.cleanName(" \n "))
        XCTAssertEqual(SlimeRule.cleanName("123456789"), "12345678")
        XCTAssertEqual(SlimeRule.maxNameLength, 8)
        XCTAssertEqual(SlimeRule.displayName(nil, kind: .taro), "紫水晶")
        XCTAssertEqual(SlimeRule.displayName("", kind: .taro), "紫水晶")
        XCTAssertEqual(SlimeRule.displayName("阿土", kind: .taro), "阿土")
    }

    func testNameSurvivesRoundTrip() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        s.renameSlime(id, to: "阿豆")
        let back: AppState = try decode(json(s.state))
        XCTAssertEqual(back.slimes, s.state.slimes)
        XCTAssertEqual(back.slimes.first?.name, "阿豆")
        XCTAssertEqual(back.slimes.first?.asked, true)
    }

    /// 舊存檔的 SlimeBirth 沒有 name、asked 兩欄
    func testOldBirthWithoutNameDecodes() throws {
        let data: Data = Data(#"{"habit":"a","kind":"taro"}"#.utf8)
        let b: SlimeBirth = try JSONDecoder().decode(SlimeBirth.self, from: data)
        XCTAssertEqual(b, SlimeBirth(habit: "a", kind: .taro))
        XCTAssertNil(b.name)
        XCTAssertNil(b.asked)

        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        var obj: [String: Any] = try json(s.state)
        obj["slimes"] = [["habit": id, "kind": "diedou"]] as [[String: Any]]
        let old: AppState = try decode(obj)
        XCTAssertEqual(old.slimes, [SlimeBirth(habit: id, kind: .diedou)], "那一筆沒有被丟掉")
        XCTAssertEqual(old.slimeProfile(id, today: T)?.name, "青金石")

        obj["slimes"] = [["habit": id, "kind": "diedou", "name": "阿豆", "asked": true]] as [[String: Any]]
        let named: AppState = try decode(obj)
        XCTAssertEqual(named.slimes.first?.name, "阿豆")
        XCTAssertEqual(named.slimes.first?.asked, true)
        XCTAssertEqual(named.slimeProfile(id, today: T)?.name, "阿豆")
    }

    // MARK: 取名字那張卡問不問

    func testAskNameOnceWhenHatched() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        XCTAssertFalse(s.state.slimeShouldAskName(id, today: s.today), "還是蛋")
        s.logToday()
        XCTAssertTrue(s.state.slimeShouldAskName(id, today: s.today), "第一顆，孵出來了")
        s.markSlimeAsked(id)
        XCTAssertFalse(s.state.slimeShouldAskName(id, today: s.today), "問過了")
        XCTAssertEqual(birth(s.state, id)?.asked, true)
        XCTAssertNil(birth(s.state, id)?.name, "沒取還是沒有名字")
    }

    func testNamingCountsAsAsked() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        s.logToday()
        s.renameSlime(id, to: "阿豆")
        XCTAssertFalse(s.state.slimeShouldAskName(id, today: s.today))
    }

    func testOldSavesAreNotAskedAgain() {
        var s = AppState()
        s.habit = habit("a")
        s.slimes = [SlimeBirth(habit: "a", kind: .taro)]
        XCTAssertFalse(s.slimeShouldAskName("a", today: T), "蛋")
        s.records = done("a", [T.adding(-1)])
        XCTAssertTrue(s.slimeShouldAskName("a", today: T), "只吃過 1 顆、還沒問過，隔天打開也問")
        s.records = done("a", [T.adding(-1), T])
        XCTAssertFalse(s.slimeShouldAskName("a", today: T), "吃超過 1 顆的不補問")

        s.records = done("a", [T])
        s.slimes = []
        XCTAssertFalse(s.slimeShouldAskName("a", today: T), "還沒派到的不問")
        XCTAssertFalse(s.slimeShouldAskName("沒有這個", today: T))

        // 畢業的不問
        var g = AppState()
        let h: Habit = habit("b")
        g.records = done("b", [T.adding(-3)])
        g.slimes = [SlimeBirth(habit: "b", kind: .taro)]
        graduate(&g, h, dug: T.adding(-1))
        XCTAssertFalse(g.slimeShouldAskName("b", today: T))
    }

    // MARK: 會的動作

    func testMoveThresholds() {
        XCTAssertEqual(SlimeMove.allCases.map(\.at), [5, 10, 15, 25, 30, 35, 40])
        XCTAssertEqual(SlimeMove.allCases.map(\.label), ["吐泡泡", "變扁", "打滾", "彈高", "轉圈", "裝睡", "頂東西"])

        XCTAssertEqual(SlimeRule.moves(nodes: 0), [])
        XCTAssertEqual(SlimeRule.moves(nodes: 4), [])
        XCTAssertEqual(SlimeRule.moves(nodes: 5), [.bubble])
        XCTAssertEqual(SlimeRule.moves(nodes: 24), [.bubble, .flat, .roll])
        XCTAssertEqual(SlimeRule.moves(nodes: 25), [.bubble, .flat, .roll, .hop])
        XCTAssertEqual(SlimeRule.moves(nodes: 40), SlimeMove.allCases)
        XCTAssertEqual(SlimeRule.moves(nodes: 200), SlimeMove.allCases)

        XCTAssertEqual(SlimeRule.learned(at: 5), .bubble)
        XCTAssertEqual(SlimeRule.learned(at: 15), .roll)
        XCTAssertEqual(SlimeRule.learned(at: 40), .carry)
        for n in [0, 1, 4, 6, 20, 21, 45, 50] {
            XCTAssertNil(SlimeRule.learned(at: n), "第 \(n) 顆不學動作")
        }

        let first = SlimeRule.nextMove(nodes: 0)
        XCTAssertEqual(first?.move, .bubble)
        XCTAssertEqual(first?.left, 5)
        let afterFirst = SlimeRule.nextMove(nodes: 5)
        XCTAssertEqual(afterFirst?.move, .flat)
        XCTAssertEqual(afterFirst?.left, 5)
        let overGrow = SlimeRule.nextMove(nodes: 16)
        XCTAssertEqual(overGrow?.move, .hop, "20 是長大，不是動作")
        XCTAssertEqual(overGrow?.left, 9)
        let last = SlimeRule.nextMove(nodes: 39)
        XCTAssertEqual(last?.move, .carry)
        XCTAssertEqual(last?.left, 1)
        XCTAssertNil(SlimeRule.nextMove(nodes: 40), "七個都會了")
    }

    func testProfileCarriesMoves() {
        var s = AppState()
        let h: Habit = habit("a")
        s.habit = h
        XCTAssertEqual(s.slimeProfile("a", today: T)?.moves, [])
        s.records = done("a", run(15, endingAt: T))
        XCTAssertEqual(s.slimeProfile("a", today: T)?.moves, [.bubble, .flat, .roll])
        XCTAssertEqual(s.slimeProfile("a", today: T)?.name, "紫水晶", "還沒派到也有角色名")
        XCTAssertEqual(s.slimeProfile("a", today: T)?.kindName, "紫水晶")
    }

    // MARK: 情境

    func testSituationPriority() {
        XCTAssertEqual(Monday.weekday, 1)
        XCTAssertEqual(T.weekday, 4)

        XCTAssertEqual(SlimeRule.situation(doneDays: [], today: T), .plain, "蛋")
        XCTAssertEqual(SlimeRule.situation(doneDays: [], today: Monday), .plain, "蛋不看星期幾")

        // hatched 最優先
        XCTAssertEqual(SlimeRule.situation(doneDays: [T], today: T), .hatched)
        XCTAssertEqual(SlimeRule.situation(doneDays: [Monday], today: Monday), .hatched, "蓋過星期一")
        XCTAssertEqual(SlimeRule.situation(doneDays: [T.adding(-1)], today: T), .plain, "昨天孵的，今天還沒餵")

        // learned 蓋過 back、nearGrow、monday
        XCTAssertEqual(SlimeRule.situation(doneDays: run(5, endingAt: T), today: T), .learned)
        XCTAssertEqual(SlimeRule.situation(doneDays: run(4, endingAt: T.adding(-5)) + [T], today: T), .learned, "蓋過 back")
        XCTAssertEqual(SlimeRule.situation(doneDays: run(5, endingAt: Monday), today: Monday), .learned, "蓋過星期一")
        XCTAssertEqual(SlimeRule.situation(doneDays: run(5, endingAt: T.adding(-1)), today: T), .plain, "今天還沒餵不算剛學會")

        // back：今天這一顆之前的上一顆在兩天前或更早
        XCTAssertEqual(SlimeRule.situation(doneDays: [T.adding(-5), T.adding(-2), T], today: T), .back)
        XCTAssertEqual(SlimeRule.situation(doneDays: [T.adding(-5), T.adding(-1), T], today: T), .plain, "昨天有餵")
        XCTAssertEqual(SlimeRule.situation(doneDays: run(17, endingAt: T.adding(-2)) + [T], today: T), .back, "蓋過 nearGrow")
        XCTAssertEqual(SlimeRule.situation(doneDays: [Monday.adding(-4), Monday.adding(-3), Monday], today: Monday), .back,
                       "蓋過星期一")

        // nearGrow：再 3 顆內長大
        XCTAssertEqual(SlimeRule.situation(doneDays: run(17, endingAt: T), today: T), .plain, "還差 4 顆")
        XCTAssertEqual(SlimeRule.situation(doneDays: run(18, endingAt: T), today: T), .nearGrow)
        XCTAssertEqual(SlimeRule.situation(doneDays: run(20, endingAt: T), today: T), .nearGrow)
        XCTAssertEqual(SlimeRule.situation(doneDays: run(21, endingAt: T), today: T), .plain, "剛長大")
        XCTAssertEqual(SlimeRule.situation(doneDays: run(42, endingAt: T), today: T), .nearGrow)
        XCTAssertEqual(SlimeRule.situation(doneDays: run(44, endingAt: Monday), today: Monday), .nearGrow, "蓋過星期一")
        XCTAssertEqual(SlimeRule.situation(doneDays: run(45, endingAt: T), today: T), .plain, "成體不會再長")

        // monday、plain
        XCTAssertEqual(SlimeRule.situation(doneDays: run(2, endingAt: Monday), today: Monday), .monday)
        XCTAssertEqual(SlimeRule.situation(doneDays: run(2, endingAt: T), today: T), .plain)
    }

    func testSituationAndLineFromState() {
        var s = AppState()
        s.habit = habit("a")
        XCTAssertEqual(s.slimeSituation("a", today: T), .plain)
        XCTAssertNil(s.slimeLine("a", today: T), "蛋沒有話")
        XCTAssertEqual(s.slimeSituation("沒有這個", today: T), .plain)
        XCTAssertNil(s.slimeLine("沒有這個", today: T))

        s.records = done("a", [T])
        XCTAssertEqual(s.slimeSituation("a", today: T), .hatched)
        XCTAssertTrue(SlimeLines.shared(.hatched).contains(s.slimeLine("a", today: T) ?? ""))

        s.records = done("a", [T.adding(-1)])
        XCTAssertNil(s.slimeLine("a", today: T), "今天還沒餵")

        s.records = done("a", [T.adding(-4), T])
        XCTAssertEqual(s.slimeSituation("a", today: T), .back)
        XCTAssertTrue(SlimeLines.shared(.back).contains(s.slimeLine("a", today: T) ?? ""))

        // 別的習慣的紀錄不算
        s.others = [habit("b", floor: "讀一頁書")]
        XCTAssertEqual(s.slimeSituation("b", today: T), .plain)
        XCTAssertNil(s.slimeLine("b", today: T))
    }

    // MARK: 選哪一句

    func testSeedIsStable() {
        // (7 * 31 + 97) % 1_000_003 = 314，加 2026-11-26 的日數 20783
        XCTAssertEqual(T.dayNumber, 20783)
        XCTAssertEqual(SlimeRule.seed("a", day: T), 21097)
        XCTAssertEqual(SlimeRule.seed("a", day: T.adding(1)), 21098)
        XCTAssertNotEqual(SlimeRule.seed("a", day: T), SlimeRule.seed("hab-1", day: T))
        XCTAssertGreaterThanOrEqual(SlimeRule.scramble(-5), 0)
        XCTAssertEqual(SlimeRule.scramble(21097), SlimeRule.scramble(21097))
    }

    func testSameDaySameLine() {
        var s = AppState()
        s.habit = habit("a")
        s.records = done("a", run(2, endingAt: T))
        let first: String? = s.slimeLine("a", today: T)
        XCTAssertNotNil(first)
        XCTAssertEqual(s.slimeLine("a", today: T), first, "同一天打開幾次都是同一句")
        XCTAssertEqual(first, SlimeRule.line(kind: .taro, situation: .plain, seed: SlimeRule.seed("a", day: T)))

        // 派過的那隻講牠自己的
        s.slimes = [SlimeBirth(habit: "a", kind: .zhennai)]
        let pool: [String] = SlimeLines.own(.zhennai) + SlimeLines.shared(.plain)
        XCTAssertTrue(pool.contains(s.slimeLine("a", today: T) ?? ""))
        XCTAssertEqual(s.slimeLine("a", today: T),
                       SlimeRule.line(kind: .zhennai, situation: .plain, seed: SlimeRule.seed("a", day: T)))
    }

    func testLinePools() {
        for kind in SlimeKind.allCases {
            // plain：牠自己的和共用的都會輪到
            let own: [String] = SlimeLines.own(kind)
            let common: [String] = SlimeLines.shared(.plain)
            let span: Int = 2 * max(own.count, common.count)
            let plain: Set<String> = Set((0..<span).map { SlimeRule.line(kind: kind, situation: .plain, seed: $0) })
            XCTAssertEqual(plain, Set(own + common), "\(kind.name) 的平常句")
            XCTAssertTrue(own.contains(SlimeRule.line(kind: kind, situation: .plain, seed: 0)))
            XCTAssertTrue(common.contains(SlimeRule.line(kind: kind, situation: .plain, seed: 1)), "隔一天換一邊")

            // 其他情境只用共用的
            for situation in SlimeSituation.allCases where situation != .plain {
                let pool: [String] = SlimeLines.shared(situation)
                let got: Set<String> = Set((0..<pool.count).map { SlimeRule.line(kind: kind, situation: situation, seed: $0) })
                XCTAssertEqual(got, Set(pool), "\(kind.name) \(situation.rawValue)")
            }
        }
        // 負的 seed 也挑得出來
        for seed in [-1, -2, -7, -100] {
            XCTAssertFalse(SlimeRule.line(kind: .honey, situation: .plain, seed: seed).isEmpty)
            XCTAssertFalse(SlimeRule.line(kind: .honey, situation: .monday, seed: seed).isEmpty)
        }
    }

    /// 每一句不超過 14 個字、沒有重複、每種情境與每一隻句數夠
    func testLinesAreShortUniqueAndEnough() {
        XCTAssertEqual(SlimeLines.maxLength, 14)
        let all: [String] = SlimeLines.all
        for text in all {
            XCTAssertLessThanOrEqual(text.count, SlimeLines.maxLength, text)
            XCTAssertFalse(text.isEmpty)
            XCTAssertFalse(text.contains("\\("), "不用插值：\(text)")
            for word in ["堅持", "加油", "習慣", "餓"] {
                XCTAssertFalse(text.contains(word), "\(text) 有「\(word)」")
            }
        }
        XCTAssertEqual(Set(all).count, all.count, "沒有重複的句子")

        for situation in SlimeSituation.allCases {
            let need: Int = situation == .plain ? 12 : 6
            XCTAssertGreaterThanOrEqual(SlimeLines.shared(situation).count, need, situation.rawValue)
        }
        XCTAssertEqual(SlimeKind.allCases.count, 10)
        for kind in SlimeKind.allCases {
            XCTAssertGreaterThanOrEqual(SlimeLines.own(kind).count, 6, kind.name)
        }
        let counted: Int = SlimeSituation.allCases.map { SlimeLines.shared($0).count }.reduce(0, +)
            + SlimeKind.allCases.map { SlimeLines.own($0).count }.reduce(0, +)
        XCTAssertEqual(all.count, counted)
    }

    // MARK: 你不在的時候

    func testTraceLines() {
        XCTAssertEqual(SlimeTrace.allCases, [.hole, .pebble, .mud, .leaf])
        XCTAssertEqual(SlimeTrace.hole.line, "你不在的時候，牠搬了兩本書來。")
        XCTAssertEqual(SlimeTrace.pebble.line, "你不在的時候，牠撿到一顆石頭。")
        XCTAssertEqual(SlimeTrace.mud.line, "你不在的時候，牠去花盆裡滾過。")
        XCTAssertEqual(SlimeTrace.leaf.line, "不知道哪來的葉子，牠頂了一整天。")
    }

    func testTraceThreeCases() {
        // 蛋、今天餵了：沒有
        for seed in 0..<40 {
            XCTAssertNil(SlimeRule.trace(doneDays: [], today: T, seed: seed), "蛋")
            XCTAssertNil(SlimeRule.trace(doneDays: [T.adding(-3), T], today: T, seed: seed), "今天餵了")
        }

        // 上一次是兩天前或更早：一定有，四種都會出現
        var kinds: Set<SlimeTrace> = []
        for d in 0..<400 {
            let today: DayKey = T.adding(d)
            let seed: Int = SlimeRule.seed("a", day: today)
            let two: SlimeTrace? = SlimeRule.trace(doneDays: [today.adding(-2)], today: today, seed: seed)
            XCTAssertNotNil(two, "兩天前")
            XCTAssertNotNil(SlimeRule.trace(doneDays: [today.adding(-9)], today: today, seed: seed), "更早")
            XCTAssertEqual(SlimeRule.trace(doneDays: [today.adding(-2)], today: today, seed: seed), two, "同一天同一種")
            if let two { kinds.insert(two) }
        }
        XCTAssertEqual(kinds, Set(SlimeTrace.allCases))

        // 上一次是昨天：四天裡大約一天有
        var hits: Int = 0
        for d in 0..<400 {
            let today: DayKey = T.adding(d)
            let seed: Int = SlimeRule.seed("a", day: today)
            if SlimeRule.trace(doneDays: [today.adding(-1)], today: today, seed: seed) != nil { hits += 1 }
        }
        XCTAssertGreaterThan(hits, 60, "400 天裡大約 100 天")
        XCTAssertLessThan(hits, 140, "400 天裡大約 100 天")
    }

    func testTraceFromState() {
        var s = AppState()
        s.habit = habit("a")
        XCTAssertNil(s.slimeTrace("a", today: T), "蛋")
        XCTAssertNil(s.slimeTrace("沒有這個", today: T))

        s.records = done("a", [T.adding(-3)])
        let trace: SlimeTrace? = s.slimeTrace("a", today: T)
        XCTAssertNotNil(trace)
        XCTAssertEqual(trace, SlimeRule.trace(doneDays: [T.adding(-3)], today: T, seed: SlimeRule.seed("a", day: T)))
        XCTAssertEqual(s.slimeTrace("a", today: T), trace, "不存，重算也一樣")

        s.records = done("a", [T.adding(-3), T])
        XCTAssertNil(s.slimeTrace("a", today: T), "餵完就沒了")

        // 畢業的沒有
        var g = AppState()
        let h: Habit = habit("b")
        g.records = done("b", [T.adding(-9)])
        graduate(&g, h, dug: T.adding(-5))
        XCTAssertNil(g.slimeTrace("b", today: T))
    }

    // MARK: 腳下那排的大點

    func testMoveDots() {
        XCTAssertEqual(SlimeRule.moveDots(nodes: 0), [], "蛋沒有格子")
        // 幼體那排 20 格：第 5、10、15 顆。第 20 顆是長大，不算
        XCTAssertEqual(SlimeRule.moveDots(nodes: 1), [4, 9, 14])
        XCTAssertEqual(SlimeRule.moveDots(nodes: 20), [4, 9, 14])
        // 少年那排 24 格，第 0 格是第 21 顆：第 25、30、35、40 顆
        XCTAssertEqual(SlimeRule.moveDots(nodes: 21), [4, 9, 14, 19])
        XCTAssertEqual(SlimeRule.moveDots(nodes: 44), [4, 9, 14, 19])
        XCTAssertEqual(SlimeRule.moveDots(nodes: 60), [4, 9, 14, 19], "成體照少年那排")
        // 大點對到的那一顆，真的是學會動作的那一顆
        for nodes in [3, 30] {
            let first: Int = nodes < SlimeRule.teenNodes ? SlimeRule.babyNodes : SlimeRule.teenNodes
            for i in SlimeRule.moveDots(nodes: nodes) {
                XCTAssertNotNil(SlimeRule.learned(at: first + i))
            }
        }
    }
}
