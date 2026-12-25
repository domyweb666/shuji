import SwiftUI

@main
struct ShujiApp: App {
    @State private var store: Store = {
        let s = Store.makeLive()
        // 買了或退款：小工具的快照跟著重寫
        Purchases.shared.onChange = { full in
            WidgetBridge.write(state: s.state, today: s.today, full: full)
            WatchLink.shared.push(state: s.state, today: s.today, full: full)
        }
        // 健康 App：已經交給它記的種類先掛上去，系統在背景叫醒 app 時才收得到（沒有就不碰）
        HealthReader.shared.launched(s)
        return s
    }()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                // 點小工具的「小工具在完整版裡」：開付費頁（WidgetBridge.swift）
                .modifier(WidgetLinkHost())
                .environment(store)
                // 打開時問一次支援對話有沒有新回覆（還沒送過訊息就不連網）
                .task {
                    await SupportChatSetup.refreshUnread()
                }
                // 更新提示：更新後第一次打開跳「新功能」，再在背景查 App Store 有沒有新版本（一天一次，回到前景不查）
                .task {
                    await UpdateNoticeSetup.launched(freshInstall: store.state.isFirstRun)
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                // 回到前景重算「今天」（凌晨四點換日），順便把收工檢查排到對的那天
                store.refreshToday()
                // 小工具上按的「做了」讀進來，今天頁才會是做完的樣子
                store.takeWidgetPending()
                store.settleReminder()
                CheckNotification.reschedule(state: store.state, today: store.today)
                // 手錶：換日之後推一次新的一天
                WatchLink.shared.pushLive()
                // 完整版：回到前景再問一次 Apple（別台買的、退款）
                Task { await Purchases.shared.refresh() }
                // 健康 App 幫忙記：補算最近 7 天（沒有習慣交給它就不做）
                Task { await HealthReader.shared.foreground(store) }
                // 支援對話：問一次有沒有新回覆，設定頁那一列才會亮
                Task {
                    await SupportChatSetup.refreshUnread()
                }
            } else if phase == .background {
                // 存檔在背景佇列寫，進背景前等它寫完，被系統收掉也不掉資料
                Store.flush()
                // 下次打開重新算「這次打開最多跳一張」
                store.endOpen()
            }
        }
    }
}

extension Store {
    /// 開一個接好存檔副作用的 Store（重排收工提醒、寫小工具），並設成 live。
    /// app 啟動和「記一節」捷徑（app 沒在跑時）共用，捷徑記的那一節才會馬上更新小工具和提醒。
    @MainActor
    static func makeLive() -> Store {
        let s = Store()
        s.onSaved = { state, today in
            CheckNotification.reschedule(state: state, today: today)
            WidgetBridge.write(state: state, today: today, full: Purchases.shared.isFull)
            WatchLink.shared.push(state: state, today: today, full: Purchases.shared.can(.watch))
        }
        Store.live = s
        // 小工具：等 Apple 回答完買了沒，再照真正的結果寫快照（之前先沿用上一份，買過的人不會閃鎖卡）
        WidgetBridge.settleFull(s)
        // 小工具上按的「做了」：一開起來就讀進來（app 沒在跑時被 Siri 叫起來也一樣）
        s.takeWidgetPending()
        // 手錶：開始聽它送來的紀錄（沒配對手錶的手機什麼都不做）
        WatchLink.shared.start()
        return s
    }
}
