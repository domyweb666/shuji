import Foundation

// 健康 App 幫忙記（完整版第 6 項，docs/完整版買斷-規格.md）。這裡只有規則，不碰 HealthKit：
// 讀資料在 App/HealthReader.swift，畫面在 Views/HealthLinkRow.swift。
//
// 規則：
// - 走路：看那一天（半夜 12 點到隔天半夜 12 點）的步數總和，滿門檻就算。
// - 睡覺：算「昨晚」，記在起床那一天。那一天的範圍是前一天中午 12 點到當天中午 12 點，
//   範圍裡睡著的時間加起來（手錶和手機重疊的那一段只算一次），滿門檻就算。
// - 只補最近 7 天（含今天），而且只從「交給健康 App 的那一天」開始，之前的日子不動。
// - 那天已經有紀錄（自己按的、跳過的）不動；健康 App 記的那天被復原過，不再自動記回去；放手期間不記。

/// 一段時間（睡著的一段、要查的範圍）
struct HealthSpan: Equatable {
    var start: Date
    var end: Date
}

/// 從健康 App 讀回來的東西。沒讀到的日子就是沒有那個 key
struct HealthData: Equatable {
    /// 每一天的步數總和
    var steps: [DayKey: Double] = [:]
    /// 睡著的每一段（各個來源混在一起，還沒去掉重疊）
    var sleep: [HealthSpan] = []

    init(steps: [DayKey: Double] = [:], sleep: [HealthSpan] = []) {
        self.steps = steps
        self.sleep = sleep
    }
}

/// 該記的一筆：哪個習慣、哪一天
struct HealthDue: Equatable {
    var habit: String
    var day: DayKey
}

enum HealthSync {
    /// 打開 app 時往回補算幾天（含今天）
    static let backfillDays = 7
    /// 門檻給的選項
    static let stepChoices: [Double] = [3000, 5000, 8000, 10000]
    static let sleepChoices: [Double] = [6, 7, 8]

    static func choices(_ kind: HealthKind) -> [Double] {
        switch kind {
        case .steps: return stepChoices
        case .sleep: return sleepChoices
        }
    }

    /// 「走路滿 8000 步」「睡滿 7 小時」
    static func label(_ kind: HealthKind, goal: Double) -> String {
        switch kind {
        case .steps: return "走路滿 \(Int(goal.rounded())) 步"
        case .sleep:
            let whole: Bool = goal == goal.rounded()
            return whole ? "睡滿 \(Int(goal)) 小時" : "睡滿 \(String(format: "%.1f", goal)) 小時"
        }
    }

    static func label(_ link: HealthLink) -> String { label(link.kind, goal: link.goal) }

    // MARK: 範圍

    /// 要補算的那幾天，由早到晚，最後一個是今天
    static func days(today: DayKey) -> [DayKey] {
        (0..<backfillDays).map { today.adding($0 - (backfillDays - 1)) }
    }

    /// 走路看的範圍：那一天半夜 12 點到隔天半夜 12 點
    static func stepWindow(_ day: DayKey, calendar: Calendar) -> HealthSpan? {
        guard let start = day.date(hour: 0, minute: 0, calendar: calendar),
              let end = day.adding(1).date(hour: 0, minute: 0, calendar: calendar) else { return nil }
        return HealthSpan(start: start, end: end)
    }

    /// 睡覺看的範圍：前一天中午到當天中午。昨晚睡的記在起床那一天
    static func sleepWindow(_ day: DayKey, calendar: Calendar) -> HealthSpan? {
        guard let start = day.adding(-1).date(hour: 12, minute: 0, calendar: calendar),
              let end = day.date(hour: 12, minute: 0, calendar: calendar) else { return nil }
        return HealthSpan(start: start, end: end)
    }

    /// 這一次要跟健康 App 要的睡眠範圍：最早那天的範圍頭，到今天的範圍尾
    static func sleepRange(today: DayKey, calendar: Calendar) -> HealthSpan? {
        let all: [DayKey] = days(today: today)
        guard let first = all.first, let from = sleepWindow(first, calendar: calendar),
              let to = sleepWindow(today, calendar: calendar) else { return nil }
        return HealthSpan(start: from.start, end: to.end)
    }

