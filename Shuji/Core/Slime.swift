import Foundation

// 史萊姆：孵育加家譜（docs/史萊姆-規格.md）。一個習慣一隻，外觀全部從紀錄算出來，沒有隨機。
// 全部是純函式，today 由外面傳進來。設定裡的 slimeOn 只留著讀寫（舊備份要讀得進來），畫面和這裡都不看它。

// MARK: - 角色與基因

enum SlimeKind: String, Codable, CaseIterable {
    case honey, mint, taro, peach, xiancao, diedou, qishui, buding, tangyuan, zhennai

    var name: String {
        switch self {
        case .honey: return "琥珀"
        case .mint: return "翠玉"
        case .taro: return "紫水晶"
        case .peach: return "紅玉髓"
        case .xiancao: return "黑曜石"
        case .diedou: return "青金石"
        case .qishui: return "月光石"
        case .buding: return "砂岩"
        case .tangyuan: return "大理石"
        case .zhennai: return "花崗岩"
        }
    }
}

enum SlimeGene: String, Codable, CaseIterable {
    case time, flower, place, speed
}

enum SlimeTrait: Equatable, Codable {
    case morning, day, night
    /// 畫幾朵（最多 SlimeRule.maxFlowers）
    case flowers(Int)
    case home, road, work
    case quick, steady

    var gene: SlimeGene {
        switch self {
        case .morning, .day, .night: return .time
        case .flowers: return .flower
        case .home, .road, .work: return .place
        case .quick, .steady: return .speed
        }
    }

    var label: String {
        switch self {
        case .morning: return "晨光色"
        case .day: return "日光色"
        case .night: return "月光色"
        case .flowers(let n): return "花紋 \(n) 朵"
        case .home: return "小芽"
        case .road: return "小旗子"
        case .work: return "鉛筆"
        case .quick: return "跳得快"
        case .steady: return "慢慢彈"
        }
    }

    /// 怎麼來的。速度那兩個要天數才說得清楚，用 why(days:)
    var why: String { why(days: nil) }

    /// days：養了幾天（SlimeProfile.days）
    func why(days: Int?) -> String {
        switch self {
        case .morning: return "早上做的"
        case .day: return "白天做的"
        case .night: return "睡前做的"
        // 畫滿了，實際回來的次數可能更多
        case .flowers(let n): return n >= SlimeRule.maxFlowers ? "回來過 \(n) 次以上" : "回來過 \(n) 次"
        case .home: return "在家做的"
        case .road: return "在路上做的"
        case .work: return "在公司做的"
        case .quick: return days.map { "\($0) 天就養成" } ?? "很快就養成"
        case .steady: return days.map { "養了 \($0) 天" } ?? "慢慢養大的"
        }
    }
}

/// 哪個習慣的哪一種基因
struct GeneRef: Codable, Equatable {
    var habit: String
    var gene: SlimeGene
}

/// 種下去那一刻定下來的事，每個習慣一筆：派哪一隻、帶著誰的基因
struct SlimeBirth: Codable, Equatable {
    var habit: String
    var kind: SlimeKind
    var inherit: GeneRef? = nil
    /// 使用者取的名字（2026-12-22）。沒取、清掉都是 nil，畫面用角色名。舊存檔沒有這欄
    var name: String? = nil
    /// 取名字那張卡問過了沒。nil 當成還沒問；舊存檔沒有這欄
    var asked: Bool? = nil
    /// 牠身上戴的（完整版第 4 項，FullNine.swift）。沒換過裝是 nil；舊存檔沒有這欄
    var outfit: SlimeOutfit? = nil
}

/// 牠會的動作：吃到第幾顆學會。全部從 nodes 算，不存
enum SlimeMove: String, CaseIterable, Equatable {
    case bubble, flat, roll, hop, spin, nap, carry

    var label: String {
        switch self {
        case .bubble: return "吐泡泡"
        case .flat: return "變扁"
        case .roll: return "打滾"
        case .hop: return "彈高"
        case .spin: return "轉圈"
        case .nap: return "裝睡"
        case .carry: return "頂東西"
        }
    }

