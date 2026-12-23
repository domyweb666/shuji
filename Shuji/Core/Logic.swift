import Foundation

// 原型 index.html「計算」區的對應，改成從 v2 的紀錄讀。全部是純函式，today 由外面傳進來，方便測試。
// 「漏掉」「回來」「連漏」的定義照 .analytics/05-指標字典.md 的共用定義（C1 到 C11）。

/// 開始四問的間隔
enum ReviewRule {
    /// 上次四問離回顧日滿幾天，這週才再問。回顧日過了三天內都能答，最晚答的那次離下個回顧日剛好 4 天，
    /// 所以不能比 4 大；大了，回顧日固定不做的人會變成兩週問一次，永遠畢不了業（docs/史萊姆-數值模擬.md）
    static let gap = 4
}

extension AppState {
    // MARK: 目前這個習慣的紀錄（讀出來的，不存）

    var habitID: String? { habit?.id }

    /// 現在同時在養的全部，照種下去的先後排（切換選單用）
    var growing: [Habit] {
        ((habit.map { [$0] } ?? []) + others).sorted { ($0.planted, $0.id) < ($1.planted, $1.id) }
    }

    /// 某個習慣某天記好了沒（切換選單看別的習慣用；現在這個用 log(on:)）
    func didLog(_ id: String, on k: DayKey) -> Bool {
        records.last(where: { $0.habit == id && $0.isActive && $0.day == k })?.kind == .done
    }

    /// 從沒種過：只有這時候整個畫面是首次設定。收起最後一個之後不算，今天頁是空狀態（03 第 1 項）
    var isFirstRun: Bool {
        habit == nil && others.isEmpty && pastHabits.isEmpty && basket.isEmpty && records.isEmpty && justDug == nil
    }

    /// 換成看某個在養的習慣的樣子（不存）。提醒、小工具、Siri 一個一個算用（5-01）。
    /// 換到別的那個時剛挖出來的標記不跟過去（那是現在這個的）
    func viewing(_ id: String) -> AppState {
        guard habit?.id != id, let i = others.firstIndex(where: { $0.id == id }) else { return self }
        var s = self
        let h = s.others.remove(at: i)
        if let current = s.habit { s.others.insert(current, at: i) }
        s.habit = h
        s.justDug = nil
        return s
    }

    /// 今天還能記一節的：在養、今天沒記也沒跳過、沒在放手、不是剛挖出來那個。照種下去的先後
    func loggable(today t: DayKey) -> [Habit] {
        growing.filter { h in
            let v = viewing(h.id)
            return v.justDug == nil && v.letgo == nil && v.log(on: t) == nil
        }
    }

    /// 目前習慣、沒撤銷的每天紀錄
    var activeRecords: [DayRecord] {
        guard let id = habitID else { return [] }
        return records.filter { $0.habit == id && $0.isActive }
    }

    /// 某一天的狀態。同一天有兩筆有效紀錄時，取後面那筆
    var logs: [String: DayLog] {
        var d: [String: DayLog] = [:]
        for r in activeRecords { d[r.day.string] = DayLog(t: r.kind, reason: r.reason) }
        return d
    }

    func log(on k: DayKey) -> DayLog? {
        guard let id = habitID else { return nil }
        guard let r = records.last(where: { $0.habit == id && $0.isActive && $0.day == k }) else { return nil }
        return DayLog(t: r.kind, reason: r.reason)
    }

    /// 做了的日子，由早到晚
    var doneKeys: [DayKey] {
        Array(Set(activeRecords.filter { $0.kind == .done }.map(\.day))).sorted()
    }

    var lastDone: DayKey? { doneKeys.last }

