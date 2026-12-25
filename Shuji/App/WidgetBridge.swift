import Foundation
import SwiftUI
import WidgetKit

/// app 這邊負責把狀態縮成一份快照寫給小工具，然後叫它重畫。
enum WidgetBridge {
    /// 照主畫面狀態機的順序：挖出來了 → 放手測試 → 今天做了 → 今天請假 → 還沒做
    static func snapshot(state: AppState, today t: DayKey, full: Bool = false, now: Date = Date()) -> WidgetSnapshot {
        WidgetSnapshot.make(state: state, today: t, full: full, now: now)
    }

    /// 上次寫出去的那份。比對時不看 updated（每次都不一樣），內容一樣就不寫、不叫小工具重畫
    private static var last: WidgetSnapshot?

    /// Apple 回答過「買了沒」了沒。剛開起來還沒回答時 Purchases 一律說沒買，
    /// 這段時間照寫的話買過的人的小工具會閃一下鎖卡，所以先沿用上一份快照的 full
    private static var answered = false

    /// 開 Store 的時候叫一次（Store.makeLive）：等 Apple 回答完，照真正的結果重寫一份
    @MainActor
    static func settleFull(_ store: Store) {
        Task { @MainActor in
            await Purchases.shared.ready()
            answered = true
            write(state: store.state, today: store.today, full: Purchases.shared.isFull)
        }
    }

    static func write(state: AppState, today: DayKey, full: Bool) {
        let before: WidgetSnapshot? = last ?? WidgetSnapshot.read()
        let keep: Bool = !answered && before?.full == true
        let snap = snapshot(state: state, today: today, full: full || keep)
        guard let prev = before, sameContent(prev, snap) else {
            if snap.write() {
                last = snap
                WidgetCenter.shared.reloadAllTimelines()
            }
            return
        }
        last = prev
    }

    private static func sameContent(_ a: WidgetSnapshot, _ b: WidgetSnapshot) -> Bool {
        var a = a
        a.updated = b.updated
        return a == b
    }
}

// MARK: - 小工具上按的「做了」

extension Store {
    /// 小工具上按的那幾筆（Shared/WidgetPending.swift）讀進來，記進存檔，來源標 widget。
    /// app 回前景、開 Store 的時候叫（ShujiApp.swift）。同一隻同一天已經有紀錄的不會再記（Store.recordExternal）。
    /// 回傳真的記了幾筆
    @discardableResult
    func takeWidgetPending(from url: URL? = WidgetPending.url()) -> Int {
        let list: [WidgetPending] = WidgetPending.read(from: url)
        guard !list.isEmpty else { return 0 }
        // 先從檔案拿掉再記：記的時候會重寫快照，小工具那邊才不會把同一筆算兩次
        WidgetPending.remove(list, url: url)
        var added = 0
        for entry in list {
            guard let day = DayKey(entry.day) else { continue }
            // 記的時間是 app 讀到的這一刻；小工具上按下去的時間在 entry.at，Store.recordExternal 現在不收
            if recordExternal(habitId: entry.habit, day: day, source: .widget) { added += 1 }
        }
        // 一筆都沒記（app 裡已經記過了）：快照沒變不會重畫，自己叫一次，小工具才不會停在疊過的樣子
        if added == 0 { WidgetCenter.shared.reloadAllTimelines() }
        return added
    }
}

// MARK: - 點小工具的鎖卡開付費頁

/// 接小工具的連結（WidgetLink，shuji://paywall?from=widget）：沒買完整版就開付費頁。
/// 掛在 RootView 最外面一次就好
struct WidgetLinkHost: ViewModifier {
    @Environment(Store.self) private var store
    @State private var paywall: FullFeature? = nil

    func body(content: Content) -> some View {
        content
            .onOpenURL { url in open(url) }
            .sheet(item: $paywall) { feature in
                PaywallSheet(from: feature)
            }
    }

    private func open(_ url: URL) {
        guard let raw = WidgetLink.paywallFrom(url) else { return }
        let feature: FullFeature = FullFeature(rawValue: raw) ?? .widget
        Task { @MainActor in
            // 剛被小工具叫起來還沒問完 Apple 的話等一下，買過的人才不會看到付費頁
            if !Purchases.shared.can(feature) { await Purchases.shared.ready() }
            if Purchases.shared.can(feature) {
                // 已經買了，是小工具手上的快照舊了：重寫一份
                WidgetBridge.write(state: store.state, today: store.today, full: Purchases.shared.isFull)
                return
            }
            paywall = feature
        }
    }
}
