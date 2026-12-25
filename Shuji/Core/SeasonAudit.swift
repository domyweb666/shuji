import Foundation

// 季稽核（完整版，docs/完整版買斷-規格.md「AI 拿掉」節最後）。手機自己算，不連網、不用 AI。
// 養滿 90 天的那一隻，設定與牠的卡上出現「看這一季」。看最近 90 天（到昨天為止，今天還沒做不會被算成漏掉）。
//
// 四種結果（分母不含跳過、放手、時區換日跳掉的日子）：
// - 做不到 30%：退場或放手，兩顆按鈕都給。這一條最優先（做不到 30% 同時也做不到 50%）。
// - 做不到 50%，而且漏的有一半以上集中在同兩個星期幾：換一個時機，寫出是星期幾。
// - 做了 80% 以上，而且最近 30 天沒有比前面 60 天少：加量。
// - 其他：維持。包含 50% 到 80%、80% 以上但最近變少、30% 到 50% 但漏的日子很平均（規格沒寫這兩種，先當維持）。
//
// 四段字照 docs/完整版-文字草稿.md「三、季稽核」，多米逐字看過前可能改；要改只改 SeasonWords。

enum SeasonRule {
    /// 看最近幾天；也是要養滿幾天才出現
    static let window: Int = 90
    /// 「最近 30 天」
    static let recent: Int = 30
    /// 門檻（百分比）
    static let more: Int = 80
    static let keep: Int = 50
    static let stop: Int = 30
}

/// 建議哪一種
enum SeasonAdvice: Equatable {
    /// 加量
    case more
    /// 維持
    case keep
    /// 換一個時機。裡面是漏得最多的星期幾（0 是星期日），照星期一到星期日排，一個或兩個
    case retime([Int])
    /// 退場或放手
    case stop
}

/// 一季的結果
struct SeasonAudit: Equatable {
    /// 這 90 天做了幾天
    var done: Int
    /// 分母：90 天扣掉跳過、放手、時區換日跳掉的日子
    var days: Int
    var advice: SeasonAdvice
}

extension Ledger {
    /// 這一隻最近 90 天的稽核。還沒養滿 90 天、或這 90 天全是跳過與放手（沒有分母）是 nil
    func seasonAudit() -> SeasonAudit? {
        guard DayKey.days(from: planted, to: today) >= SeasonRule.window else { return nil }
        var done: Int = 0
        var days: Int = 0
        // 最近 30 天、更前面 60 天各自的做了與分母
        var recentDone: Int = 0
        var recentDays: Int = 0
        var earlierDone: Int = 0
        var earlierDays: Int = 0
        /// 每個星期幾漏了幾天，0 是星期日
        var missed: [Int] = Array(repeating: 0, count: 7)

        for i in 1...SeasonRule.window {
            let d: DayKey = today.adding(-i)
            let did: Bool = isDone(d)
            // 跳過、放手、時區換日跳掉的日子不進分母（那天要是有做，照算做了）
            if !did && (isLeave(d) || isLetGo(d) || isTimezoneSkip(d)) { continue }
            days += 1
            if did { done += 1 } else { missed[d.weekday] += 1 }
            if i <= SeasonRule.recent {
                recentDays += 1
                if did { recentDone += 1 }
            } else {
                earlierDays += 1
                if did { earlierDone += 1 }
            }
        }
        guard days > 0 else { return nil }

        let advice: SeasonAdvice
        if done * 100 < SeasonRule.stop * days {
            advice = .stop
        } else if done * 100 < SeasonRule.keep * days {
            let focus: [Int] = Ledger.missedFocus(missed)
            advice = focus.isEmpty ? .keep : .retime(focus)
        } else if done * 100 >= SeasonRule.more * days {
            // 最近 30 天的比例沒有比前面低（交叉相乘，不用小數）。最近 30 天沒有分母就不建議加量
            let steady: Bool = recentDays > 0 && recentDone * earlierDays >= earlierDone * recentDays
            advice = steady ? .more : .keep
        } else {
            advice = .keep
        }
        return SeasonAudit(done: done, days: days, advice: advice)
    }

    /// 漏最多的兩個星期幾加起來有沒有佔一半以上；有就回那一兩個（照星期一到星期日排），沒有回空的
    static func missedFocus(_ missed: [Int]) -> [Int] {
        let total: Int = missed.reduce(0, +)
        guard missed.count == 7, total > 0 else { return [] }
        // 多的在前；一樣多的照星期一到星期日
        let order: [Int] = [1, 2, 3, 4, 5, 6, 0]
        let ranked: [Int] = order.sorted { a, b in
            if missed[a] != missed[b] { return missed[a] > missed[b] }
            return (order.firstIndex(of: a) ?? 0) < (order.firstIndex(of: b) ?? 0)
        }
        let top: [Int] = ranked.prefix(2).filter { missed[$0] > 0 }
        let sum: Int = top.reduce(0) { $0 + missed[$1] }
        guard sum * 2 >= total else { return [] }
        return order.filter { top.contains($0) }
    }
}

extension AppState {
    /// 這一隻現在看不看得到「看這一季」：在養、養滿 90 天、沒在放手、不是剛畢業那一刻，而且算得出結果
    func seasonReady(_ habitID: String, today t: DayKey) -> Bool {
        seasonAudit(habitID, today: t) != nil
    }

    /// 某一隻在養的這一季的結果。不是在養的、還沒養滿 90 天、放手中是 nil
    func seasonAudit(_ habitID: String, today t: DayKey) -> SeasonAudit? {
        guard growing.contains(where: { $0.id == habitID }) else { return nil }
        let v: AppState = viewing(habitID)
        guard v.habit?.id == habitID, v.letgo == nil, v.justDug == nil else { return nil }
        return v.ledger(today: t).seasonAudit()
    }
}

// MARK: - 字（照 docs/完整版-文字草稿.md「三、季稽核」，多米看過前可能改）

enum SeasonWords {
    /// 設定與牠的卡上的入口
    static let entry = "看這一季"
    /// 結果那張卡的標題
    static let title = "這一季"
    /// 沒買的人右邊那兩個字
    static let locked = "完整版"

    /// 「星期二、星期四」
    static func weekdays(_ list: [Int]) -> String {
        list.map { "星期" + DayKey.weekNames[min(6, max(0, $0))] }.joined(separator: "、")
    }

    /// 結果那一段字
    static func text(_ a: SeasonAudit) -> String {
        switch a.advice {
        case .more:
            return "這 90 天你做了 \(a.done) 天，最近一個月也沒有變少。想多做一點的話，最小的一步留著，把平常做的量加一點就好。覺得現在這樣剛好，照舊也可以。"
        case .keep:
            return "這 90 天你做了 \(a.done) 天。現在這樣剛好，什麼都不用改。時機和東西擺的位置都留著。"
        case .retime(let days):
            let w: String = weekdays(days)
            return "這 90 天你做了 \(a.done) 天，沒做的日子大多在\(w)。那幾天原本的時機可能沒出現。幫\(w)換一個時機試試看。"
        case .stop:
            return "這 90 天你做了 \(a.done) 天。這件事現在可能排不進你的日子，很多人都會這樣。可以先放手一陣子，想接再接回來；也可以不養了，把位子留給別的。"
        }
    }

    // 按鈕（草稿只寫了最後兩顆，前三顆是我先擬的）
    static let adjust = "去調整習慣"
    static let retime = "去換時機"
    static let fine = "好"
    static let letgo = "放手"
    static let quit = "不養了"
    /// 做不到三成那一種的第三顆：關掉，什麼都不改
    static let later = "先這樣"
}