    /// 吃到第幾顆學會。20 與 45 是長大，不排動作
    var at: Int {
        switch self {
        case .bubble: return 5
        case .flat: return 10
        case .roll: return 15
        case .hop: return 25
        case .spin: return 30
        case .nap: return 35
        case .carry: return 40
        }
    }
}

// MARK: - 畫面要的樣子

enum SlimeStage: Int, Comparable, CaseIterable {
    case egg, baby, teen, adult, graduate

    var label: String {
        switch self {
        case .egg: return "還是一顆蛋"
        case .baby: return "幼體"
        case .teen: return "少年"
        case .adult: return "成體"
        case .graduate: return "畢業了"
        }
    }

    static func < (l: SlimeStage, r: SlimeStage) -> Bool { l.rawValue < r.rawValue }
}

struct SlimeLook: Equatable {
    var kind: SlimeKind
    var stage: SlimeStage
    /// 0 到 1，越自動顏色越飽
    var ease: Double
    var traits: [SlimeTrait]
    /// 牠身上戴的（完整版第 4 項）。存檔裡有什麼就帶什麼，畫不畫由畫的地方看 worn(full:)（Wardrobe.swift）
    var outfit: SlimeOutfit? = nil
    /// 玩到的穿戴（id，WearRule.swift）：沒買完整版也畫這幾件。整個存檔共用，從紀錄現算
    var gifts: Set<String> = []
}

/// 繼承來的一個特徵。from 是給它的那個習慣的名字
struct SlimeInherited: Equatable {
    var trait: SlimeTrait
    var from: String
}

struct SlimeProfile: Identifiable, Equatable {
    /// 習慣編號
    var id: String
    var title: String
    /// 第幾代，從 1 開始
    var generation: Int
    var look: SlimeLook
    /// 記了幾節
    var nodes: Int
    /// 到下一個體型還差幾節；成體和畢業的是 nil
    var nodesToNext: Int?
    /// 開始四問平均最高的那次；沒問過是 nil
    var score: Double?
    /// 自己的基因。養的時候一樣一樣長出來（SlimeRule.timeNodes、placeNodes，花紋是回來一次一朵），
    /// 四樣到齊要等畢業：速度要養完才知道
    var own: [SlimeTrait]
    /// 繼承來的，近的排前面；畢業後被自己的蓋過的不列
    var inherited: [SlimeInherited]
    /// 養了幾天（跟地瓜上寫的同一個算法），畢業才有。給 SlimeTrait.why(days:)
    var days: Int? = nil
    /// 重新種回來的那隻：小籤「二次發芽」（SlimeFarm.swift）
    var second: Bool = false
    /// 畫面上叫牠什麼：取過就是取的名字，沒取就是角色名（紫水晶）
    var name: String
    /// 角色名，給「紫水晶・讀一頁書」那行用
    var kindName: String
    /// 已經會的動作，照學會的先後
    var moves: [SlimeMove]
}

/// 下一顆蛋可以繼承的一個
struct SlimeHeirloom: Identifiable, Equatable {
    var ref: GeneRef
    var trait: SlimeTrait
    var from: String
    var id: String { "\(ref.habit)/\(ref.gene.rawValue)" }
}

// MARK: - 規則

/// 所有數值集中在這裡。怎麼選的看 docs/史萊姆-數值模擬.md
enum SlimeRule {
    static let babyNodes = 1
    static let teenNodes = 21
    static let adultNodes = 45
    /// 開始四問平均：這裡以下是 0、ComebackRule.easeMin 以上是 1
    static let easeLow = 1.0
    static let easeHigh = ComebackRule.easeMin
    static let maxFlowers = 6
    /// 做到第幾次身上染上時段的光、頭上長出地點的配件（2026-12-26 特徵在養的時候就長出來）。
    /// 跟學動作的 5、10、15、25… 錯開；配件跟著長成少年一起來
    static let timeNodes = 7
    static let placeNodes = teenNodes
    /// 養了幾天以內算跳得快
    static let quickDays = 70

