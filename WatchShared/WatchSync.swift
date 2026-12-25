import Foundation

// 手機和手錶之間傳的東西，還有「待送、去重、誰說了算」的規則。
// 這個資料夾（WatchShared）兩邊都編：手機 app 和手錶 app。只准用 Foundation，
// 不要 import 別的，也不要用到 Shared/ 或 Shuji/ 裡的型別（手錶編不到）。
// 規則全部是純函式，測試在 ShujiTests/WatchSyncTests.swift。
//
// 傳法（WatchConnectivity）：
// - 手機 → 手錶：updateApplicationContext(["state": WatchState 的 JSON])，只留最新一份
// - 手錶 → 手機：transferUserInfo(["entry": WatchEntry 的 JSON])，一筆一包，系統會排隊，沒連線之後補送
// 手機那份存檔說了算：手錶只是先顯示「做了」，手機回覆收到之後就照手機的狀態畫。

/// 手錶上的一隻
struct WatchPet: Codable, Equatable, Identifiable {
    enum Status: String, Codable {
        /// 今天還沒記，可以按
        case open
        case done
        /// 今天跳過了
        case skip
        /// 現在不用記（放手測試中、剛畢業）
        case rest
    }

    /// 習慣編號（Habit.id）
    var id: String
    /// 習慣那一句：「如果…，我就…。」
    var line: String
    /// 畫面上叫牠什麼
    var name: String
    /// 哪一隻：SlimeKind 的 rawValue，手錶拿它挑顏色
    var kind: String
    /// 還是一顆蛋
    var egg: Bool
    var status: Status
}

/// 手機推給手錶的整份狀態
struct WatchState: Codable, Equatable {
    static let key = "state"

    /// 買了完整版沒。沒買手錶不能記
    var full: Bool
    /// 這份算的是哪一天（YYYY-MM-DD，凌晨四點換日）
    var day: String
    /// 在養的每一隻，照開始養的先後
    var pets: [WatchPet]
    /// 手機處理過的那幾筆（WatchEntry.id）。手錶看到就把那筆從待送拿掉
    var acked: [String]

    func packed() -> [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [WatchState.key: data]
    }

    static func unpack(_ box: [String: Any]) -> WatchState? {
        guard let data = box[key] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchState.self, from: data)
    }
}

/// 手錶記的一筆「這天做了」
struct WatchEntry: Codable, Equatable, Identifiable {
    static let key = "entry"

    /// 這一筆自己的編號，手機回覆收到時用
    var id: String
    /// 習慣編號
    var habit: String
    /// 哪一天做的（YYYY-MM-DD，照手錶當時的時間，凌晨四點換日）
    var day: String
    /// 按下去的時間（1970 起算的秒數）
    var at: Double

    func packed() -> [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [WatchEntry.key: data]
    }

    static func unpack(_ box: [String: Any]) -> WatchEntry? {
        guard let data = box[key] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchEntry.self, from: data)
    }
}

enum WatchSync {
    /// 待送最多留幾天。過了就放棄（手機一直沒回覆收到）
    static let keepDays = 7
    /// 手機記得幾筆處理過的編號
    static let ackLimit = 60

    // MARK: 日期

    /// 現在算哪一天。跟手機的 DayKey.today 同一個規則：凌晨四點換日
    static func dayString(now: Date = Date(), calendar: Calendar = .current) -> String {
        let shifted = now.addingTimeInterval(-4 * 3600)
        let c = calendar.dateComponents([.year, .month, .day], from: shifted)
        return String(format: "%04d-%02d-%02d", c.year ?? 1970, c.month ?? 1, c.day ?? 1)
    }

    /// 兩個 YYYY-MM-DD 差幾天（to 減 from）。讀不出來回 nil
    static func days(from: String, to: String) -> Int? {
        guard let a = dayNumber(from), let b = dayNumber(to) else { return nil }
        return b - a
    }

    private static func dayNumber(_ s: String) -> Int? {
        let parts = s.split(separator: "-")
        guard parts.count == 3, let y0 = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              (1...12).contains(m), (1...31).contains(d) else { return nil }
        // 跟 DayKey.days(fromCivil:) 同一個算法
        let y = m <= 2 ? y0 - 1 : y0
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (m + 9) % 12
        let doy = (153 * mp + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    // MARK: 手錶這邊

    /// 手錶畫面上每一隻現在該是什麼樣子。
    /// 1. 手機那份是別天的（換日了手機還沒推新的）：做了、跳過都變回還沒記
    /// 2. 手錶剛記、手機還沒回覆的：先畫成做了
    static func shown(state: WatchState, pending: [WatchEntry], today: String) -> [WatchPet] {
        state.pets.map { pet in
            var p = pet
            if state.day != today, p.status == .done || p.status == .skip { p.status = .open }
            if p.status == .open, pending.contains(where: { $0.habit == p.id && $0.day == today }) {
                p.status = .done
            }
            return p
        }
    }

    /// 這一隻現在能不能按。沒買完整版一律不行
    static func canRecord(_ habit: String, state: WatchState, pending: [WatchEntry], today: String) -> Bool {
        guard state.full else { return false }
        return shown(state: state, pending: pending, today: today).first { $0.id == habit }?.status == .open
    }

    /// 手錶記一筆。能記就回新的那一筆（呼叫的人把它加進待送、交給系統送）；
    /// 不能記（沒買、今天記過了、待送裡已經有同一天同一隻）回 nil
    static func record(_ habit: String, state: WatchState, pending: [WatchEntry], today: String,
                       now: Date = Date(), id: String = UUID().uuidString) -> WatchEntry? {
        guard canRecord(habit, state: state, pending: pending, today: today) else { return nil }
        return WatchEntry(id: id, habit: habit, day: today, at: now.timeIntervalSince1970)
    }

    /// 收到手機的新狀態後整理待送：手機回覆收到的拿掉，放太久的也拿掉
    static func prune(_ pending: [WatchEntry], acked: [String], today: String) -> [WatchEntry] {
        pending.filter { e in
            if acked.contains(e.id) { return false }
            guard let age = days(from: e.day, to: today) else { return false }
            return age <= keepDays
        }
    }

    /// 連上線時要補送哪幾筆：還在待送、系統的佇列裡又沒有的
    static func resend(_ pending: [WatchEntry], queued: [String]) -> [WatchEntry] {
        pending.filter { !queued.contains($0.id) }
    }

    // MARK: 手機這邊

    /// 手機記下「這一筆處理過了」。重複的不加，只留最近的 ackLimit 筆
    static func remember(_ acked: [String], _ id: String) -> [String] {
        guard !acked.contains(id) else { return acked }
        return Array((acked + [id]).suffix(ackLimit))
    }
}