    /// 目前習慣的開始四問，照日期排（同一天照做的順序）
    var weekly: [WeeklyReview] {
        guard let id = habitID else { return [] }
        return reviews.enumerated()
            .filter { $0.element.habit == id }
            .sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }
            .map(\.element)
    }

    var habitMarks: [Mark] {
        guard let id = habitID else { return [] }
        return marks.filter { $0.habit == id }
    }

    /// 壓力週最後一次的回答：nil 還沒回答、false 還沒遇到或那週掉了、true 照做了
    var pressure: Bool? {
        guard let m = habitMarks.last(where: { $0.kind == .pressureYes || $0.kind == .pressureNotYet }) else { return nil }
        return m.kind == .pressureYes
    }

    var pressureDay: DayKey? {
        habitMarks.last(where: { $0.kind == .pressureYes || $0.kind == .pressureNotYet })?.day
    }

    /// 每一次放手測試。end 是結束那天（不含）；進行中是 nil。
    /// 原型轉過來、只有結束沒有開始的，沒有窗口。
    var letgoRuns: [LetGoRun] {
        var runs: [LetGoRun] = []
        var open: Mark? = nil
        for m in habitMarks where m.kind == .letgoStart || m.kind == .letgoEnd {
            if m.kind == .letgoStart {
                // 前一次沒結束又開始（不會發生）：當成在這次開始那天結束
                if let o = open { runs.append(LetGoRun(start: o.day, end: m.day, endMark: nil)) }
                open = m
            } else if let o = open {
                runs.append(LetGoRun(start: o.day, end: m.day, endMark: m))
                open = nil
            }
        }
        if let o = open { runs.append(LetGoRun(start: o.day, end: nil, endMark: nil)) }
        return runs
    }

    /// 放手測試進行中
    var letgo: LetGo? {
        guard let last = habitMarks.last(where: { $0.kind == .letgoStart || $0.kind == .letgoEnd }),
              last.kind == .letgoStart else { return nil }
        return LetGo(start: last.day, prior: last.prior ?? 0)
    }

    /// 最後一次放手測試的結果
    var letgoResult: LetGoResult? {
        guard let end = habitMarks.last(where: { $0.kind == .letgoEnd }) else { return nil }
        let start = letgoRuns.last(where: { $0.endMark?.id == end.id })?.start
        return LetGoResult(recalled: end.recalled, prior: end.prior ?? 0, pass: end.pass ?? false,
                           start: start, end: end.day)
    }

    /// 旅行中：最後一筆旅行紀錄是「開」
    var travel: Bool {
        marks.last(where: { $0.kind == .travelOn || $0.kind == .travelOff })?.kind == .travelOn
    }

    var travelEndedOn: DayKey? {
        marks.last(where: { $0.kind == .travelOff })?.day
    }

    /// 舊資料的「障礙版」併進「不順的時候」（backup）。obstacle 留著不動，原型還讀得到。
    mutating func migrateFields() {
        guard var h = habit else { return }
        if h.backup.isEmpty, !h.obstacle.isEmpty {
            h.backup = h.obstacle
        }
        // 2026-12-10 起：習慣的每一欄一開始就設定好。舊習慣空著的欄位補上預設，填過的不動
        HabitPresets.fillEmpty(&h)
        habit = h
        for i in others.indices { HabitPresets.fillEmpty(&others[i]) }
    }

    /// 一次建好目前習慣的每一天（共用定義）
    func ledger(today t: DayKey) -> Ledger { Ledger(state: self, today: t) }

    // MARK: 回來、漏掉、連漏

    /// 「回來」（M14）：前一天沒有紀錄、不是放手日、不是時區跳過日，而且不是第一節
    func isReturn(_ k: DayKey) -> Bool {
        ledger(today: k).isReturn(k)
    }

    struct Stats: Equatable {
        var nodes: Int
        var ret: Int
        var missed: Int
        var leaves: Int
        var leaveLeft: Int
    }

    func stats(today t: DayKey) -> Stats {
        let l = ledger(today: t)
        let ret = l.doneDays.filter { l.isReturn($0) }.count
        let m = t.monthPrefix
        let leaves = l.byDay.values.filter { $0.kind == .leave && $0.day.monthPrefix == m }.count
        return Stats(nodes: l.doneDays.count, ret: ret, missed: l.missedCount, leaves: leaves,
                     leaveLeft: max(0, settings.leave - leaves))
    }

    /// 昨天往前數，連續幾天漏掉（M13）。遇到放手測試就停。
    func consecutiveMissed(today t: DayKey) -> Int {
        guard habit != nil else { return 0 }
        return ledger(today: t).consecutiveMissed
    }

    // MARK: 週回顧

    /// 今天是週回顧日，而且這週還沒做過
    func needReview(today t: DayKey) -> Bool {
        guard habit != nil, t.weekday == settings.reviewDay else { return false }
        guard let last = weekly.last else { return true }
        return DayKey.days(from: last.date, to: t) >= ReviewRule.gap
    }

    /// 這週的回顧日：今天，或今天之前最近的那一個
    func lastReviewDay(today t: DayKey) -> DayKey {
        let back = ((t.weekday - settings.reviewDay) + 7) % 7
        return t.adding(-back)
    }

    /// 回顧日當天到之後三天內，這週的四問還沒做。回顧日當天的判斷跟 needReview 一樣。
    func reviewPending(today t: DayKey) -> Bool {
        guard habit != nil else { return false }
        let r = lastReviewDay(today: t)
        guard DayKey.days(from: r, to: t) <= 3 else { return false }
        guard let last = weekly.last else { return true }
        return DayKey.days(from: last.date, to: r) >= ReviewRule.gap
    }

    /// 這個回顧週做過開始四問了嗎（跟 reviewPending 同一個判斷：最後一次離回顧日不到 ReviewRule.gap 天）
    func reviewedThisWeek(today t: DayKey) -> Bool {
        guard let last = weekly.last else { return false }
        return DayKey.days(from: last.date, to: lastReviewDay(today: t)) < ReviewRule.gap
    }

    // MARK: 長好了嗎

    struct Signals: Equatable {
        var s1: Bool
        var flatLow: Bool
        var s2: Bool
        var s3: Bool
        var n: Int
        /// S1 的細項：最近一次太久以前（> 14 天）
        var stale: Bool = false
        /// S1 的細項：最近三次橫跨超過 21 天
        var spread: Bool = false
        var passCount: Int { [s1, s2, s3].filter { $0 }.count }
        /// 開始四問那個要過，另外兩個過一個
        var grown: Bool { s1 && (s2 || s3) }
    }

    /// 三個「長好了嗎」訊號（M6）。S1：至少 6 次、最近三次相差 0.5 以內、最近一次平均 4 以上、
    /// 最近一次在 14 天內、三次橫跨 21 天以內（放手的日子不算進去：那兩週本來就不問）
    func signals(today t: DayKey) -> Signals {
        let w = weekly
        var s1 = false
        var flatLow = false
        var stale = false
        var spread = false
        if w.count >= 6 {
            let last3 = Array(w.suffix(3))
            let l = last3.map(\.avg)
            if let hi = l.max(), let lo = l.min(), hi - lo <= 0.5 {
                stale = daysWithoutLetGo(from: last3[2].date, to: t) > 14
                spread = daysWithoutLetGo(from: last3[0].date, to: last3[2].date) > 21
                let flat = !stale && !spread
                s1 = flat && l[2] >= ComebackRule.easeMin
                flatLow = flat && l[2] < 3
            }
        }
        return Signals(s1: s1, flatLow: flatLow, s2: pressure == true, s3: letgoResult?.pass == true,
                       n: w.count, stale: stale, spread: spread)
    }

    /// 兩天之間隔幾天，放手的日子不算
    private func daysWithoutLetGo(from a: DayKey, to b: DayKey) -> Int {
        let l = ledger(today: b)
        var n = 0
        var d = a.adding(1)
        while d <= b {
            if !l.isLetGo(d) { n += 1 }
            d = d.adding(1)
        }
        return n
    }

    /// 打開 app 要自動問什麼（2026-11-24 多米定：四問和長好了嗎都不擺在田，時間到自己跳）。
    /// 種滿一週才開始問；放手中、剛挖出來、停了一陣子都不問。
    /// 漏了還沒問的先問（2026-11-25）。四問：過了週回顧日、這週還沒做。長好了嗎：四問那個過了，
    /// 另外兩個再過一個就問要不要挖；還沒有的話先問壓力週，沒遇到就問要不要放手兩週。
    /// 最後才是提醒要不要關、要不要開回來、竹籃那一句。
    func autoAsk(today t: DayKey) -> AutoAsk? {
        autoAsks(today: t).first
    }

    /// 現在可以問的，照順序。剛問過的由 Store 跳過，往後找下一個
    func autoAsks(today t: DayKey) -> [AutoAsk] {
        guard let h = habit, justDug == nil, letgo == nil, !longAbsence(today: t) else { return [] }
        if pendingGap(today: t) != nil { return [.back] }
        guard DayKey.days(from: h.planted, to: t) >= 7 else { return [] }
        // 四問只在回顧日起三天內問（.analytics/06；1-04）。過了就等下一個回顧日
        if reviewPending(today: t) { return [.review] }
        var out: [AutoAsk] = []
        let sg = signals(today: t)
        // 牠在出遠門：畢業和放手等牠到家再問
        let away = isTraveling(h.id, today: t)
        if sg.grown {
            if !away { out.append(.dig) }
        } else if sg.s1 {
            if pressureDay.map({ DayKey.days(from: $0, to: t) >= AutoAsk.pressure.cooldown }) ?? true {
                out.append(.pressure)
            } else if !away, letgoResult?.end.map({ DayKey.days(from: $0, to: t) >= AutoAsk.letgo.cooldown }) ?? true {
                out.append(.letgo)
            }
        }
        if reminderCanStop(today: t) { out.append(.remindOff) }
        if reminderMayReturn(today: t) { out.append(.remindOn) }
        if basketAsk(today: t) != nil { out.append(.basket) }
        return out
    }

    /// 種到一半就換掉的習慣，最近換掉的排前面（QC-0011）。從 pastHabits 和紀錄讀出來，不另外存。
    /// 挖出來的在竹籃；跟現在種的同一句（種回來了）也不列。
    /// 一天都沒記過的也收（多米 2026-12-09 定）：做了 0 天，換掉那天照下一個種下去那天，沒有就是種下那天。
    var unfinished: [UnfinishedHabit] {
        let dug = Set(basket.compactMap(\.habit))
        // 還在養的（切換選單裡那幾個）不算種到一半
        let growingIDs = Set(others.map(\.id))
        let growingFloors = Set(others.map(\.floor))
        let line = pastHabits + (habit.map { [$0] } ?? [])
        var out: [UnfinishedHabit] = []
        for (i, h) in pastHabits.enumerated() where !dug.contains(h.id) && h.id != habit?.id && h.floor != habit?.floor
            && !growingIDs.contains(h.id) && !growingFloors.contains(h.floor) {
            let days = Set(records.filter { $0.habit == h.id && $0.isActive && $0.kind == .done }.map(\.day))
            let last = days.max() ?? h.planted
            // 下一個種下去那天就是換掉的那天
            let next = i + 1 < line.count ? line[i + 1].planted : last
            out.append(UnfinishedHabit(habit: h, done: days.count, end: max(last, next)))
        }
        return out.reversed()
    }

    /// 放手測試開始前 14 天做了幾天
    func doneInLast14Days(today t: DayKey) -> Int {
        let l = ledger(today: t)
        var n = 0
        for i in 1...14 where l.isDone(t.adding(-i)) { n += 1 }
        return n
    }

    /// 停了超過兩週（M15，習慣書）：上次做了之後過了 14 天以上。放手測試結束那天也當一個起點。
    func longAbsence(today t: DayKey) -> Bool {
        guard log(on: t) == nil, let last = lastDone else { return false }
        var anchor = last
        if let end = letgoResult?.end, end > anchor { anchor = end }
        return DayKey.days(from: anchor, to: t) > 14
    }

    /// 今天該做的最小一步：旅行中換旅行版
    var activeFloor: String {
        guard let h = habit else { return "" }
        if travel, !h.travelFloor.isEmpty { return h.travelFloor }
        return h.floor
    }

    /// 放手測試還剩幾天（14 天制）
    func letgoDaysLeft(today t: DayKey) -> Int? {
        guard let lg = letgo else { return nil }
        return 14 - DayKey.days(from: lg.start, to: t)
    }

    /// 放手測試哪天結束（開始那天加 14 天，跟 letgoDaysLeft 同一個算法）
    var letgoEndDay: DayKey? { letgo.map { $0.start.adding(14) } }

    /// 今天頁放手中第二行：「12月8日結束」（10 第 2 項）
    var letgoEndText: String? { letgoEndDay.map { "\($0.month)月\($0.day)日結束" } }

    /// 收工檢查要不要排（08 安靜規則 6、7）：放手中、剛挖出來不排；連漏 3 天以上先不排，
    /// 今天記了（停的那段就結束了）馬上恢復，排明天那一則
    func checkShouldSchedule(today t: DayKey) -> Bool {
        guard settings.check, habit != nil, letgo == nil, justDug == nil else { return false }
        if log(on: t) != nil { return true }
        return consecutiveMissed(today: t) < 3
    }
}

