import SwiftUI
import UIKit
import VeggieKit

/// 三頁：田｜今天｜設定。下面是 iOS 內建的分頁列（2026-12-10 從懸浮膠囊換回來）。
/// 從沒種過（第一次用）才是整頁的首次設定；收起最後一個之後三頁照舊在，今天頁換成空狀態（03 第 1 項）。
struct RootView: View {
    @Environment(Store.self) private var store
    /// 自動跳出來的那一張
    @State private var ask: AutoAsk? = nil
    @Environment(\.scenePhase) private var scenePhase
    private static let minute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private static let tabs: [(title: String, icon: String)] = [
        (title: "田", icon: "chart.bar"),
        (title: "今天", icon: "sun.max"),
        (title: "設定", icon: "gearshape"),
    ]

    /// 分頁列在不在：第一次用（首次設定）和推進第二層時不在
    private var tabBarShown: Bool { !store.state.isFirstRun && store.route.isEmpty }

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $store.route) {
            tabs(page: $store.page)
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                        .toolbar(.visible, for: .navigationBar)
                        .navigationBarTitleDisplayMode(.inline)
                }
        }
        .overlay(alignment: .bottom) {
            if let text = store.toast {
                ToastView(text: text, icon: store.toastIcon, action: store.toastAction,
                          perform: { store.tapToastAction() }, close: { store.dismissToast() })
                    .id(store.toastSerial)
                    // 疊在系統分頁列上面一點
                    .padding(.bottom, tabBarShown ? Sz.tabBar : Sp.s8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // 解鎖成就從上面跳一下（要在 veggieStyle 裡面才拿得到顏色）
        .veggieAchievementBanner(store.achievements)
        .tint(Theme.accent)
        .veggieStyle(.shuji)
        .animation(Feel.transition, value: store.toastSerial)
        .animation(Feel.transition, value: store.toast == nil)
        .animation(Feel.transition, value: store.state.isFirstRun)
        .onChange(of: store.toastSerial) { _, _ in announceToast() }
        .onReceive(RootView.minute) { _ in store.refreshToday() }
        .onAppear { Appearance.stored.apply() }
        // 自動問的卡：記好、烤好剝開播完才跳（今天頁記好之後 store.readyToAsk()），每次打開最多一張（03 第 3 項）
        .onChange(of: store.askSignal) { _, _ in presentAsk() }
        .task(id: scenePhase) {
            // 今天已經記好了才打開：沒有地瓜要按，等今天頁畫好就可以問
            guard scenePhase == .active else { return }
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled, store.state.log(on: store.today)?.t == .done else { return }
            presentAsk()
        }
        .sheet(item: $ask) { which in
            AskSheet(ask: which)
        }
    }

    /// 停在今天頁、沒推進第二層才問。這次打開問過了就排下次（Store.takeAsk）
    private func presentAsk() {
        guard ask == nil, store.page == 1, store.route.isEmpty else { return }
        ask = store.takeAsk()
    }

    /// 讀屏開著：提示條念出來（Store 那邊不會自動收）
    private func announceToast() {
        guard UIAccessibility.isVoiceOverRunning, let text = store.toast else { return }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    private func tabs(page: Binding<Int>) -> some View {
        ZStack(alignment: .top) {
            Theme.canvas.ignoresSafeArea()
            if store.state.isFirstRun {
                OnboardingView()
                    .transition(.opacity)
            } else {
                tabView(page: page)
            }
        }
        .overlay(alignment: .top) {
            // 捲上去的字不要疊在時間上
            Theme.canvas.frame(height: 0).background(Theme.canvas.ignoresSafeArea(edges: .top)) // domy-ignore: 只借安全區那一條，自己不佔高
        }
    }

    /// 三頁用 iOS 內建的分頁列（多米 2026-12-10：「改回原來的 iOS 選單」，指最下面那排）。
    /// 原本是自己畫的懸浮膠囊（DomyTabBar）加左右滑；換成系統的就不能左右滑，點下面的分頁換頁
    private func tabView(page: Binding<Int>) -> some View {
        TabView(selection: page) {
            FieldView()
                .tabItem { Label(RootView.tabs[0].title, systemImage: RootView.tabs[0].icon) }
                .tag(0)
            todayTab
                .tabItem { Label(RootView.tabs[1].title, systemImage: RootView.tabs[1].icon) }
                .tag(1)
            SettingsView()
                .tabItem { Label(RootView.tabs[2].title, systemImage: RootView.tabs[2].icon) }
                .tag(2)
        }
        .onChange(of: page.wrappedValue) { _, _ in Haptic.select() }
    }

    /// 今天頁的土要鋪到螢幕最底（分頁列底下也是土），地瓜照舊讓出分頁列的高度
    private var todayTab: some View {
        GeometryReader { geo in
            TodayView()
                .environment(\.domyBottomInset, geo.safeAreaInsets.bottom + Sp.s4)
                .ignoresSafeArea(.container, edges: .bottom)
        }
    }
}

/// 推進去的第二層各畫哪一頁
struct RouteView: View {
    var route: Route
    @Environment(Store.self) private var store

    var body: some View {
        switch route {
        case .sentence: SentenceView()
        case .basket: BasketView().navigationTitle("竹籃")
        case .family: VeggieFamilyView(config: .shuji)
        case .skipReasons: SkipReasonsView().navigationTitle("跳過的理由")
        case .ai: AIHubView()
        case .achievements: VeggieAchievementsView(book: store.achievements)
        }
    }
}
