import Foundation

/// 田的報表要的數字（畫面只負責畫）。只陳述：沒有完成率、沒有連續天數（完整版例外，見 完整版買斷-規格 第 7 項，算法在 Streak.swift）。

/// 月曆的一格
struct MonthDay: Equatable {
    /// 記了＝葉、回來＝葉加花、跳過＝空心圈、放手＝沙漏；漏掉、今天還沒記、種下之前、未來都不畫東西
    enum Kind: Equatable { case done, back, leave, missed, letgo, pending, before, future }
    var day: DayKey
    var kind: Kind

    /// 讀屏念的一句：日期、今天、狀態
    func spoken(today t: DayKey) -> String {
        var parts = [day.long]
        if day == t { parts.append("今天") }
        let word = kind.word
        if !word.isEmpty { parts.append(word) }
        return parts.joined(separator: "，")
    }
}

extension MonthDay.Kind {
    /// 狀態的字；種下之前與未來不念
    var word: String {
        switch self {
        case .done: return "做了"
        case .back: return "回來"
        case .leave: return "跳過"
        case .missed: return "沒做"
        case .letgo: return "放手測試"
        case .pending: return "還沒做"
        case .before, .future: return ""
        }
    }

    /// 數字用淺一階的灰：種下之前、還沒到的日子
    var faint: Bool { self == .before || self == .future }
}

struct MonthReport: Equatable {
    var year: Int
    var month: Int
    /// 1 號前面空幾格（星期日開頭）
    var lead: Int
    var days: [MonthDay]
    /// 記了幾天、回來幾次、跳過幾天
    var done: Int
    var back: Int
    var leave: Int
}

/// 一週一條
struct WeekBarData: Equatable {
    var start: DayKey
    var done: Int
    var current: Bool
    /// 放手測試的週：那週本來就不記
    var letgo: Bool

    /// 放手的週畫沙漏不畫柱；這週還沒過完畫虛框；過去的週實心
    enum Style: Equatable { case past, ongoing, letgo }

    var style: Style {
        if letgo { return .letgo }
        return current ? .ongoing : .past
    }

    /// 讀屏念的一句
    var spoken: String {
        let week = current ? "這週" : start.short + "那週"
        if letgo { return "\(week)，放手測試" }
        return current ? "這週到現在 \(done) 天" : "\(week)，\(done) 天"
    }
}

extension AppState {
    /// back 是往前幾個月，0 是這個月。種下去之前的月份回 nil
    func monthReport(today t: DayKey, back: Int) -> MonthReport? {
        guard let h = habit else { return nil }
        let index = t.year * 12 + (t.month - 1) - back
        guard back >= 0, index >= h.planted.year * 12 + (h.planted.month - 1) else { return nil }
        let y = index / 12, m = index % 12 + 1
        let first = DayKey(year: y, month: m, day: 1)
        let nextFirst = DayKey(year: (index + 1) / 12, month: (index + 1) % 12 + 1, day: 1)
        let l = ledger(today: t)
        var days: [MonthDay] = []
        var done = 0, returns = 0, leave = 0
        for i in 0..<DayKey.days(from: first, to: nextFirst) {
            let d = first.adding(i)
            let kind = l.monthKind(d)
            switch kind {
            case .done: done += 1
            case .back:
                done += 1
                returns += 1
            case .leave: leave += 1
            case .missed, .letgo, .pending, .before, .future: break
            }
            days.append(MonthDay(day: d, kind: kind))
        }
        return MonthReport(year: y, month: m, lead: first.weekday, days: days, done: done, back: returns, leave: leave)
    }

    /// 正在過的這一週的最後一天（切法跟週回顧日一樣）
    func currentWeekEnd(today t: DayKey) -> DayKey {
        let last = lastReviewDay(today: t)
        return last == t ? t : last.adding(7)
    }

    /// 最近幾週各記了幾天，由舊到新，最後一條是這週
    func weekBars(today t: DayKey, count: Int = 8) -> [WeekBarData] {
        guard let h = habit else { return [] }
        let l = ledger(today: t)
        var e = currentWeekEnd(today: t)
        var rows: [WeekBarData] = []
        for i in 0..<count {
            if e < h.planted { break }
            let w = l.week(end: e)
            rows.append(WeekBarData(start: w.start, done: w.done, current: i == 0, letgo: w.letgo > 0 && w.done == 0))
            e = e.adding(-7)
        }
        return rows.reversed()
    }
}