/// 打開 app 自動跳出來的那一張
enum AutoAsk: String, Identifiable {
    case back, review, dig, pressure, letgo, remindOff, remindOn, basket

    var id: String { rawValue }
    /// 跳過之後隔幾天再問
    var cooldown: Int {
        switch self {
        case .back, .review: return 1
        case .basket: return 7
        case .dig, .pressure, .letgo, .remindOff, .remindOn: return 14
        }
    }

    /// 接在四問後面一起問；提醒、竹籃等下次打開
    var followsReview: Bool { self == .dig || self == .pressure || self == .letgo }
}

/// 種到一半就換掉的習慣
struct UnfinishedHabit: Identifiable, Equatable {
    var habit: Habit
    /// 做了幾天
    var done: Int
    /// 換掉那天
    var end: DayKey
    var id: String { habit.id }
}

/// 一次放手測試
struct LetGoRun: Equatable {
    var start: DayKey
    /// 結束那天（不含）；進行中是 nil
    var end: DayKey?
    var endMark: Mark?
}

/// 目前這個習慣的每一天，一次建好給所有指標用（.analytics/05 共用定義 C2 到 C11）
struct Ledger {
    let planted: DayKey
    let today: DayKey
    /// 有效紀錄（同一天兩筆取後面那筆），key 是 dayNumber
    let byDay: [Int: DayRecord]
    /// 記了一節的日子，由早到晚
    let doneDays: [DayKey]
    /// 放手日的範圍：[start, end)，dayNumber
    let letgoSpans: [(Int, Int)]
    /// 旅行中的範圍：[start, end]，dayNumber
    let travelSpans: [(Int, Int)]
    /// 停頓（C6）：每一段 [a, b]，dayNumber
    let pauses: [(Int, Int)]

