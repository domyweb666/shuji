import Foundation

// 週回顧那一句（docs/完整版-文字草稿.md 第五節）：手機自己算，不連網。
// 看三樣：這週做了幾天、沒做的日子集中在星期幾、跟上週比。句子從固定的幾句裡挑，每一種兩句輪著用。
// 只講做了幾天，不講漏了幾天。純計算，測試在 ShujiTests/WeekRecapTests.swift。

enum WeekRecap {
    struct Input: Equatable {
        /// 這週做了幾天（0 到 7）
        var done: Int
        /// 這週跳過幾天
        var skipped: Int = 0
        /// 上週做了幾天。沒有可以比的上週（剛開始養、上週都在放手）是 nil
        var lastDone: Int? = nil
        /// 沒做的日子集中在星期幾（DayKey.weekday：0 是日、1 是一）。看不出來是空的
        var crowded: [Int] = []
        /// 挑哪一句：同一週每次打開都是同一句，隔週換另一句（用第幾週）
        var variant: Int = 0
    }

    /// 看最近幾週沒做的日子
    static let crowdWeeks = 4
    /// 同一個星期幾要沒做幾次才算
    static let crowdMin = 2

    /// 泡泡裡的那一句（幾句接在一起）
    static func text(_ i: Input) -> String { lines(i).joined() }

    /// 一句一句：做了幾天、集中在星期幾、跟上週比。後兩句沒得講就不出
    static func lines(_ i: Input) -> [String] {
        let n: Int = min(7, max(0, i.done))
        var out: [String] = [count(n, skipped: i.skipped, variant: i.variant)]
        if n < 7, !i.crowded.isEmpty {
            let days: String = weekdayText(i.crowded)
            out.append(pick(["沒做的那幾天，大多是\(days)。", "\(days)比較常空著。"], i.variant))
        }
        // 這週一天都沒有的時候不比
        if n > 0, let last = i.lastDone {
            out.append(compare(n, last: max(0, last), variant: i.variant))
        }
        return out
    }

    private static func count(_ n: Int, skipped: Int, variant: Int) -> String {
        if n >= 7 { return pick(["這週七天都做了。", "這週每一天，牠都吃到果凍。"], variant) }
        if n == 0 {
            // 有跳過就不是「沒有紀錄」
            if skipped > 0 { return "這週先休息，牠還在窗台上。" }
            return pick(["這週沒有紀錄。", "這週先休息，牠還在窗台上。"], variant)
        }
        return pick(["這週做了 \(n) 天。", "這週有 \(n) 天，牠吃到果凍。"], variant)
    }

    private static func compare(_ n: Int, last: Int, variant: Int) -> String {
        if n > last {
            return pick(["比上週多 \(n - last) 天。", "上週 \(last) 天，這週 \(n) 天，多了一點。"], variant)
        }
        if n < last {
            return pick(["比上週少 \(last - n) 天。", "上週 \(last) 天，這週 \(n) 天。"], variant)
        }
        return pick(["跟上週一樣，都是 \(n) 天。", "天數跟上週一樣。"], variant)
    }

    private static func pick(_ choices: [String], _ variant: Int) -> String {
        let count: Int = choices.count
        return choices[((variant % count) + count) % count]
    }

    /// 沒做的日子集中在哪一兩個星期幾：同一個星期幾至少兩次，最多的一兩個加起來佔一半以上才算。
    /// 回傳照星期一到星期日排；看不出來是空的
    static func crowdedDays(_ missed: [DayKey]) -> [Int] {
        guard !missed.isEmpty else { return [] }
        var counts: [Int: Int] = [:]
        for d in missed { counts[d.weekday, default: 0] += 1 }
        let top: [(day: Int, n: Int)] = counts
            .filter { $0.value >= crowdMin }
            .map { (day: $0.key, n: $0.value) }
            .sorted { a, b in a.n != b.n ? a.n > b.n : order(a.day) < order(b.day) }
        let chosen: [(day: Int, n: Int)] = Array(top.prefix(2))
        let sum: Int = chosen.reduce(0) { $0 + $1.n }
        guard sum > 0, sum * 2 >= missed.count else { return [] }
        return chosen.map { $0.day }.sorted { order($0) < order($1) }
    }

    /// 星期一排最前面、星期日排最後
    private static func order(_ weekday: Int) -> Int { (weekday + 6) % 7 }

    /// 例：[6, 0] →「星期六、日」
    static func weekdayText(_ days: [Int]) -> String {
        let names: [String] = days
            .filter { DayKey.weekNames.indices.contains($0) }
            .map { DayKey.weekNames[$0] }
        return "星期" + names.joined(separator: "、")
    }
}

extension AppState {
    /// 結束在 e 的那一週要講的數字。沒有在養的是 nil
    func weekRecapInput(end e: DayKey, today t: DayKey) -> WeekRecap.Input? {
        guard habit != nil else { return nil }
        let l: Ledger = ledger(today: t)
        let leaves: [WeekLeaf] = l.weekLeaves(end: e)
        let done: Int = leaves.filter { $0.grown }.count
        let skipped: Int = leaves.filter { $0.kind == WeekLeaf.Kind.skip }.count
        let missedNow: Int = leaves.filter { $0.kind == WeekLeaf.Kind.missed }.count
        // 上週：整週都在種下去之後、不是整週放手，才拿來比
        let before: WeekCount = l.week(end: e.adding(-7))
        let lastDone: Int? = (before.partial || before.allLetGo) ? nil : before.done
        // 這週有沒做的日子，才去看最近幾週集中在星期幾
        var crowded: [Int] = []
        if missedNow > 0 {
            var missed: [DayKey] = []
            for week in 0..<WeekRecap.crowdWeeks {
                let past: [WeekLeaf] = l.weekLeaves(end: e.adding(-7 * week))
                missed += past.filter { $0.kind == WeekLeaf.Kind.missed }.map { $0.day }
            }
            crowded = WeekRecap.crowdedDays(missed)
        }
        return WeekRecap.Input(done: done, skipped: skipped, lastDone: lastDone, crowded: crowded,
                               variant: l.weekNumber(end: e))
    }
}
