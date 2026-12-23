import SwiftUI

@main
struct ShujiApp: App {
    @State private var store: Store = {
        let s = Store.makeLive()
        // 買了或退款：小工具的快照跟著重寫
        Purchases.shared.onChange = { full in
            WidgetBridge.write(state: s.state, today: s.today, full: full)
        }
        return s
    }()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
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
                store.settleReminder()
                CheckNotification.reschedule(state: store.state, today: store.today)
                // 完整版：回到前景再問一次 Apple（別台買的、退款）
                Task { await Purchases.shared.refresh() }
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
        }
        Store.live = s
        return s
    }
}