    static func stage(nodes: Int) -> SlimeStage {
        if nodes >= adultNodes { return .adult }
        if nodes >= teenNodes { return .teen }
        return nodes >= babyNodes ? .baby : .egg
    }

    static func nodesToNext(nodes: Int) -> Int? {
        [babyNodes, teenNodes, adultNodes].first { nodes < $0 }.map { $0 - nodes }
    }

    /// 今天頁牠腳下那排格子：這個體型一共幾格、亮幾格（在這個體型裡餵了幾次）。
    /// 幼體是第 1 到 20 次、少年是第 21 到 44 次；成體一排全亮，格數跟少年一樣；蛋沒有格子
    static func growthDots(nodes: Int) -> (filled: Int, total: Int)? {
        switch stage(nodes: nodes) {
        case .egg:
            return nil
        case .baby:
            return (filled: nodes - babyNodes + 1, total: teenNodes - babyNodes)
        case .teen:
            return (filled: nodes - teenNodes + 1, total: adultNodes - teenNodes)
        case .adult, .graduate:
            let total = adultNodes - teenNodes
            return (filled: total, total: total)
        }
    }

    static func ease(score: Double?) -> Double {
        guard let score else { return 0 }
        return min(1, max(0, (score - easeLow) / (easeHigh - easeLow)))
    }

    /// 睡前先判斷：「晚餐後喝咖啡」算晚上
    static func time(trigger: String) -> SlimeTrait {
        if ["睡", "上床", "晚", "躺"].contains(where: { trigger.contains($0) }) { return .night }
        if ["起床", "早", "晨", "咖啡"].contains(where: { trigger.contains($0) }) { return .morning }
        return .day
    }

    /// 路上先判斷：「開車到公司」算路上
    static func place(trigger: String) -> SlimeTrait {
        if ["捷運", "公車", "開車", "路上", "通勤", "火車"].contains(where: { trigger.contains($0) }) { return .road }
        if ["公司", "辦公", "開會", "會議", "同事"].contains(where: { trigger.contains($0) }) { return .work }
        return .home
    }

    /// 0 次就沒有這個基因
    static func flowers(returns: Int) -> SlimeTrait? {
        returns > 0 ? .flowers(min(maxFlowers, returns)) : nil
    }

    static func speed(days: Int) -> SlimeTrait { days <= quickDays ? .quick : .steady }

    /// 身上畫哪些：自己的在前，繼承來的補上自己沒有的那幾種。
    /// 花紋兩邊都有就加起來（最多 maxFlowers），多回來一次一定多一朵，畢業那天也不會變少
    static func worn(own: [SlimeTrait], inherited: [SlimeTrait]) -> [SlimeTrait] {
        func count(_ list: [SlimeTrait]) -> Int {
            for trait in list {
                if case .flowers(let n) = trait { return n }
            }
            return 0
        }
        let mine: Set<SlimeGene> = Set(own.map(\.gene))
        let extra: Int = count(inherited)
        let first: [SlimeTrait] = own.map { trait in
            if case .flowers(let n) = trait { return .flowers(min(maxFlowers, n + extra)) }
            return trait
        }
        return first + inherited.filter { !mine.contains($0.gene) }
    }

    /// 這一類習慣派哪一隻
    static func kind(for h: Habit) -> SlimeKind {
        // 每一類的第一個關鍵字都不一樣，拿來認是哪一類
        let first = HabitPresets.kind(for: h).keywords.first
        func isKind(_ k: HabitPresets.Kind) -> Bool { k.keywords.first == first }
        if first == nil { return .honey }
        if isKind(HabitPresets.writing) { return .taro }
        if isKind(HabitPresets.reading) { return .diedou }
        if isKind(HabitPresets.exercise) { return .mint }
        if isKind(HabitPresets.mind) { return .xiancao }
        if isKind(HabitPresets.learning) { return .qishui }
        if isKind(HabitPresets.tidy) { return .peach }
        if isKind(HabitPresets.water) { return .buding }
        return .honey
    }
}

// MARK: - 派角色