    init(state s: AppState, today t: DayKey) {
        today = t
        planted = s.habit?.planted ?? t
        var by: [Int: DayRecord] = [:]
        for r in s.activeRecords { by[r.day.dayNumber] = r }
        byDay = by
        doneDays = by.values.filter { $0.kind == .done }.map(\.day).sorted()

        letgoSpans = s.letgoRuns.map { ($0.start.dayNumber, ($0.end ?? t.adding(1)).dayNumber) }

        var spans: [(Int, Int)] = []
        var on: Int? = nil
        for m in s.marks where m.kind == .travelOn || m.kind == .travelOff {
            if m.kind == .travelOn {
                if on == nil { on = m.day.dayNumber }
            } else if let a = on {
                spans.append((a, max(a, m.day.dayNumber)))
                on = nil
            }
        }
        if let a = on { spans.append((a, max(a, t.dayNumber))) }
        travelSpans = spans

        // 停頓：先找出每一段連續漏掉，再照個人節奏判斷
        var runs: [(Int, Int)] = []
        var start: Int? = nil
        let p = planted.dayNumber
        let end = t.dayNumber - 1
        if p <= end {
            for n in p...end {
                if Ledger.missed(n, by: by, letgo: letgoSpans) {
                    if start == nil { start = n }
                } else if let a = start {
                    runs.append((a, n - 1))
                    start = nil
                }
            }
            if let a = start { runs.append((a, end)) }
        }
        var found: [(Int, Int)] = []
        for (a, b) in runs where a - p >= 14 {
            let before = runs.filter { $0.0 >= a - 28 && $0.1 <= a - 1 }.map { $0.1 - $0.0 + 1 }.max() ?? 0
            let len = b - a + 1
            if len >= max(4, 2 * before) { found.append((a, b)) }
        }
        pauses = found
    }

