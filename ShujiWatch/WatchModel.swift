import Foundation
import Observation
import WatchConnectivity

/// 手錶這邊唯一的狀態。手機推來的那份照收，自己只多記一樣：還沒被手機回覆收到的「待送」。
/// 兩樣都放 UserDefaults，手錶沒連上手機、app 被系統收掉再開，畫面都還在。
/// 規則（先顯示做了、去重、什麼時候把待送拿掉）在 WatchShared/WatchSync.swift。
@MainActor
@Observable
final class WatchModel {
    /// 正在跑的那一個，給收訊那邊找（WatchWire 的回呼在背景執行緒，回主執行緒才碰它）
    static weak var live: WatchModel?

    /// 手機最後推來的狀態。從沒收到過是 nil
    private(set) var state: WatchState? = nil
    /// 手錶記了、手機還沒回覆收到的
    private(set) var pending: [WatchEntry] = []
    /// 現在算哪一天（YYYY-MM-DD，凌晨四點換日）
    private(set) var today: String = WatchSync.dayString()

    @ObservationIgnored private let wire = WatchWire()
    /// 這次開 app 已經交給系統送過的那幾筆
    @ObservationIgnored private var sent: Set<String> = []
    private static let stateKey = "watch.state"
    private static let pendingKey = "watch.pending"

    init() {
        #if DEBUG
        // 截圖用的假狀態：不讀存檔、不接手機
        if let fake = WatchModel.sample() {
            state = fake
            return
        }
        #endif
        let savedState: WatchState? = WatchModel.read(WatchModel.stateKey)
        let savedPending: [WatchEntry]? = WatchModel.read(WatchModel.pendingKey)
        state = savedState
        pending = savedPending ?? []
        WatchModel.live = self
        wire.start()
    }

    /// 畫面上的每一隻（手機的狀態蓋上還沒送到的）
    var pets: [WatchPet] {
        guard let state else { return [] }
        return WatchSync.shown(state: state, pending: pending, today: today)
    }

    /// 按滿了：記今天做了。先記在手錶、畫面馬上變，再交給系統送去手機。記成了回 true
    @discardableResult
    func record(_ habit: String) -> Bool {
        today = WatchSync.dayString()
        guard let state,
              let entry = WatchSync.record(habit, state: state, pending: pending, today: today) else { return false }
        pending.append(entry)
        WatchModel.write(pending, WatchModel.pendingKey)
        if wire.send(entry) { sent.insert(entry.id) }
        return true
    }

    /// 手機推了新的狀態
    func apply(_ fresh: WatchState) {
        state = fresh
        WatchModel.write(fresh, WatchModel.stateKey)
        tidy(acked: fresh.acked)
    }

    /// 抬手、連上線：重算今天，收一下手機最新那份，把沒送到的補送
    func wake() {
        if let latest = wire.latest, latest != state {
            apply(latest)
        } else {
            tidy(acked: state?.acked ?? [])
        }
        // 補送：系統佇列裡沒有、這次開 app 也還沒送過的。一筆一次開 app 最多補一次，
        // 手機一直沒回覆（例如退款了）也不會每次抬手都再送
        for entry in WatchSync.resend(pending, queued: wire.queued + Array(sent)) where wire.send(entry) {
            sent.insert(entry.id)
        }
    }

    private func tidy(acked: [String]) {
        today = WatchSync.dayString()
        let kept: [WatchEntry] = WatchSync.prune(pending, acked: acked, today: today)
        guard kept != pending else { return }
        pending = kept
        WatchModel.write(kept, WatchModel.pendingKey)
    }

    // MARK: 截圖用

    #if DEBUG
    /// 雲端的手錶模擬器沒有配對的手機，拿不到狀態。啟動參數帶 `-watchSample locked｜open｜done`
    /// 就直接給一份假的（.github/workflows/ios.yml 的手錶截圖那一步在用）。只有 Debug 建置有
    private static func sample() -> WatchState? {
        let args: [String] = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-watchSample"), i + 1 < args.count else { return nil }
        let kind: String = args[i + 1]
        let done: Bool = kind == "done"
        let pets: [WatchPet] = [
            WatchPet(id: "a", line: "如果起床喝完第一杯水，我就打開檔案寫一句。", name: "紫水晶", kind: "taro",
                     egg: false, status: done ? .done : .open),
            WatchPet(id: "b", line: "如果刷完牙，我就翻開書讀一頁。", name: "琥珀", kind: "honey",
                     egg: true, status: .open),
        ]
        return WatchState(full: kind != "locked", day: WatchSync.dayString(), pets: pets, acked: [])
    }
    #endif

    // MARK: 存

    private static func read<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func write<T: Encodable>(_ value: T, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

/// 跟手機講話的那一層。收到東西就回主執行緒交給 WatchModel
final class WatchWire: NSObject, WCSessionDelegate {
    func start() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    private var ready: Bool { WCSession.default.activationState == .activated }

    /// 交給系統排隊送，交出去了回 true。手機沒連上也沒關係，連上系統會自己補送
    @discardableResult
    func send(_ entry: WatchEntry) -> Bool {
        guard ready else { return false }
        WCSession.default.transferUserInfo(entry.packed())
        return true
    }

    /// 系統佇列裡還沒送到的那幾筆的編號。還沒接上時當成都沒有（接上之後 wake 會再算一次）
    var queued: [String] {
        guard ready else { return [] }
        return WCSession.default.outstandingUserInfoTransfers.compactMap { WatchEntry.unpack($0.userInfo)?.id }
    }

    /// 手機最後推來的那一份（app 沒開的時候推的也拿得到）
    var latest: WatchState? {
        guard ready else { return nil }
        return WatchState.unpack(WCSession.default.receivedApplicationContext)
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        Task { @MainActor in WatchModel.live?.wake() }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        guard let fresh = WatchState.unpack(applicationContext) else { return }
        Task { @MainActor in WatchModel.live?.apply(fresh) }
    }
}
