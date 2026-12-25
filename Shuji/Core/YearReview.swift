import Foundation

// 年度回顧（完整版第 8 項，docs/完整版買斷-規格.md）。全部用手機裡的紀錄算，不連網。
// 數字由 AppState.yearReview(year:today:) 一個純函式算成一個 YearReview，畫面只負責畫（Views/YearReviewView.swift）。
//
// ⚠️ 草稿，多米看過前可能改：這個檔最下面 YearReviewWords 裡的每一句（六頁的字、紀錄頁那張卡、設定那一列）
// 都是我先擬的，多米還沒點頭。要改字只改 YearReviewWords 這一處。

/// 什麼時候出、要幾天紀錄
enum YearReviewRule {
    /// 那一年有紀錄的日子不到這個數，不出卡
    static let minDays: Int = 14
    /// 紀錄頁那張卡從 12 月幾號開始出
    static let opensDay: Int = 20

    /// 今天紀錄頁要出哪一年的卡：12/20 到 12/31 是今年，1/1 到 1/31 是去年；其他日子是 nil
    static func cardYear(today t: DayKey) -> Int? {
        if t.month == 12 && t.day >= opensDay { return t.year }
        if t.month == 1 { return t.year - 1 }
        return nil
    }

    /// 已經收進設定「以前的回顧」的最後一年：那一年的卡過了隔年 1/31 才收進去
    static func archivedThrough(today t: DayKey) -> Int {
        t.month >= 2 ? t.year - 1 : t.year - 2
    }
}

/// 這一年養過的一隻
struct YearSlime: Identifiable, Equatable {
    /// 習慣編號
    var id: String
    /// 習慣名
    var title: String
    /// 這一年做了幾天
    var done: Int
    /// 這一年畢業的
    var graduated: Bool
}

/// 一年的數字
struct YearReview: Equatable, Identifiable {
    var year: Int
    var id: Int { year }
    /// 有做的日子：哪一隻做了都算，同一天算一次
    var doneDays: Int
    /// 12 個月各有幾天做了（第 0 格是 1 月）
    var months: [Int]
    /// 給了幾顆果凍：每一隻每一天各算一顆
    var jellies: Int
    /// 有紀錄的日子（做了或跳過），用來判斷夠不夠 14 天
    var recordDays: Int
    /// 這一年養過的（在養的與畢業的，這一年至少做過一天），照開始養的先後
    var slimes: [YearSlime]
    /// 這一年畢業了幾隻
    var graduated: Int
    /// 跳過了幾次
    var skipCount: Int
    /// 每個跳過原因幾次，多的在前；沒寫原因的不列
    var skips: [SkipCount]
    /// 這一年收到的明信片（第一次去的地方），照去的先後
    var places: [Postcard]
    /// 這一年出遠門去過的地方，不重複，照去的先後
    var farPlaces: [HomeView]

    /// 畢業的那幾隻的習慣名
    var graduatedTitles: [String] { slimes.filter(\.graduated).map(\.title) }
}

extension AppState {
    /// 某一年的回顧。那一年有紀錄的日子不到 14 天是 nil。
    /// today：只算到今天為止（還沒過完的年也能看）；明信片照舊是隔天才有
    func yearReview(year: Int, today t: DayKey) -> YearReview? {
        // 每個習慣每一天取最後一筆有效紀錄（跟 Ledger 一樣）
        var last: [String: DayRecord] = [:]
        for r in records where r.isActive && r.day.year == year && r.day <= t {
            last["\(r.habit)/\(r.day.dayNumber)"] = r
        }
        let rows: [DayRecord] = last.values.sorted { ($0.day, $0.habit) < ($1.day, $1.habit) }

        var recordDays = Set<Int>()
        var doneDays = Set<Int>()
        var months: [Int] = Array(repeating: 0, count: 12)
        var perHabit: [String: Int] = [:]
        var jellies: Int = 0
        var skipCount: Int = 0
        var reasons: [String: (n: Int, last: DayKey)] = [:]
        for r in rows {
            recordDays.insert(r.day.dayNumber)
            switch r.kind {
            case .done:
                if doneDays.insert(r.day.dayNumber).inserted, (1...12).contains(r.day.month) {
                    months[r.day.month - 1] += 1
                }
                jellies += 1
                perHabit[r.habit, default: 0] += 1
            case .leave:
                skipCount += 1
                let reason: String = (r.reason ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !reason.isEmpty { reasons[reason] = ((reasons[reason]?.n ?? 0) + 1, r.day) }
            }
        }
        guard recordDays.count >= YearReviewRule.minDays else { return nil }

        // 這一年畢業的（今天之後的不算）
        let dugThisYear: [Potato] = basket.filter { $0.dug.year == year && $0.dug <= t }
        let dugIDs: Set<String> = Set(dugThisYear.compactMap(\.habit))
        let slimes: [YearSlime] = slimeHabits.compactMap { h -> YearSlime? in
            let done: Int = perHabit[h.id] ?? 0
            guard done > 0 else { return nil }
            return YearSlime(id: h.id, title: h.title, done: done, graduated: dugIDs.contains(h.id))
        }

        // 一樣多的取比較近的（跟分析頁的跳過原因同一個排法）
        let skips: [SkipCount] = reasons
            .sorted { ($0.value.n, $0.value.last) > ($1.value.n, $1.value.last) }
            .map { SkipCount(reason: $0.key, n: $0.value.n) }

        let places: [Postcard] = postcards(today: t).filter { $0.day.year == year }
        var far: [HomeView] = []
        for card in farCards(today: t) where card.day.year == year && !far.contains(card.place) {
            far.append(card.place)
        }

        return YearReview(year: year, doneDays: doneDays.count, months: months, jellies: jellies, recordDays: recordDays.count,
                          slimes: slimes, graduated: dugThisYear.count, skipCount: skipCount, skips: skips,
                          places: places, farPlaces: far)
    }

    /// 紀錄頁最上面那張卡要給的那一年（12/20 到隔年 1/31 才有；不到 14 天紀錄也沒有）
    func yearCard(today t: DayKey) -> YearReview? {
        guard let year = YearReviewRule.cardYear(today: t) else { return nil }
        return yearReview(year: year, today: t)
    }

    /// 設定「以前的回顧」列的年份：卡已經下架、而且那一年紀錄夠的，新的在前
    func pastReviewYears(today t: DayKey) -> [Int] {
        let through: Int = YearReviewRule.archivedThrough(today: t)
        var years = Set<Int>()
        for r in records where r.isActive && r.day.year <= through { years.insert(r.day.year) }
        return years.sorted(by: >).filter { yearReview(year: $0, today: t) != nil }
    }
}

// MARK: - 字（草稿，多米看過前可能改）

/// 年度回顧所有的字都在這裡：紀錄頁那張卡、設定那一列、六頁紙卡。
/// 草稿，多米看過前可能改
enum YearReviewWords {
    // 入口
    /// 紀錄頁最上面那張卡、六頁上面的標題、存出去的圖：「你的 2026」
    static func title(_ year: Int) -> String { "你的 \(year)" }
    /// 紀錄頁那張卡第二行
    static let cardSub = "這一年的回顧"
    /// 設定那一列、點進去那張卡的標題
    static let past = "以前的回顧"
    /// 沒買的人右邊那兩個字
    static let locked = "完整版"

