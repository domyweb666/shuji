import Foundation

// 史萊姆第二批：農場與每月問一句（docs/史萊姆-農場-規格.md）。畢業的史萊姆是居民，住在農場。
// 全部是純函式，today 由外面傳進來。這裡不看 slimeOn（開關拿掉了，史萊姆永遠在）。

// MARK: - 腳下那塊地

enum SlimeGround: String, CaseIterable {
    case meadow, forest, moonHill, pond, garden

    var name: String {
        switch self {
        case .meadow: return "草原"
        case .forest: return "森林"
        case .moonHill: return "月之丘"
        case .pond: return "池塘"
        case .garden: return "花園"
        }
    }
}

extension SlimeRule {
    /// 居民挖出來幾天之後才問、每隻隔幾天
    static let residentFirst = 30
    static let residentEvery = 30

    /// 最小一步或名字有「睡」→ moonHill；再照 HabitPresets.kind(for:)：運動 meadow、閱讀／學習／寫作 forest、
    /// 喝水那類 pond、靜心 moonHill，其他 garden
    static func ground(for h: Habit) -> SlimeGround {
        // 「睡」在喝水那一類的關鍵字裡，要先看
        if h.floor.contains("睡") || h.name.contains("睡") { return .moonHill }
        // 每一類的第一個關鍵字都不一樣，拿來認是哪一類（同 kind(for:)）
        let first = HabitPresets.kind(for: h).keywords.first
        func isKind(_ k: HabitPresets.Kind) -> Bool { k.keywords.first == first }
        if first == nil { return .garden }
        if isKind(HabitPresets.exercise) { return .meadow }
        if isKind(HabitPresets.reading) || isKind(HabitPresets.learning) || isKind(HabitPresets.writing) { return .forest }
        if isKind(HabitPresets.water) { return .pond }
        if isKind(HabitPresets.mind) { return .moonHill }
        return .garden
    }

    /// 「住了 12 天」；滿 30 天起「住了 N 個月」（天數 / 30）
    static func stay(days: Int) -> String {
        let d = max(0, days)
        return d >= 30 ? "住了 \(d / 30) 個月" : "住了 \(d) 天"
    }

    /// 農場最上面那行：「在養 1 隻・畢業 2 隻」。哪個是 0 就不寫，兩個都 0 是 nil
    static func farmSummary(raising: Int, graduated: Int) -> String? {
        var parts: [String] = []
        if raising > 0 { parts.append("在養 \(raising) 隻") }
        if graduated > 0 { parts.append("畢業 \(graduated) 隻") }
        return parts.isEmpty ? nil : parts.joined(separator: "・")
    }

    /// 「長大」那條右邊的字：做了幾天。一天都還沒做（蛋）寫「還沒做過」
    static func fedText(nodes: Int) -> String {
        nodes > 0 ? "做了 \(nodes) 天" : "還沒做過"
    }
}

// MARK: - 在養的（農場最上面那一段）

struct SlimeRaising: Identifiable, Equatable {
    /// 習慣編號
    var id: String
    var slime: SlimeProfile
    var ground: SlimeGround
    /// 種下去的第幾天，種的那天是第 1 天
    var day: Int
}

// MARK: - 居民

struct SlimeResident: Identifiable, Equatable {
    /// 習慣編號
    var id: String
    var slime: SlimeProfile
    var potato: Potato
    var ground: SlimeGround
    /// 挖出來到今天幾天，最少 0
    var days: Int
    /// 現在可以問牠（跟 basketAsk 同一套門檻，不看回顧週）
    var due: Bool
    /// 排在之後想養的裡面
    var waiting: Bool
    /// SlimeRule.stay(days:)
    var stay: String
}

extension AppState {
    /// 住在農場的那幾顆地瓜，照挖出來的先後。只看資料對不對得上，不算外觀，問一句時每顆都會叫
    private var residentPotatoes: [Potato] {
        let active = growing
        var ids = Set<String>()
        var byFloor: [String: (offset: Int, potato: Potato)] = [:]
        for (i, p) in basket.enumerated() {
            // 舊地瓜沒有習慣編號；同一個習慣只看最前面那顆（跟 slimeProfile 一樣）
            guard let id = p.habit, ids.insert(id).inserted, slimeHabit(id) != nil else { continue }
            // 同一句重新種下去了：牠回苗圃了。剛挖出來那一刻習慣還在原位，那是牠自己，不算
            if active.contains(where: { $0.id != id && $0.floor == p.floor }) { continue }
            // 同一句只留最近挖出來的；同一天的留竹籃裡排前面的（後挖的）
            if let kept = byFloor[p.floor], kept.potato.dug >= p.dug { continue }
            byFloor[p.floor] = (offset: i, potato: p)
        }
        return byFloor.values
            .sorted { ($0.potato.dug.dayNumber, -$0.offset) < ($1.potato.dug.dayNumber, -$1.offset) }
            .map { $0.potato }
    }

    /// 居民：basket 裡有習慣編號、算得出 slimeProfile 的；最小一步跟在養的（habit 加 others）一樣的不算；
    /// 同一句最小一步只留最近挖出來的。照挖出來的先後，早的在前
    func slimeResidents(today: DayKey) -> [SlimeResident] {
        residentPotatoes.compactMap { p -> SlimeResident? in
            guard let id = p.habit, let h = slimeHabit(id), let slime = slimeProfile(id, today: today) else { return nil }
            let days = max(0, DayKey.days(from: p.dug, to: today))
            let due = basketReady(p, first: SlimeRule.residentFirst, every: SlimeRule.residentEvery, today: today)
            return SlimeResident(id: id, slime: slime, potato: p, ground: SlimeRule.ground(for: h), days: days,
                                 due: due, waiting: queue.contains(p.floor), stay: SlimeRule.stay(days: days))
        }
    }

    func isResident(_ p: Potato, today: DayKey) -> Bool {
        guard p.habit != nil else { return false }
        return residentPotatoes.contains { $0.key == p.key && $0.habit == p.habit }
    }

    /// 第三批：農場的小花。家譜上每一隻（在養的加畢業的）停了一陣子再回來記的次數，加起來。
    /// 跟花紋基因同一個算法；畢業的算到挖出來那天。這裡不設上限，最多畫幾朵是畫面的事
    func farmFlowers(today: DayKey) -> Int {
        var count = 0
        for h in slimeHabits {
            let l: Ledger = slimeLedger(of: h, today: today)
            count += l.doneDays.filter { l.isReturn($0) }.count
        }
        return count
    }

    /// 農場「在養的」那一段：在養的全部，照種下去的先後。剛畢業那隻同時在 growing 和 basket 裡，只算畢業的
    func slimeRaising(today: DayKey) -> [SlimeRaising] {
        let dug: Set<String> = Set(basket.compactMap { $0.habit })
        var out: [SlimeRaising] = []
        for h in growing where !dug.contains(h.id) {
            guard let slime: SlimeProfile = slimeProfile(h.id, today: today) else { continue }
            let day: Int = max(1, DayKey.days(from: h.planted, to: today) + 1)
            out.append(SlimeRaising(id: h.id, slime: slime, ground: SlimeRule.ground(for: h), day: day))
        }
        return out
    }

    /// 這個習慣是不是重新種回來的：basket 裡有另一顆同一句最小一步、挖出來那天不晚於它種下那天
    func isSecondSprout(_ habitID: String) -> Bool {
        guard let h = slimeHabit(habitID), !h.floor.isEmpty else { return false }
        return basket.contains { $0.habit != habitID && $0.floor == h.floor && $0.dug <= h.planted }
    }
}
