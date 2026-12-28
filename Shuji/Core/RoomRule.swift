import Foundation

// 房間三面牆（docs/房間三面牆-規格.md 第三節）：房間裡每樣東西要畫成什麼樣，從紀錄算出來。
// 全部是純函式，today 由外面傳進來；不存任何東西，也不改原本的算法（畢業三訊號、連續天數、回顧週都只讀）。
// 測試在 ShujiTests/RoomRuleTests.swift。

/// 窗台上那根蠟燭（連續天數）
enum RoomCandle: Equatable {
    /// 沒買完整版：不亮，點了講「連續天數在完整版」
    case locked
    /// 設定裡關掉了：不亮，點了講「連續天數關著」
    case off
    /// 開著但現在是 0 天（或沒有在養的）：不亮
    case out
    /// 亮著，連著幾天
    case lit(Int)

    /// 畫面上亮不亮
    var isLit: Bool {
        if case .lit = self { return true }
        return false
    }
}

/// 月曆牆那一疊信裡的一封
enum RoomLetter: Identifiable, Equatable {
    /// 年度回顧（12/20 到隔年 1/31 才有，放最上面）
    case year(YearReview)
    /// 看過的一週週報
    case week(ReviewedWeek)
    /// 看這一季（現在看的那一隻養滿一季才有）；帶的是習慣編號
    case season(String)
    /// 以前的年度回顧，帶的是哪一年
    case pastYear(Int)

    var id: String {
        switch self {
        case .year(let r): return "year-\(r.year)"
        case .week(let w): return "week-\(w.id)"
        case .season(let habit): return "season-\(habit)"
        case .pastYear(let y): return "past-\(y)"
        }
    }

    /// 信封上的大字
    var title: String {
        switch self {
        case .year(let r): return YearReviewWords.title(r.year)
        case .week(let w): return "第 \(w.number) 週"
        case .season: return SeasonWords.title
        case .pastYear(let y): return YearReviewWords.title(y)
        }
    }

    /// 大字下面那一句
    var line: String {
        switch self {
        case .year: return YearReviewWords.cardSub
        case .week(let w): return RoomRule.weekLine(w.done)
        case .season: return SeasonWords.entry
        case .pastYear: return YearReviewWords.past
        }
    }
}

enum RoomRule {
    /// 地瓜罐最多幾顆（一週七天）
    static let jarFull: Int = 7
    /// 草帽一共幾步
    static let hatFull: Int = 8
    /// 草帽裡四問次數最多算幾步
    static let hatReviews: Int = 6
    /// 軟木板幾格（兩列）；牆矮只放一列時是 corkRow
    static let corkSlots: Int = 6
    static let corkRow: Int = 3
    /// 櫃門上最多幾張貼紙（原本窗台木櫃的兩扇門；`doorStickers` 沒給 limit 時用這個）
    static let doorSlots: Int = 6
    /// 架子牆矮櫃那扇小櫃門露幾張；放不下（iPhone SE）露幾張
    static let shelfDoorSlots: Int = 3
    static let shelfDoorSlotsTight: Int = 2

    /// 窗台上擺不擺這三樣（2026-12-27 多米：窗台不要擺太多東西，只留牠和墊布）。
    /// 要擺回來把這裡改成 true 就好，圖和畫法都還在（HomeScene、SillProps、HomeWindow.bell 都看這三個）。
    /// 風鈴收起來的時候，彈出去也不會撞到它（HomeWindow.bellSpot 是 nil）。
    /// 地瓜罐也收了：地瓜是按滿當場餵的，不存罐子；長到哪看木櫃上那條成長條（GrowRule.swift）。
    /// 「連著 N 天」原本在蠟燭、後來接在罐子那一句後面，現在寫在月曆牆「這個月 N 天」下面（FieldView.monthHeader）
    static let sillCandle: Bool = false
    static let sillChime: Bool = false
    static let sillJar: Bool = false

    /// 木架上一個位子多寬：在養的、蛋、畢業的、小東西（擺飾與紀念品）
    static let seatRaising: CGFloat = 112
    static let seatEgg: CGFloat = 72
    static let seatGraduate: CGFloat = 84
    static let seatThing: CGFloat = 56
    /// 木架上兩個位子中間隔多少（跟 RoomShelf 排的一樣）
    static let seatGap: CGFloat = 8

    // MARK: 字

    /// 信封上那一句、點罐子的提示條：「這週做了 3 天。」／「這週做了 3 天」
    static func weekLine(_ done: Int) -> String { "這週做了 \(max(0, done)) 天。" }
    static func jarLine(_ drops: Int) -> String {
        drops > 0 ? "這週做了 \(drops) 天" : "這週還沒有地瓜"
    }

    /// 罐子擺著、蠟燭沒擺的時候點罐子講的：後面接「連著 12 天」（streak 給 `streakLine(today:full:)`，沒有就只講罐子那一句）
    static func jarLine(_ drops: Int, streak: String?) -> String {
        guard let streak else { return jarLine(drops) }
        return jarLine(drops) + "，" + streak
    }

    /// 便條大卡「今天跳過」右邊的小字：連著的天數不會因為跳過斷掉。蠟燭沒擺就不提蠟燭
    static var skipNote: String { sillCandle ? "蠟燭不會熄" : "連著的天數不會斷" }