extension AppState {
    /// 給在養的、挖出來的習慣補上 SlimeBirth，照種下去的先後。重複叫結果不變；有補才回 true。
    /// 補的不猜繼承：那時候沒有選過
    @discardableResult
    mutating func ensureSlimes() -> Bool {
        let have = Set(slimes.map(\.habit))
        let missing = slimeHabits.filter { !have.contains($0.id) }
        for h in missing { addSlime(for: h, inherit: nil) }
        return !missing.isEmpty
    }

    /// 派一隻給這個習慣，存起來之後不換。已經有的不動
    mutating func addSlime(for h: Habit, inherit: GeneRef?) {
        guard slimeBirth(h.id) == nil else { return }
        slimes.append(SlimeBirth(habit: h.id, kind: pickKind(for: h), inherit: inherit))
    }

    private func slimeBirth(_ id: String) -> SlimeBirth? { slimes.first { $0.habit == id } }

    /// 同一句最小一步種過的沿用原來那隻；再來照類別；被用過了換第一隻沒用過的；十隻都用過回到類別那隻
    private func pickKind(for h: Habit) -> SlimeKind {
        if !h.floor.isEmpty {
            for old in pastHabits.reversed() where old.id != h.id && old.floor == h.floor {
                if let b = slimeBirth(old.id) { return b.kind }
            }
        }
        let wanted = SlimeRule.kind(for: h)
        let used = slimes.map(\.kind)
        guard used.contains(wanted) else { return wanted }
        return SlimeRule.spareOrder.first { !used.contains($0) } ?? wanted
    }
}

extension SlimeRule {
    /// 類別那隻用過了，照這個順序找沒用過的
    static let spareOrder: [SlimeKind] = [.honey, .mint, .taro, .peach, .xiancao, .diedou, .qishui, .buding, .tangyuan, .zhennai]
}

// MARK: - 看一隻

extension AppState {
    /// 挖出來的那一顆。舊地瓜沒有習慣編號，對不到就當沒有
    private func slimePotato(_ id: String) -> Potato? { basket.first { $0.habit == id } }

    /// 家譜上的習慣：在養的加挖出來的，照種下去的先後。收起來的不算。
    /// 剛挖出來那一刻同一個習慣兩邊都有，只算一次。農場數花也用（SlimeFarm.swift）
    var slimeHabits: [Habit] {
        let dug = Set(basket.compactMap(\.habit))
        var seen = Set<String>()
        let all = (growing + pastHabits.filter { dug.contains($0.id) }).filter { seen.insert($0.id).inserted }
        // 同一天種的看派角色的先後，還沒派的看種下去的時刻
        let order = Dictionary(slimes.enumerated().map { ($0.element.habit, $0.offset) }, uniquingKeysWith: { a, _ in a })
        func key(_ h: Habit) -> (Int, Int, String, String) {
            (h.planted.dayNumber, order[h.id] ?? Int.max, h.plantedAt ?? "", h.id)
        }
        return all.sorted { key($0) < key($1) }
    }

    /// 在養的或挖出來的那個習慣；收起來的、不存在的是 nil
    func slimeHabit(_ id: String) -> Habit? {
        if let h = habit, h.id == id { return h }
        if let h = others.first(where: { $0.id == id }) { return h }
        guard slimePotato(id) != nil else { return nil }
        return pastHabits.last { $0.id == id }
    }

    /// 那個習慣的每一天。挖出來的也能看：換成看它，算到挖出來那天。農場數花也用（SlimeFarm.swift）
    func slimeLedger(of h: Habit, today t: DayKey) -> Ledger {
        var s = self
        s.habit = h
        return Ledger(state: s, today: slimePotato(h.id)?.dug ?? t)
    }

    /// 養了幾天，種下那天算第 1 天（跟 Store.dig 寫在地瓜上的一樣）
    private func slimeDays(_ p: Potato) -> Int { max(1, DayKey.days(from: p.planted, to: p.dug) + 1) }