    // 這幾個是 init 也要用的，寫成靜態

    private static func inSpans(_ n: Int, _ spans: [(Int, Int)]) -> Bool {
        spans.contains { n >= $0.0 && n < $0.1 }
    }

    private static func tzSkip(_ n: Int, by: [Int: DayRecord]) -> Bool {
        guard by[n] == nil, let a = by[n - 1], let b = by[n + 1],
              let za = a.tz, let zb = b.tz else { return false }
        return za != zb
    }

    private static func missed(_ n: Int, by: [Int: DayRecord], letgo: [(Int, Int)]) -> Bool {
        by[n] == nil && !inSpans(n, letgo) && !tzSkip(n, by: by)
    }

    // MARK: 共用定義

    func record(_ d: DayKey) -> DayRecord? { byDay[d.dayNumber] }
    func isDone(_ d: DayKey) -> Bool { byDay[d.dayNumber]?.kind == .done }
    func isLeave(_ d: DayKey) -> Bool { byDay[d.dayNumber]?.kind == .leave }
    func hasRecord(_ d: DayKey) -> Bool { byDay[d.dayNumber] != nil }

    /// C3 放手日
    func isLetGo(_ d: DayKey) -> Bool { Ledger.inSpans(d.dayNumber, letgoSpans) }

    /// C4 時區跳過日
    func isTimezoneSkip(_ d: DayKey) -> Bool { Ledger.tzSkip(d.dayNumber, by: byDay) }