    /// 每一頁左上角的小字
    static let captions: [String] = ["這一年", "養過的", "畢業", "跳過", "去過的地方", "總表"]

    // 第 1 頁：這一年做了幾天
    static func daysHead(_ r: YearReview) -> String { "你有 \(r.doneDays) 天做了" }
    static func daysSub(_ r: YearReview) -> String { "一共給了 \(r.jellies) 顆果凍。" }

    // 第 2 頁：養過哪幾隻
    static func raisedHead(_ r: YearReview) -> String {
        r.slimes.isEmpty ? "這一年養的都收起來了" : "這一年你養過 \(r.slimes.count) 隻"
    }
    /// 每一隻下面那行
    static func raisedDays(_ s: YearSlime) -> String { "做了 \(s.done) 天" }

    // 第 3 頁：畢業了幾隻
    static func graduatedHead(_ r: YearReview) -> String {
        r.graduated > 0 ? "\(r.graduated) 隻畢業了" : "牠們都還在長大"
    }
    static func graduatedSub(_ r: YearReview) -> String {
        if r.graduated == 0 { return "畢業不急，慢慢來。" }
        let names: [String] = r.graduatedTitles
        return names.isEmpty ? "牠們都搬到大家頁了。" : names.joined(separator: "、")
    }

    // 第 4 頁：最常跳過的原因
    static func skipHead(_ r: YearReview) -> String {
        if let top = r.skips.first { return "最常跳過是因為「\(top.reason)」" }
        return r.skipCount > 0 ? "跳過了 \(r.skipCount) 次" : "這一年沒有跳過"
    }
    /// 「太累 5 次・太忙 3 次・旅行 1 次」，最多三個
    static func skipSub(_ r: YearReview) -> String {
        if !r.skips.isEmpty {
            return r.skips.prefix(3).map { "\($0.reason) \($0.n) 次" }.joined(separator: "・")
        }
        return r.skipCount > 0 ? "都沒有寫原因。" : "需要休息的時候，跳過一天也可以。"
    }

    // 第 5 頁：牠去過的地方
    static func placesHead(_ r: YearReview) -> String {
        r.places.isEmpty ? "牠今年都待在窗台上" : "牠去過 \(r.places.count) 個地方"
    }
    static func placesSub(_ r: YearReview) -> String {
        if !r.farPlaces.isEmpty {
            return "還出了遠門：" + r.farPlaces.map { FarStories.title($0) }.joined(separator: "、")
        }
        return r.places.isEmpty ? "做完之後可以讓牠出去玩。" : "每一張明信片都是牠帶回來的。"
    }

    // 第 6 頁：總表
    static let statDone = "做了"
    static let statRaised = "養過"
    static let statGraduated = "畢業"
    static let statPlaces = "去過的地方"
    static let unitDays = "天"
    static let unitSlimes = "隻"
    static let unitPlaces = "個"
    /// 總表最下面那一行；沒有寫過原因就不出
    static func summarySkip(_ r: YearReview) -> String? {
        r.skips.first.map { "最常跳過：\($0.reason)" }
    }
    /// 存出去的圖右下角
    static let appName = "習慣史萊姆"
    static let save = "存成圖片"
    static let close = "關掉"

    /// 讀屏念第幾頁
    static func pageSpoken(_ i: Int) -> String { "第 \(i + 1) 頁，共 \(captions.count) 頁" }
}