    // MARK: 算

    /// 範圍裡一共睡了幾秒。超出範圍的切掉；重疊的（手錶和手機都記了同一段）只算一次
    static func seconds(_ spans: [HealthSpan], in window: HealthSpan) -> TimeInterval {
        var cut: [HealthSpan] = []
        for s in spans {
            let a: Date = max(s.start, window.start)
            let b: Date = min(s.end, window.end)
            if b > a { cut.append(HealthSpan(start: a, end: b)) }
        }
        cut.sort { $0.start < $1.start }
        var total: TimeInterval = 0
        var open: HealthSpan? = nil
        for s in cut {
            if let o = open {
                if s.start <= o.end {
                    open = HealthSpan(start: o.start, end: max(o.end, s.end))
                } else {
                    total += o.end.timeIntervalSince(o.start)
                    open = s
                }
            } else {
                open = s
            }
        }
        if let o = open { total += o.end.timeIntervalSince(o.start) }
        return total
    }

    /// 那一天算睡了幾小時（記在起床那一天）
    static func sleepHours(_ spans: [HealthSpan], day: DayKey, calendar: Calendar) -> Double {
        guard let window = sleepWindow(day, calendar: calendar) else { return 0 }
        return seconds(spans, in: window) / 3600
    }

    /// 那一天達標了沒。沒讀到資料就是沒達標
    static func met(_ link: HealthLink, day: DayKey, data: HealthData, calendar: Calendar) -> Bool {
        guard link.goal > 0 else { return false }
        switch link.kind {
        case .steps:
            return (data.steps[day] ?? 0) >= link.goal
        case .sleep:
            return sleepHours(data.sleep, day: day, calendar: calendar) >= link.goal
        }
    }

    // MARK: 哪幾天該記

    /// 那天在不在這一次放手裡（結束那天不含）
    static func covers(_ run: LetGoRun, _ day: DayKey) -> Bool {
        guard day >= run.start else { return false }
        if let end = run.end { return day < end }
        return true
    }

    /// 健康 App 記過那天、後來被使用者復原了：之後不再自動記回去。
    /// 用撤銷標記判斷（撤掉的紀錄留著、標 deletedAt），不另外存東西
    static func wasUndone(_ records: [DayRecord], habit: String, day: DayKey) -> Bool {
        records.contains { $0.habit == habit && $0.day == day && $0.source == .health && !$0.isActive }
    }

    /// 最近 7 天裡，哪個習慣的哪一天達標了、該記。在養的每一個都看（不只今天頁在看的那個）
    static func due(state: AppState, today: DayKey, data: HealthData, calendar: Calendar) -> [HealthDue] {
        var out: [HealthDue] = []
        for h in state.growing {
            guard let link = h.health else { continue }
            let v: AppState = state.viewing(h.id)
            guard v.justDug == nil else { continue }
            let from: DayKey = max(h.planted, link.since ?? h.planted)
            let runs: [LetGoRun] = v.letgoRuns
            for day in days(today: today) where day >= from {
                guard v.log(on: day) == nil,
                      !wasUndone(state.records, habit: h.id, day: day),
                      !runs.contains(where: { covers($0, day) }),
                      met(link, day: day, data: data, calendar: calendar) else { continue }
                out.append(HealthDue(habit: h.id, day: day))
            }
        }
        return out
    }

    /// 在養的習慣裡用到哪幾種（沒有就不用碰健康 App）
    static func kinds(_ state: AppState) -> Set<HealthKind> {
        Set(state.growing.compactMap { $0.health?.kind })
    }
}

extension AppState {
    /// 那一天是健康 App 記的（今天頁寫「牠自己吃了」）
    func healthFed(_ habit: String, on day: DayKey) -> Bool {
        guard let r = records.last(where: { $0.habit == habit && $0.isActive && $0.day == day }) else { return false }
        return r.kind == .done && r.source == .health
    }
}