extension Ledger {
    /// 月曆一格的樣子（跟週報的葉子同一套判斷，再多分出放手、今天、種下之前、未來）
    func monthKind(_ d: DayKey) -> MonthDay.Kind {
        if d > today { return .future }
        if d < planted { return .before }
        if isDone(d) { return isReturn(d) ? .back : .done }
        if isLeave(d) { return .leave }
        if isLetGo(d) { return .letgo }
        if d == today { return .pending }
        return .missed
    }
}

// MARK: 月格下面那張矮卡

/// 點月曆一天，月格正下方那張卡要寫什麼、給什麼按鈕
struct DayCard: Equatable {
    enum Action: Equatable {
        /// 只寫狀態
        case none
        /// 今天還沒記：文字鈕「回今天頁按住」
        case goToday
        /// 昨天沒記：「跳過」「有做」
        case answer
        /// 今天、昨天記過的：文字鈕「復原」（原本點一天的卡就有）
        case undo
    }

    /// 今天、昨天，或「11月3日 星期二」
    var title: String
    var status: String
    var action: Action
}

extension AppState {
    /// editable 照 Store.canEdit(day:)：今天和昨天、不在放手測試中、沒剛挖出來
    func dayCard(_ d: DayKey, today t: DayKey, editable: Bool) -> DayCard {
        let l = ledger(today: t)
        let kind = l.monthKind(d)
        let title = d == t ? "今天" : (d == t.adding(-1) ? "昨天" : d.long)
        let status: String
        switch kind {
        case .leave:
            let reason = (l.record(d)?.reason ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            status = reason.isEmpty ? "跳過" : "跳過，\(reason)"
        default:
            status = kind.word
        }
        let action: DayCard.Action
        if !editable {
            action = .none
        } else if l.hasRecord(d) {
            action = .undo
        } else if kind == .pending {
            action = .goToday
        } else if kind == .missed && d == t.adding(-1) {
            action = .answer
        } else {
            action = .none
        }
        return DayCard(title: title, status: status, action: action)
    }

    /// 田大標下面那一行：兩個以上習慣才出。沒取名的先用最小一步
    var fieldHabitName: String? {
        guard let h = habit, !others.isEmpty else { return nil }
        let name = h.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? h.floor : name
    }
}

// MARK: 分析：四張問句卡

/// 這週做得多嗎？
struct WeekCard: Equatable {
    var answer: String
    var rows: [WeekBarData]
    var lo: Int
    var hi: Int
    /// 左邊的軸字
    var from: String
}

/// 哪幾天常漏掉？
struct GapCard: Equatable {
    var answer: String
    var weekday: GroupCount
    var weekend: GroupCount
}

/// 不用想就會做了嗎？
struct EaseCard: Equatable {
    var answer: String
    var weekly: [WeeklyReview]
}

/// 都在什麼時候做？
struct TimeCard: Equatable {
    var answer: String
    var time: UsualTime
}

/// 跳過都因為什麼？
struct SkipCard: Equatable {
    var answer: String
    var list: String
}

/// 前三張都還不夠：什麼時候看得到。推不出日期就沒有進度條
struct FewCard: Equatable {
    var title: String
    var progress: Double?
}

/// 沒過門檻的那張是 nil，畫面就不出
struct FieldCards: Equatable {
    var week: WeekCard?
    var gap: GapCard?
    var ease: EaseCard?
    var time: TimeCard?
    var skips: SkipCard?
    var few: FewCard?
}

extension AppState {
    func fieldCards(today t: DayKey) -> FieldCards {
        guard habit != nil else { return FieldCards() }
        let l = ledger(today: t)
        var c = FieldCards(week: weekCard(l, today: t), gap: gapCard(l, today: t),
                           ease: easeCard(l, today: t), time: timeCard(today: t), skips: skipCard(l, today: t))
        if c.week == nil, c.gap == nil, c.ease == nil { c.few = fewCard(l, today: t) }
        return c
    }

