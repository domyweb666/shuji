import Foundation

// 連續天數（完整版第 7 項，docs/完整版買斷-規格.md）。
// 免費版的底線照舊「不做連續天數」；只有完整版、而且設定裡「顯示連續天數」開著才顯示。
// 只放在紀錄頁大標題下面那一行。今天頁、小工具、通知、成就都不放。
//
// 規則（全部是純函式，today 由外面傳進來）：
// - 連著幾天有做：從今天往回數，做了的日子加一。
// - 跳過（請假）的日子不算斷，也不加一。
// - 放手的日子不算斷；那幾天本來就不記，所以也不會加一（開始放手那天要是先做了，月曆上是做了，這裡也照算）。
// - 時區換日跳掉的那一天不算斷（跟「漏掉」的共用定義 C4 一樣）。
// - 漏掉（沒做也沒跳過）才停。
// - 今天還沒做不算斷：數到昨天為止。
// - 斷了只給新的數字，不寫「斷了」「歸零」「可惜」。

extension Ledger {
    /// 連著幾天有做。今天做了就算進去；今天還沒做、今天跳過，都從昨天往回數
    var streak: Int {
        var n: Int = 0
        var k: DayKey = today
        while k >= planted {
            if isDone(k) {
                n += 1
            } else if isLeave(k) || isLetGo(k) || isTimezoneSkip(k) {
                // 不算斷，也不加一
            } else if k == today {
                // 今天還沒做：不算斷
            } else {
                break
            }
            k = k.adding(-1)
        }
        return n
    }
}

/// 紀錄頁那一行的字
enum StreakWords {
    /// 「連著 12 天」。0 天不寫（那一行整個不出現）
    static func line(_ days: Int) -> String? {
        days >= 1 ? "連著 \(days) 天" : nil
    }

    /// 設定裡那個開關
    static let toggle = "顯示連續天數"
    /// 沒買的人那一列右邊那兩個字
    static let locked = "完整版"
}

extension AppState {
    /// 現在看的這個習慣連著幾天有做；沒有在養的是 nil
    func streak(today t: DayKey) -> Int? {
        guard habit != nil else { return nil }
        return ledger(today: t).streak
    }

    /// 紀錄頁大標題下面那一行。full：買了完整版沒有（`Purchases.shared.can(.streak)`）。
    /// 沒買、設定關掉、沒有在養的、數字是 0，都不出這一行
    func streakLine(today t: DayKey, full: Bool) -> String? {
        guard full, settings.streakOn, let n = streak(today: t) else { return nil }
        return StreakWords.line(n)
    }
}