    /// 畢業那隻自己的某一個基因。只有花紋要翻每天的紀錄
    private func ownTrait(_ gene: SlimeGene, of h: Habit, potato p: Potato, ledger: () -> Ledger) -> SlimeTrait? {
        switch gene {
        case .time: return SlimeRule.time(trigger: h.trigger)
        case .place: return SlimeRule.place(trigger: h.trigger)
        case .speed: return SlimeRule.speed(days: slimeDays(p))
        case .flower:
            let l = ledger()
            return SlimeRule.flowers(returns: l.doneDays.filter { l.isReturn($0) }.count)
        }
    }

    /// 還在養的這隻，自己的基因長出來哪些了。繼承了同一種的先帶著繼承的，等畢業才換成自己的；花紋例外，回來一次就多一朵
    private func sproutedTraits(of h: Habit, ledger l: Ledger, inherited: Set<SlimeGene>) -> [SlimeTrait] {
        let nodes: Int = l.doneDays.count
        var out: [SlimeTrait] = []
        if nodes >= SlimeRule.timeNodes, !inherited.contains(.time) { out.append(SlimeRule.time(trigger: h.trigger)) }
        if let flowers = SlimeRule.flowers(returns: l.doneDays.filter { l.isReturn($0) }.count) { out.append(flowers) }
        if nodes >= SlimeRule.placeNodes, !inherited.contains(.place) { out.append(SlimeRule.place(trigger: h.trigger)) }
        return out
    }

    /// 今天這一次剛好讓牠身上多了什麼；沒做、沒多、畢業了都是 nil。
    /// 時段、地點先講；花紋只在畫得出新的一朵時才講（滿 maxFlowers 朵就不講了）。只讀，不存
    func slimeSprout(_ habitID: String, today t: DayKey) -> SlimeTrait? {
        guard slimePotato(habitID) == nil, let h = slimeHabit(habitID) else { return nil }
        let l: Ledger = slimeLedger(of: h, today: t)
        guard l.doneDays.contains(t) else { return nil }
        let line: [SlimeTrait] = slimeLineage(habitID, today: t).inherited.map(\.trait)
        let own: [SlimeTrait] = sproutedTraits(of: h, ledger: l, inherited: Set(line.map(\.gene)))
        let nodes: Int = l.doneDays.count
        if nodes == SlimeRule.timeNodes, let time = own.first(where: { $0.gene == .time }) { return time }
        if nodes == SlimeRule.placeNodes, let place = own.first(where: { $0.gene == .place }) { return place }
        guard l.isReturn(t) else { return nil }
        let returns: Int = l.doneDays.filter { l.isReturn($0) }.count
        var given: Int = 0
        for trait in line {
            if case .flowers(let n) = trait { given = n }
        }
        guard returns + given <= SlimeRule.maxFlowers else { return nil }
        return own.first { $0.gene == .flower }
    }

    /// 指到的那個基因；來源不見了、還沒畢業、沒有這個基因都是 nil
    private func slimeTrait(_ ref: GeneRef, today t: DayKey) -> SlimeTrait? {
        guard let p = slimePotato(ref.habit), let h = slimeHabit(ref.habit) else { return nil }
        return ownTrait(ref.gene, of: h, potato: p) { slimeLedger(of: h, today: t) }
    }

    /// 往上追：第幾代，還有一路帶下來的特徵（近的在前，同一種只留最近的）。
    /// 來源不見了就停在那裡；繞圈圈也停
    private func slimeLineage(_ id: String, today t: DayKey) -> (generation: Int, inherited: [SlimeInherited]) {
        var generation = 1
        var out: [SlimeInherited] = []
        var genes = Set<SlimeGene>()
        var visited: Set<String> = [id]
        var next = slimeBirth(id)?.inherit
        while let ref = next, visited.insert(ref.habit).inserted,
              slimePotato(ref.habit) != nil, let source = slimeHabit(ref.habit) {
            generation += 1
            if !genes.contains(ref.gene), let trait = slimeTrait(ref, today: t) {
                genes.insert(ref.gene)
                out.append(SlimeInherited(trait: trait, from: source.title))
            }
            next = slimeBirth(ref.habit)?.inherit
        }
        return (generation, out)
    }

