import Foundation

// 餵大牠第一段（docs/養成重新規劃-提案-2026-12-27.md 方向 A）：一條看得懂的成長線。
// 體型（SlimeRule 的 1／21／45）、學動作（SlimeMove.at）、長特徵（timeNodes、placeNodes）、拿穿戴（giftDays）
// 原本各算各的、畫面上都沒寫，這裡併成一張里程碑表，照做了幾天排。窗台的成長條與牠的卡都讀這一張，數字才會一樣。
// 全部是純函式，不存任何東西，也不改原本的門檻。第 45 天之後沒有天數的里程碑，改看草帽那 8 步（RoomRule.hatSteps）。
// 測試在 ShujiTests/GrowRuleTests.swift。

/// 里程碑上的一件事
enum GrowEvent: Equatable {
    /// 換體型：.baby 是孵出來，.teen、.adult 是長大
    case stage(SlimeStage)
    /// 拿到一件穿戴
    case gift
    /// 學會一個動作
    case move(SlimeMove)
    /// 身上長出一樣：時段的光（.time）、頭上的配件（.place）
    case trait(SlimeGene)

    /// 同一天有好幾件事的時候誰先講，小的先：長大、穿戴、動作、特徵
    var rank: Int {
        switch self {
        case .stage: return 0
        case .gift: return 1
        case .move: return 2
        case .trait: return 3
        }
    }

    /// 還沒到的時候接在「再 3 天」後面：「長大」「學會打滾」
    var ahead: String {
        switch self {
        case .stage(let stage): return stage == .baby ? "孵出來" : "長大"
        case .gift: return "拿到小禮物"
        case .move(let move): return "學會\(move.label)"
        case .trait: return "長出新東西"
        }
    }

    /// 今天剛到的時候講的：「今天長大了」
    var reached: String { "今天\(ahead)了" }
}

/// 一個里程碑：做到第幾天、那一天會發生哪些事（要先講的排前面）
struct GrowStep: Equatable, Identifiable {
    var at: Int
    var events: [GrowEvent]

    var id: Int { at }

    /// 這一天挑來講的那一件（最大的那件）
    var main: GrowEvent { events.first ?? .gift }

    /// 清單上的一列：「第 15 天　學會打滾」
    var row: String { "第 \(at) 天\(GrowRule.gap)\(main.ahead)" }

    /// 讀屏念的：「第 15 天，學會打滾」
    var spoken: String { "第 \(at) 天，\(main.ahead)" }
}

/// 成長條現在要畫成什麼樣
struct GrowStatus: Equatable {
    /// 條旁邊那一行：「再 3 天　學會打滾」「今天長大了」「快畢業了　5／8」
    var text: String
    /// 讀屏念的同一句
    var spoken: String
    /// 條長到哪，0 到 1：從上一個里程碑走到下一個；畢業那一段是草帽編了幾成
    var part: Double
    /// 離下一個里程碑還差幾天；今天剛到、已經在等畢業的是 nil
    var left: Int?
}

enum GrowRule {
    /// 做到第幾天拿到一件穿戴（另一包的穿戴解鎖也讀這個）
    static let giftDays: [Int] = [7, 21, 45]

    /// 字中間那個空格（全形）
    static let gap: String = "　"

    /// 里程碑表，照天數由小到大。同一天的事合成一個
    static let steps: [GrowStep] = GrowRule.makeSteps()

    private static func makeSteps() -> [GrowStep] {
        var table: [Int: [GrowEvent]] = [:]
        func add(_ day: Int, _ event: GrowEvent) {
            var list: [GrowEvent] = table[day] ?? []
            list.append(event)
            table[day] = list
        }
        add(SlimeRule.babyNodes, GrowEvent.stage(SlimeStage.baby))
        add(SlimeRule.teenNodes, GrowEvent.stage(SlimeStage.teen))
        add(SlimeRule.adultNodes, GrowEvent.stage(SlimeStage.adult))
        for move in SlimeMove.allCases { add(move.at, GrowEvent.move(move)) }
        add(SlimeRule.timeNodes, GrowEvent.trait(SlimeGene.time))
        add(SlimeRule.placeNodes, GrowEvent.trait(SlimeGene.place))
        for day in giftDays { add(day, GrowEvent.gift) }
        let days: [Int] = table.keys.sorted()
        return days.map { day in
            let events: [GrowEvent] = (table[day] ?? []).sorted { $0.rank < $1.rank }
            return GrowStep(at: day, events: events)
        }
    }