    /// 點草帽的提示條，不給數字。nil（沒在養、還是蛋）沒有話
    static func hatLine(_ done: Double?) -> String? {
        guard let done else { return nil }
        if done >= 1 { return "草帽編好了。" }
        return done >= 0.5 ? "牠長大那天要戴的草帽，編到一半。" : "牠長大那天要戴的草帽，剛起頭。"
    }

    // MARK: 草帽

    /// 草帽編了幾步，滿分 8：四問做過幾次（最多算 6）、四問那個訊號過了加 1、另外兩個訊號過一個加 1。
    /// 8 步正好就是 sg.grown（跟畢業判定同一條）
    static func hatSteps(_ sg: AppState.Signals) -> Int {
        var steps: Int = min(max(0, sg.n), hatReviews)
        if sg.s1 { steps += 1 }
        if sg.s2 || sg.s3 { steps += 1 }
        return min(hatFull, steps)
    }

    // MARK: 櫃門貼紙

    /// 櫃門上貼哪幾張：拿到的成就照日期新到舊，取前 limit 個 id。同一刻拿到的照 id 排，每次算都一樣
    static func doorStickers(unlocked: [String: Date], limit: Int = RoomRule.doorSlots) -> [String] {
        let sorted: [(key: String, value: Date)] = unlocked.sorted { a, b in
            if a.value != b.value { return a.value > b.value }
            return a.key < b.key
        }
        return Array(sorted.prefix(max(0, limit)).map { $0.key })
    }

    // MARK: 軟木板

    /// 軟木板釘哪幾張：照拿到的先後取最後 slots 張，不足的補 nil（空圖釘）。回傳的長度一定是 slots
    static func corkboard(_ cards: [Postcard], slots: Int = RoomRule.corkSlots) -> [Postcard?] {
        let n: Int = max(0, slots)
        var out: [Postcard?] = Array(cards.suffix(n)).map { Optional($0) }
        while out.count < n { out.append(nil) }
        return out
    }

    /// 這張是不是「新」的：拿到的那一天才掛（去的隔天）
    static func isNew(_ card: Postcard, today: DayKey) -> Bool {
        card.day.adding(1) == today
    }

    // MARK: 木架分層

    /// 一排位子怎麼分層：照順序往右排，排不下就換下一層。回傳每一層放的是第幾個（widths 的索引）。
    /// limit 是一層能排多寬（牆寬 − 56）；比一層還寬的那一個自己佔一層。空的回空陣列
    static func shelfRows(widths: [CGFloat], limit: CGFloat, gap: CGFloat = RoomRule.seatGap) -> [[Int]] {
        var rows: [[Int]] = []
        var row: [Int] = []
        var used: CGFloat = 0
        for (i, w) in widths.enumerated() {
            let next: CGFloat = row.isEmpty ? w : used + gap + w
            if !row.isEmpty && next > limit {
                rows.append(row)
                row = [i]
                used = w
            } else {
                row.append(i)
                used = next
            }
        }
        if !row.isEmpty { rows.append(row) }
        return rows
    }
}

extension AppState {
    /// 地瓜罐裡幾顆（0…7）：這個回顧週做了幾天。今天是回顧日就算到今天為止的七天；
    /// 回顧日隔天起算新的一週（所以隔天歸零）。沒有在養的是 0
    func jarDrops(today t: DayKey) -> Int {
        guard habit != nil else { return 0 }
        let last: DayKey = lastReviewDay(today: t)
        let end: DayKey = last == t ? t : last.adding(7)
        let done: Int = ledger(today: t).week(end: end).done
        return min(RoomRule.jarFull, max(0, done))
    }

    /// 蠟燭。full：完整版能不能用連續天數（`Purchases.shared.can(.streak)`）
    func candle(today t: DayKey, full: Bool) -> RoomCandle {
        guard full else { return .locked }
        guard settings.streakOn else { return .off }
        guard let n: Int = streak(today: t), n > 0 else { return .out }
        return .lit(n)
    }

    /// 草帽編到幾成（0…1）。沒有在養的、還是蛋（一天都還沒做）是 nil，只畫空鉤子。
    /// 等於 1 正好就是 signals(today:).grown；訊號退回去，草帽會少一圈
    func hatProgress(today t: DayKey) -> Double? {
        guard habit != nil else { return nil }
        guard SlimeRule.stage(nodes: ledger(today: t).doneDays.count) != .egg else { return nil }
        let steps: Int = RoomRule.hatSteps(signals(today: t))
        return Double(steps) / Double(RoomRule.hatFull)
    }

    /// 架上今天才出現的紀念品：今天有、昨天還沒有的
    func newKeepsakes(today t: DayKey) -> [Keepsake] {
        let before: Set<Keepsake> = Set(keepsakes(today: t.adding(-1)))
        return keepsakes(today: t).filter { !before.contains($0) }
    }

    /// 月曆牆那一疊信，最上面的在最前面：年度回顧（卡還在的那段時間）、看過的週報（新到舊）、
    /// 看這一季（養滿一季才有）、以前的年度回顧（新到舊）
    func letters(today t: DayKey) -> [RoomLetter] {
        var out: [RoomLetter] = []
        if let year: YearReview = yearCard(today: t) { out.append(.year(year)) }
        for week in reviewedWeeks(today: t) { out.append(.week(week)) }
        if let id: String = habitID, seasonReady(id, today: t) { out.append(.season(id)) }
        for y in pastReviewYears(today: t) { out.append(.pastYear(y)) }
        return out
    }
}