    /// M3 對 M4，這週過完（回顧日當天）才比。放手的週、回來的週不比較
    private func weekCard(_ l: Ledger, today t: DayKey) -> WeekCard? {
        let e = currentWeekEnd(today: t)
        let w = l.week(end: e)
        guard w.letgo == 0, !l.isReturnWeek(end: e), let u = l.usualRange(before: e) else { return nil }
        let answer: String
        if e == t {
            // 沒有任何紀錄的週是空窗，不寫 0
            let n = w.hasRecord ? Copy.t(.f1days, ["n": w.done]) : Copy.t(.f1none)
            answer = u.lo == u.hi ? Copy.t(.f1same, ["n": n, "lo": u.lo]) : Copy.t(.f1a, ["n": n, "lo": u.lo, "hi": u.hi])
        } else {
            // 還沒到回顧日，跟一整週比一定偏少：只講到現在幾天
            answer = w.done > 0 ? Copy.t(.f1soFar, ["n": w.done]) : Copy.t(.f1notYet)
        }
        let rows = weekBars(today: t)
        // 這週算第 0 週：8 條時最左是七週前
        let digits = ["一", "二", "三", "四", "五", "六", "七"]
        let k = max(1, rows.count - 1)
        let from = digits.indices.contains(k - 1) ? digits[k - 1] : "\(k)"
        return WeekCard(answer: answer, rows: rows, lo: u.lo, hi: u.hi, from: Copy.t(.f1from, ["k": from]))
    }

    /// M7：天數夠就出，差得夠多才說是哪一組
    private func gapCard(_ l: Ledger, today t: DayKey) -> GapCard? {
        let s = l.weekendSplit(end: reportWeekEnd(today: t))
        guard s.enough else { return nil }
        return GapCard(answer: s.passes ? Copy.groupName(s.low) : Copy.t(.f2flat), weekday: s.a, weekend: s.b)
    }

    /// M5 的方向換成白話。回來的週先不看方向（W-2r）
    private func easeCard(_ l: Ledger, today t: DayKey) -> EaseCard? {
        guard !l.isReturnWeek(end: currentWeekEnd(today: t)) else { return nil }
        let answer: String
        switch lineShape {
        case .few: return nil
        case .up: answer = Copy.t(.f3up)
        case .down: answer = Copy.t(.f3down)
        case .mixed: answer = Copy.t(.f3mixed)
        case .flat: answer = Copy.t(signals(today: t).flatLow ? .f3low : .f3flat)
        }
        return EaseCard(answer: answer, weekly: Array(weekly.suffix(8)))
    }

    /// M18：看得出來才出
    private func timeCard(today t: DayKey) -> TimeCard? {
        usualTime(today: t).map { TimeCard(answer: Copy.t(.f5a, ["time": $0.text]), time: $0) }
    }

    /// 最近 84 天有寫理由的跳過，次數多的在前，一樣多的取比較近的
    private func skipCard(_ l: Ledger, today t: DayKey) -> SkipCard? {
        let list = skipCounts(l, today: t)
        let total = list.reduce(0) { $0 + $1.n }
        guard let top = list.first, total >= Threshold.skipMin else { return nil }
        let items = list.map { Copy.t(.f4item, ["reason": $0.reason, "k": $0.n]) }
        return SkipCard(answer: top.reason, list: items.joined(separator: "、"))
    }