    /// C5 漏掉的一天：種下那天到昨天，沒有紀錄、不是放手日、不是時區跳過日
    func isMissed(_ d: DayKey) -> Bool {
        d >= planted && d < today && Ledger.missed(d.dayNumber, by: byDay, letgo: letgoSpans)
    }

    /// C6 停頓裡的日子
    func inPause(_ d: DayKey) -> Bool {
        pauses.contains { d.dayNumber >= $0.0 && d.dayNumber <= $0.1 }
    }

    /// C11 旅行中的一天
    func isTravel(_ d: DayKey) -> Bool {
        travelSpans.contains { d.dayNumber >= $0.0 && d.dayNumber <= $0.1 }
    }

    /// 種下那天到昨天，漏掉幾天
    var missedCount: Int {
        guard planted < today else { return 0 }
        var n = 0
        var k = planted
        while k < today {
            if isMissed(k) { n += 1 }
            k = k.adding(1)
        }
        return n
    }

    /// M14 回來：前一天沒有紀錄、不是放手日、不是時區跳過日，而且不是第一節
    func isReturn(_ d: DayKey) -> Bool {
        guard let first = doneDays.first, first < d else { return false }
        let p = d.adding(-1)
        return !hasRecord(p) && !isLetGo(p) && !isTimezoneSkip(p)
    }

    /// M13 昨天往前連續漏掉幾天：遇到紀錄、放手日、種下之前就停；時區跳過日略過
    var consecutiveMissed: Int {
        var n = 0
        var k = today.adding(-1)
        while k >= planted {
            if hasRecord(k) || isLetGo(k) { break }
            if isTimezoneSkip(k) {
                k = k.adding(-1)
                continue
            }
            n += 1
            k = k.adding(-1)
        }
        return n
    }

    /// C10 可比較的一天（今天要有紀錄才算）
    func isComparable(_ d: DayKey) -> Bool {
        guard d >= planted, d <= today else { return false }
        if d == today && !hasRecord(d) { return false }
        if isLeave(d) || isLetGo(d) || isTimezoneSkip(d) || inPause(d) { return false }
        return true
    }
}

extension Habit {
    /// 選單、設定、Siri 上的名字：規劃時打的那句；自己填、舊的習慣沒有，用最小一步
    var title: String { name.isEmpty ? floor : name }
}