    /// 下一個里程碑；最後一個（第 45 天）也過了是 nil
    static func next(nodes: Int) -> GrowStep? {
        steps.first { $0.at > nodes }
    }

    /// 剛好做到這一天的那個里程碑；不是里程碑的那一天是 nil
    static func reached(at nodes: Int) -> GrowStep? {
        steps.first { $0.at == nodes }
    }

    /// 接下來的幾個里程碑，近的在前
    static func upcoming(nodes: Int, limit: Int = 3) -> [GrowStep] {
        Array(steps.filter { $0.at > nodes }.prefix(max(0, limit)))
    }

    /// 這一段走了幾成：從上一個里程碑（沒有就從 0）到下一個。沒有下一個是 1
    static func part(nodes: Int) -> Double {
        guard let step: GrowStep = GrowRule.next(nodes: nodes) else { return 1 }
        let from: Int = steps.last(where: { $0.at <= nodes })?.at ?? 0
        let span: Int = max(1, step.at - from)
        return min(1, max(0, Double(nodes - from) / Double(span)))
    }

    /// 「再 3 天　學會打滾」。牠的卡上「牠會的」最後那一籤也用這一句
    static func line(left: Int, _ event: GrowEvent) -> String {
        "再 \(max(0, left)) 天\(gap)\(event.ahead)"
    }

    /// 成長條。nodes：做了幾天；hat：草帽編了幾步（RoomRule.hatSteps，0…8）；
    /// fedToday：今天做了沒（今天剛好做到里程碑，那一整天條是滿的）
    static func status(nodes: Int, hat: Int, fedToday: Bool) -> GrowStatus {
        let n: Int = max(0, nodes)
        if fedToday, let step: GrowStep = reached(at: n) {
            return GrowStatus(text: step.main.reached, spoken: step.main.reached, part: 1, left: nil)
        }
        if let step: GrowStep = next(nodes: n) {
            let left: Int = step.at - n
            return GrowStatus(text: line(left: left, step.main), spoken: "再 \(left) 天，\(step.main.ahead)",
                              part: part(nodes: n), left: left)
        }
        return graduating(hat: hat)
    }

    /// 第 45 天之後：看草帽那 8 步
    static func graduating(hat: Int) -> GrowStatus {
        let full: Int = RoomRule.hatFull
        let done: Int = min(full, max(0, hat))
        let part: Double = Double(done) / Double(full)
        if done >= full {
            return GrowStatus(text: "可以畢業了", spoken: "可以畢業了", part: 1, left: nil)
        }
        let lead: String = done * 2 >= full ? "快畢業了" : "離畢業"
        return GrowStatus(text: "\(lead)\(gap)\(done)／\(full)", spoken: "\(lead)，\(full) 步走了 \(done) 步",
                          part: part, left: nil)
    }
}

extension AppState {
    /// 在養的那一隻現在的成長條。畢業的、收起來的、找不到的是 nil
    func growStatus(_ habitID: String, today t: DayKey) -> GrowStatus? {
        guard !basket.contains(where: { $0.habit == habitID }) else { return nil }
        guard growing.contains(where: { $0.id == habitID }) else { return nil }
        let v: AppState = viewing(habitID)
        guard v.habit?.id == habitID else { return nil }
        let l: Ledger = v.ledger(today: t)
        return GrowRule.status(nodes: l.doneDays.count, hat: RoomRule.hatSteps(v.signals(today: t)),
                               fedToday: l.doneDays.contains(t))
    }
}