    /// 一隻的全部。今天頁每次重畫都會叫：自己算一次每天的紀錄，祖先最多再算一次（只有花紋要）
    func slimeProfile(_ habitID: String, today: DayKey) -> SlimeProfile? {
        guard let h = slimeHabit(habitID) else { return nil }
        let potato = slimePotato(habitID)
        let ledger = slimeLedger(of: h, today: today)
        let nodes = ledger.doneDays.count
        // 只升不降：取最高的那一次
        let score = reviews.filter { $0.habit == habitID && !$0.scores.isEmpty }.map(\.avg).max()

        let line = slimeLineage(habitID, today: today)
        let given: [SlimeTrait] = line.inherited.map(\.trait)
        let own: [SlimeTrait]
        if let p = potato {
            own = SlimeGene.allCases.compactMap { ownTrait($0, of: h, potato: p) { ledger } }
        } else {
            own = sproutedTraits(of: h, ledger: ledger, inherited: Set(given.map(\.gene)))
        }
        let ownGenes = Set(own.map(\.gene))
        // 畢業後自己的基因蓋過同一種的繼承；還在養的都留著（誰給的照樣寫在牠的卡上）
        let inherited = potato == nil ? line.inherited : line.inherited.filter { !ownGenes.contains($0.trait.gene) }

        let birth: SlimeBirth? = slimeBirth(habitID)
        let kind: SlimeKind = birth?.kind ?? SlimeRule.kind(for: h)
        // 玩到的穿戴：沒換過裝的那隻用不到，不用算
        let gifts: Set<String> = birth?.outfit == nil ? Set<String>() : earnedWear
        let look = SlimeLook(kind: kind,
                             stage: potato == nil ? SlimeRule.stage(nodes: nodes) : .graduate,
                             ease: SlimeRule.ease(score: score),
                             traits: SlimeRule.worn(own: own, inherited: given),
                             outfit: birth?.outfit,
                             gifts: gifts)
        return SlimeProfile(id: habitID, title: h.title, generation: line.generation, look: look, nodes: nodes,
                            nodesToNext: potato == nil ? SlimeRule.nodesToNext(nodes: nodes) : nil,
                            score: score, own: own, inherited: inherited, days: potato.map { slimeDays($0) },
                            second: isSecondSprout(habitID),
                            name: SlimeRule.displayName(birth?.name, kind: kind), kindName: kind.name,
                            moves: SlimeRule.moves(nodes: nodes))
    }
}

// MARK: - 名字、會的動作（docs/史萊姆-不無聊五樣-規格.md）

extension SlimeRule {
    /// 名字最長幾個字
    static let maxNameLength = 8

    /// 去頭尾空白、截到 8 個字。空的是 nil（回到角色名）
    static func cleanName(_ raw: String) -> String? {
        let v: String = String(raw.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
        return v.isEmpty ? nil : v
    }

    /// 畫面上叫牠什麼：取過就是取的名字，沒取就是角色名
    static func displayName(_ name: String?, kind: SlimeKind) -> String {
        guard let name, !name.isEmpty else { return kind.name }
        return name
    }

    /// 已經會的動作，照學會的先後
    static func moves(nodes: Int) -> [SlimeMove] {
        SlimeMove.allCases.filter { $0.at <= nodes }
    }

    /// 這一顆剛好學會哪個；不是學動作的那一顆是 nil
    static func learned(at nodes: Int) -> SlimeMove? {
        SlimeMove.allCases.first { $0.at == nodes }
    }

    /// 下一個動作還差幾顆；七個都會了是 nil
    static func nextMove(nodes: Int) -> (move: SlimeMove, left: Int)? {
        guard let next: SlimeMove = SlimeMove.allCases.first(where: { $0.at > nodes }) else { return nil }
        return (move: next, left: next.at - nodes)
    }

    /// 今天頁腳下那一排（growthDots）裡，哪幾格是「吃到就學會動作」的那一顆，畫大一點。格子從 0 算。
    /// 幼體那排第 0 格是第 1 顆、少年那排第 0 格是第 21 顆；成體那排全亮，照少年那排標；蛋沒有格子
    static func moveDots(nodes: Int) -> [Int] {
        guard let total: Int = growthDots(nodes: nodes)?.total else { return [] }
        let first: Int = stage(nodes: nodes) == .baby ? babyNodes : teenNodes
        return SlimeMove.allCases.map { $0.at - first }.filter { $0 >= 0 && $0 < total }
    }
}

extension AppState {
    /// 要不要彈取名字那張卡：孵出來了（只吃過 1 顆）、還在養、沒問過、也還沒取名字。
    /// 舊存檔裡已經吃超過 1 顆的不補問。只讀，問過要叫 Store.markSlimeAsked
    func slimeShouldAskName(_ habitID: String, today: DayKey) -> Bool {
        guard let birth: SlimeBirth = slimes.first(where: { $0.habit == habitID }) else { return false }
        guard birth.asked != true, birth.name == nil else { return false }
        guard let h: Habit = slimeHabit(habitID) else { return false }
        // 畢業的不問
        guard !basket.contains(where: { $0.habit == habitID }) else { return false }
        let ledger: Ledger = slimeLedger(of: h, today: today)
        return ledger.doneDays.count == 1
    }
}

// MARK: - 家譜、下一顆蛋

extension AppState {
    /// 在養的加挖出來的，照種下去的先後；收起來的不列
    func slimeFamily(today: DayKey) -> [SlimeProfile] {
        slimeHabits.compactMap { slimeProfile($0.id, today: today) }
    }

