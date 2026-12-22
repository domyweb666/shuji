import Foundation

// 預估幾天養成。AI 只判難度，天數由這裡填；日期照他自己的紀錄重算。
// 純計算，today 由外面傳進來，測試在 ShujiTests/HabitEstimateTests.swift。

/// 難度 → 天數。數字只放這裡
enum HabitDifficulty: String, Codable {
    case easy, medium, hard

    var days: Int {
        switch self {
        case .easy: return 60
        case .medium: return 66
        case .hard: return 90
        }
    }
}

extension AppState {
    /// 記錄率最低算多少：再少的話日期會跑到很遠，看了只會放棄
    private static let estimateMinRate = 0.4
    private static let estimateWindow = 14

    /// 走到哪：餵了幾天／預估幾天。沒有預估天數（舊的習慣）是 nil
    func estimateProgress(today: DayKey) -> (done: Int, total: Int)? {
        guard let total = habit?.estimatedDays else { return nil }
        return (doneKeys.filter { $0 <= today }.count, total)
    }

    /// 照最近的記錄率，大概哪一天走完。走完了沒有日期（長好沒有看三個訊號）
    func estimateDate(today: DayKey) -> DayKey? {
        guard let h = habit, let p = estimateProgress(today: today) else { return nil }
        let left = p.total - p.done
        guard left > 0 else { return nil }
        // 看今天以前的 14 天（今天還沒過完，不算進來，日期才不會早晚不一樣）
        let window = min(AppState.estimateWindow, max(0, DayKey.days(from: h.planted, to: today)))
        var rate = 1.0
        if window > 0 {
            let start = today.adding(-window)
            let done = doneKeys.filter { $0 >= start && $0 < today }.count
            rate = min(1, max(AppState.estimateMinRate, Double(done) / Double(window)))
        }
        // 減一點點，除得盡的時候不會因為小數誤差多算一天
        return today.adding(Int((Double(left) / rate - 1e-9).rounded(.up)))
    }
}

// MARK: - 田最上面那張：預計幾天、現在第幾天、走到哪（多米 2026-12-10「田要有該習慣預計要幾天，當前幾天的分析」）

/// 田的「預計」卡要的數字和兩句話。純計算，畫面只負責畫
struct FieldEstimate: Equatable {
    /// 種下去的第幾天（種的那天是第 1 天）
    var dayNumber: Int
    /// 餵了幾節
    var done: Int
    /// 預計幾節養成
    var total: Int
    /// 預計天數是種的時候估的；舊的習慣沒有，用一般難度的天數
    var guessed: Bool
    /// 照最近速度大概哪天走完；走完了是 nil
    var finish: DayKey?
    /// 最近 14 天（不含今天）餵了幾天、看了幾天
    var recentDone: Int
    var recentDays: Int

    var progress: Double { total > 0 ? min(1, Double(done) / Double(total)) : 0 }

    /// 現在在哪一段：0 剛種、1 紮根、2 長藤、3 收尾、4 走完
    var stage: Int {
        if done >= total { return 4 }
        if dayNumber <= 7 { return 0 }
        switch progress {
        case ..<0.33: return 1
        case ..<0.66: return 2
        default: return 3
        }
    }

    var stageName: String { ["剛開始養", "還很小", "長大中", "快養成了", "走完預計"][stage] }

    /// 這一段的分析：現在這時候在意什麼
    var stageNote: String {
        switch stage {
        case 0: return "頭一週只求每天出現，做多少不重要。"
        case 1: return "開始會有忘記的日子，漏了就從下一顆再開始，不用補。"
        case 2: return "開始比較不用想了。留意哪個時機最常卡住，換掉它。"
        case 3: return "快變成自動的了。試試看不靠提醒，時機一到會不會自己做。"
        default: return "預計的天數走完了。之後開始四問的分數會說它養成了沒。"
        }
    }

    /// 最近的速度：一句話
    var paceNote: String {
        guard recentDays > 0 else { return "今天是第一天，從這一顆開始算。" }
        let rate = Double(recentDone) / Double(recentDays)
        let head = "最近 \(recentDays) 天餵了 \(recentDone) 天"
        switch rate {
        case 0.85...: return "\(head)，很穩。"
        case 0.5..<0.85: return "\(head)，大部分的日子都有出現。"
        case 0.01..<0.5: return "\(head)。少的時候，最小一步可以再小一點。"
        default: return "\(head)。從今天這一顆再開始就好。"
        }
    }
}

extension AppState {
    /// 田最上面那張卡。沒有在種的是 nil
    func fieldEstimate(today t: DayKey) -> FieldEstimate? {
        guard let h = habit else { return nil }
        let total = h.estimatedDays ?? HabitDifficulty.medium.days
        let done = doneKeys.filter { $0 <= t }.count
        let window = min(AppState.estimateWindow, max(0, DayKey.days(from: h.planted, to: t)))
        let start = t.adding(-window)
        let recent = doneKeys.filter { $0 >= start && $0 < t }.count
        var finish: DayKey? = nil
        if h.estimatedDays != nil {
            finish = estimateDate(today: t)
        } else if done < total {
            var copy = self
            copy.habit?.estimatedDays = total
            finish = copy.estimateDate(today: t)
        }
        return FieldEstimate(dayNumber: max(1, DayKey.days(from: h.planted, to: t) + 1), done: done, total: total,
                             guessed: h.estimatedDays == nil, finish: finish, recentDone: recent, recentDays: window)
    }
}
