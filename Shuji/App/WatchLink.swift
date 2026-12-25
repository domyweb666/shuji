import Foundation
import WatchConnectivity

/// 手機這邊跟手錶講話的地方（docs/完整版買斷-規格.md「3 Apple Watch 按住記錄」）。
/// - 存檔、買了或退款、回到前景：把精簡狀態推給手錶（只留最新一份）
/// - 手錶送來「這天做了」：交給 Store.recordExternal 記，手機這份存檔說了算
/// 資料格式和規則在 WatchShared/WatchSync.swift。沒配對手錶、沒裝手錶 app 的人什麼都不做。
@MainActor
final class WatchLink: NSObject {
    static let shared = WatchLink()

    private static let ackKey = "shuji.watch.acked"
    private var started = false
    /// 打開 app 那一次問過 Apple 買了沒。還沒問完不推，不然買過的人手錶會先閃一下「完整版才有」
    private var asked = false

    /// 開始聽手錶。叫幾次都只做一次
    func start() {
        guard !started, WCSession.isSupported() else { return }
        started = true
        let session = WCSession.default
        session.delegate = self
        session.activate()
        Task { [weak self] in
            await Purchases.shared.ready()
            self?.asked = true
            self?.pushLive()
        }
    }

    /// 把現在的狀態推給手錶。內容跟上次一樣時系統不會重送
    func push(state: AppState, today: DayKey, full: Bool) {
        guard started, asked else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        let box: [String: Any] = WatchState.make(state: state, today: today, full: full, acked: acked).packed()
        guard !box.isEmpty else { return }
        try? session.updateApplicationContext(box)
    }

    /// 用正在跑的那個 Store 推一次
    func pushLive() {
        guard let store = Store.live else { return }
        push(state: store.state, today: store.today, full: Purchases.shared.can(.watch))
    }

    // MARK: 手錶送來的

    private var acked: [String] {
        get { UserDefaults.standard.stringArray(forKey: WatchLink.ackKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: WatchLink.ackKey) }
    }

    private func receive(_ entry: WatchEntry) async {
        // app 可能是被手錶叫醒的，先等問完買了沒
        await Purchases.shared.ready()
        // 沒買、或 Store 還沒起來：不記也不回覆收到，手錶下次連上會再送（最多留 WatchSync.keepDays 天）
        guard Purchases.shared.can(.watch), let store = Store.live else { return }
        // 先記下處理過了，下面存檔時推出去的那份狀態就會帶著
        acked = WatchSync.remember(acked, entry.id)
        // 記的時間是手機收到的這一刻；手錶按下去的時間在 entry.at，Store 現在不收
        if let day = DayKey(entry.day) {
            store.recordExternal(habitId: entry.habit, day: day, source: .watch)
        }
        // 沒記成（那天記過了、牠不在養了）不會存檔，這裡補推一次讓手錶照手機的畫
        push(state: store.state, today: store.today, full: true)
    }
}

extension WatchLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        Task { @MainActor in WatchLink.shared.pushLive() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// 換了一支手錶：重新接上
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    /// 配對了、裝了手錶 app：推一次現在的狀態
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in WatchLink.shared.pushLive() }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        guard let entry = WatchEntry.unpack(userInfo) else { return }
        Task { @MainActor in await WatchLink.shared.receive(entry) }
    }
}

extension WatchState {
    /// 把手機的狀態縮成給手錶的那一份：在養的每一隻，照開始養的先後
    static func make(state all: AppState, today t: DayKey, full: Bool, acked: [String] = []) -> WatchState {
        let pets: [WatchPet] = all.growing.map { h in
            let v: AppState = all.viewing(h.id)
            let status: WatchPet.Status
            if v.justDug != nil || v.letgo != nil {
                status = .rest
            } else if let log = v.log(on: t) {
                status = log.t == .leave ? .skip : .done
            } else {
                status = .open
            }
            let slime: SlimeProfile? = all.slimeProfile(h.id, today: t)
            return WatchPet(id: h.id,
                            line: "如果\(h.trigger)，我就\(v.activeFloor)。",
                            name: slime?.name ?? h.title,
                            kind: slime?.look.kind.rawValue ?? "",
                            egg: slime?.look.stage == .egg,
                            status: status)
        }
        return WatchState(full: full, day: t.string, pets: pets, acked: acked)
    }
}