    /// 最近 84 天有寫理由的跳過，每個理由幾次，多的在前，一樣多的取比較近的
    private func skipCounts(_ l: Ledger, today t: DayKey) -> [SkipCount] {
        let from = t.adding(-(Threshold.skipWindow - 1))
        var counts: [String: (n: Int, last: DayKey)] = [:]
        for r in l.byDay.values.sorted(by: { $0.day < $1.day }) where r.kind == .leave && r.day >= from && r.day <= t {
            let reason = (r.reason ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !reason.isEmpty { counts[reason] = ((counts[reason]?.n ?? 0) + 1, r.day) }
        }
        let list = counts.sorted { ($0.value.n, $0.value.last) > ($1.value.n, $1.value.last) }
        return list.map { SkipCount(reason: $0.key, n: $0.value.n) }
    }

    /// 三張裡最早看得到的那一張
    private func fewCard(_ l: Ledger, today t: DayKey) -> FewCard {
        let dates: [(DayKey?, CopyID)] = [(weekDate(l, today: t), .fewWeek),
                                          (gapDate(l, today: t), .fewGap),
                                          (easeDate(l, today: t), .fewEase)]
        var first: (day: DayKey, what: CopyID)? = nil
        for (date, what) in dates {
            guard let date else { continue }
            if let f = first, f.day <= date { continue }
            first = (day: date, what: what)
        }
        guard let soon = first else { return FewCard(title: Copy.t(.fewSoon), progress: nil) }
        let title = Copy.t(.fewOn, ["date": "\(soon.day.month)月\(soon.day.day)日", "what": Copy.t(soon.what)])
        let all = DayKey.days(from: l.planted, to: soon.day)
        let gone = DayKey.days(from: l.planted, to: t)
        return FewCard(title: title, progress: all > 0 ? min(1, max(0, Double(gone) / Double(all))) : nil)
    }

    // 推日期：照常記下去，哪一天過門檻（最早是明天）。放手測試中不推

    /// M4 湊滿完整週之後，下一週的第一天
    private func weekDate(_ l: Ledger, today t: DayKey) -> DayKey? {
        guard letgo == nil else { return nil }
        let e0 = currentWeekEnd(today: t)
        for k in 1...8 {
            let e = e0.adding(7 * k)
            var n = 0
            for i in 1...Threshold.usualWeeks {
                let w = l.week(end: e.adding(-7 * i))
                if !w.partial, w.letgo == 0, !w.touchesPause, w.hasRecord || w.end >= e0 { n += 1 }
            }
            if n >= Threshold.usualMin { return e.adding(-6) }
        }
        return nil
    }

    /// M7 兩組都夠天數的那個週回顧日
    private func gapDate(_ l: Ledger, today t: DayKey) -> DayKey? {
        guard letgo == nil else { return nil }
        let e0 = reportWeekEnd(today: t)
        for k in 1...12 {
            let e = e0.adding(7 * k)
            let start = max(l.planted, e.adding(-(Threshold.weekendWindow - 1)))
            guard e >= start, DayKey.days(from: start, to: e) + 1 >= Threshold.spanDays else { continue }
            var weekday = 0
            var weekend = 0
            var d = start
            while d <= e {
                let ahead = d >= t && !l.hasRecord(d)
                if ahead || (l.isComparable(d) && !l.isTravel(d)) {
                    if d.weekday == 0 || d.weekday == 6 { weekend += 1 } else { weekday += 1 }
                }
                d = d.adding(1)
            }
            if weekday >= Threshold.groupDays && weekend >= Threshold.groupDays { return e }
        }
        return nil
    }

    /// 第 3 次開始四問：種滿 7 天後，每個回顧週問一次。次數夠了還沒出，是回來的週，等下一週
    private func easeDate(_ l: Ledger, today t: DayKey) -> DayKey? {
        guard letgo == nil else { return nil }
        if weekly.count >= 3 { return currentWeekEnd(today: t).adding(1) }
        var count = weekly.count
        var last = weekly.last?.date
        var d = max(t.adding(1), l.planted.adding(7))
        for _ in 0..<60 {
            let due = last.map { DayKey.days(from: $0, to: lastReviewDay(today: d)) >= ReviewRule.gap } ?? true
            if due {
                count += 1
                last = d
                if count >= 3 { return d }
            }
            d = d.adding(1)
        }
        return nil
    }
}

// MARK: - 紀錄頁（2026-12-13 多米選：頁名「紀錄」、月曆 A、分析 B）

/// 每個跳過理由幾次
struct SkipCount: Equatable {
    var reason: String
    var n: Int
}

/// 分析 B 最上面那張：每週做了幾天的直條、淡色帶是平常範圍，底下三個數字
struct RecordChart: Equatable {
    /// 由舊到新，最後一條是這週，最多 4 條
    var rows: [WeekBarData]
    /// 平常一週幾天（前 4 週的完整週，最少到最多）；看不出來是 nil
    var usualLo: Int?
    var usualHi: Int?
    /// 這週到現在做了幾天
    var thisWeek: Int
    /// 這個習慣總共做了幾天
    var total: Int

    static let weeks = 4