    /// 畢業的，最近挖出來的排前面
    private var graduates: [Habit] {
        basket.enumerated()
            .sorted { ($1.element.dug.dayNumber, $0.offset) < ($0.element.dug.dayNumber, $1.offset) }
            .compactMap { item in item.element.habit.flatMap { slimeHabit($0) } }
    }

    private func heirlooms(of h: Habit, today t: DayKey) -> [SlimeHeirloom] {
        SlimeGene.allCases.compactMap { gene in
            let ref = GeneRef(habit: h.id, gene: gene)
            return slimeTrait(ref, today: t).map { SlimeHeirloom(ref: ref, trait: $0, from: h.title) }
        }
    }

    /// 選過、而且那隻還在的那一個
    private func chosenGene(today t: DayKey) -> GeneRef? {
        guard let ref = nextGene, slimeTrait(ref, today: t) != nil else { return nil }
        return ref
    }

    /// 下一顆蛋可以繼承的：每一隻畢業的自己的基因，同一個標籤只留最近的。
    /// 選過的那個一定留著，清單上才亮得起來
    func inheritable(today: DayKey) -> [SlimeHeirloom] {
        let chosen = chosenGene(today: today)
        var labels = Set<String>()
        if let label = chosen.flatMap({ slimeTrait($0, today: today) })?.label { labels.insert(label) }
        return graduates.flatMap { heirlooms(of: $0, today: today) }
            .filter { $0.ref == chosen || labels.insert($0.trait.label).inserted }
    }

    /// 下一顆蛋帶哪一個：選過的還在就用它。沒選過就從最近畢業那隻挑牠不是繼承來的那一種，
    /// 這樣一代一代會越疊越多；四種都有了就用第一個。沒有畢業的是 nil
    func nextInherit(today: DayKey) -> GeneRef? {
        if let ref = chosenGene(today: today) { return ref }
        guard let last = graduates.first else { return nil }
        let carried = Set(slimeLineage(last.id, today: today).inherited.map { $0.trait.gene })
        let own = heirlooms(of: last, today: today)
        return (own.first { !carried.contains($0.ref.gene) } ?? own.first)?.ref
    }
}

// MARK: - 還沒養之前先看

extension AppState {
    /// 照現在答的字，開始養的時候會派哪一隻（跟 addSlime 同一個挑法）。只算、不存。
    /// 新手引導那顆蛋用這個上色，答完進今天頁才不會換一顆
    func slimeKindPreview(name: String, floor: String, today: DayKey) -> SlimeKind {
        var copy: AppState = self
        // 前面的先補齊，才知道哪幾隻用過了（Store.plant 也是先補再派）
        copy.ensureSlimes()
        let draft: Habit = Habit(floor: floor, trigger: "", planted: today, name: name)
        return copy.pickKind(for: draft)
    }
}