    /// 「4–5」；一樣多寫「5」；看不出來是 nil，畫面就不出那一格
    var usualText: String? {
        guard let lo = usualLo, let hi = usualHi else { return nil }
        return lo == hi ? "\(lo)" : "\(lo)–\(hi)"
    }
}

/// 星期幾那張小圖的一條：那個星期幾，能比的日子裡做了幾天
struct WeekdayRate: Equatable {
    /// 0 是星期日
    var weekday: Int
    var days: Int
    var done: Int
    /// 比別天明顯少，圖上用深色
    var low: Bool

    var rate: Double { days > 0 ? Double(done) / Double(days) : 0 }
    var name: String { DayKey.weekNames[weekday] }
}

extension AppState {
    /// 右上「全部習慣」膠囊的數字：竹籃裡長好的＋種到一半收起來的＋排隊的。0 就不寫數字
    var allHabitsCount: Int { basket.count + unfinished.count + queue.count }

    /// 分析 B 的大圖。沒有在種的是 nil
    func recordChart(today t: DayKey) -> RecordChart? {
        guard habit != nil else { return nil }
        let l = ledger(today: t)
        let e = currentWeekEnd(today: t)
        let u = l.usualRange(before: e)
        return RecordChart(rows: weekBars(today: t, count: RecordChart.weeks), usualLo: u?.lo, usualHi: u?.hi,
                           thisWeek: l.week(end: e).done, total: doneKeys.filter { $0 <= t }.count)
    }

    private static let weekdayWindow = 84
    /// 每個星期幾至少要有幾天能比，圖才出
    private static let weekdayMinDays = 2
    /// 最多跟最少差多少才標深色
    private static let weekdayGap = 0.2
    /// 跟最少的差不到這麼多的也算少
    private static let weekdayNear = 0.05

    /// 星期一排到星期日。看最近 12 週能比的日子（跳過、放手、停下來、旅行、今天還沒記都不算）
    func weekdayRates(today t: DayKey) -> [WeekdayRate]? {
        guard habit != nil else { return nil }
        let l = ledger(today: t)
        var days = Array(repeating: 0, count: 7)
        var done = Array(repeating: 0, count: 7)
        var d = max(l.planted, t.adding(-(AppState.weekdayWindow - 1)))
        while d <= t {
            if l.isComparable(d) && !l.isTravel(d) {
                days[d.weekday] += 1
                if l.isDone(d) { done[d.weekday] += 1 }
            }
            d = d.adding(1)
        }
        guard days.allSatisfy({ $0 >= AppState.weekdayMinDays }) else { return nil }
        var out = [1, 2, 3, 4, 5, 6, 0].map { WeekdayRate(weekday: $0, days: days[$0], done: done[$0], low: false) }
        let rates = out.map(\.rate)
        if let lo = rates.min(), let hi = rates.max(), hi - lo >= AppState.weekdayGap {
            for i in out.indices where out[i].rate <= lo + AppState.weekdayNear { out[i].low = true }
        }
        return out
    }

    /// 每個理由幾次（最近 84 天、有寫理由的）
    func skipCounts(today t: DayKey) -> [SkipCount] {
        skipCounts(ledger(today: t), today: t)
    }

    /// 分析頁「跳過原因」那一列的右邊：「加班 2・出門 1」，最多三個。總數不到門檻不出
    func skipLine(today t: DayKey) -> String? {
        let list = skipCounts(today: t)
        guard list.reduce(0, { $0 + $1.n }) >= Threshold.skipMin else { return nil }
        return list.prefix(3).map { "\($0.reason) \($0.n)" }.joined(separator: "・")
    }
}

extension UsualTime {
    /// 圓圈中間下面那行：「早上」（跟 text 同一套說法）
    var dayPart: String { String(text.split(separator: " ").first ?? "") }

    /// 圓圈中間那個大字：「7 點」
    var hourLabel: String {
        let parts = text.split(separator: " ")
        return parts.count >= 2 ? "\(parts[1]) 點" : text
    }

    /// 多半在做的那兩小時，換成一天的比例：0 是半夜 12 點，從頂端順時針
    var clockStart: Double { Double((start + 240) % 1440) / 1440 }
    var clockLength: Double { Double(UsualTime.window) / 1440 }
}
