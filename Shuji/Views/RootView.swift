import SwiftUI
import UIKit
import VeggieKit

/// 三頁：田｜今天｜設定。下面一條懸浮膠囊分頁列，手指也照樣可以左右滑。
/// 從沒種過（第一次用）才是整頁的首次設定；收起最後一個之後三頁照舊在，今天頁換成空狀態（03 第 1 項）。
struct RootView: View {
    @Environment(Store.self) private var store
    @State private var bottomSafe: CGFloat = 0
    /// 畫面上停在哪一頁，跟 store.page 互相同步
    @State private var shown: Int? = 1
    /// 自動跳出來的那一張
    @State private var ask: AutoAsk? = nil
    @Environment(\.scenePhase) private var scenePhase
    private static let minute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private static let tabs: [DomyTabBar.Item] = [
        .init(title: "田", icon: "chart.bar"),
        .init(title: "今天", icon: "sun.max"),
        .init(title: "設定", icon: "gearshape"),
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
                    // 左右對齊懸浮分頁列，底邊離分頁列 8
                    .padding(.bottom, tabBarShown ? Sz.tabBarBottom + Sz.tabBar + Sp.s2 : Sp.s8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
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
                pager(page: page)
            }
        }
        .overlay(alignment: .top) {
            // 捲上去的字不要疊在時間上
            Theme.canvas.frame(height: 0).background(Theme.canvas.ignoresSafeArea(edges: .top)) // domy-ignore: 只借安全區那一條，自己不佔高
        }
        .background {
            // 不算鍵盤，只要手勢條那一段
            GeometryReader { geo in
                Color.clear.onChange(of: geo.safeAreaInsets.bottom, initial: true) { _, v in bottomSafe = v }
            }
            .ignoresSafeArea(.keyboard)
        }
        .overlay(alignment: .bottom) {
            if !store.state.isFirstRun {
                // 田、設定是捲動頁：分頁列底下墊一層漸層，捲上來的字不會從分頁列兩側露出來被切一半。今天頁有土，不墊
                if page.wrappedValue != 1 {
                    LinearGradient(colors: [Theme.canvas.opacity(0), Theme.canvas], startPoint: .top, endPoint: .bottom)
                        .frame(height: Theme.tabBarClearance)
                        .ignoresSafeArea(edges: .bottom)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                DomyTabBar(items: RootView.tabs, selection: page)
                    .padding(.bottom, Sz.tabBarBottom)
                    .ignoresSafeArea(.keyboard)
            }
        }
    }

    /// 左右滑的三頁。不用 TabView(.page)：它的頁面只有安全區那麼高，忽略安全區之後內容會上下置中、標題跑掉，
    /// 模擬器上還看過點分頁列不換頁
    private func pager(page: Binding<Int>) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                pageBox(0, page.wrappedValue) { FieldView() }
                pageBox(1, page.wrappedValue) { TodayView() }
                pageBox(2, page.wrappedValue) { SettingsView() }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $shown)
        // 起始停在中間那頁（今天），不靠 scrollPosition 的起始值
        .defaultScrollAnchor(.center)
        .onAppear { shown = page.wrappedValue }
        .onChange(of: shown) { _, v in
            if let v, v != page.wrappedValue { page.wrappedValue = v }
        }
        .onChange(of: page.wrappedValue) { _, v in
            if shown != v { withAnimation(Feel.transition) { shown = v } }
        }
        .scrollIndicators(.hidden)
        .environment(\.domyBottomInset, Theme.tabBarClearance + bottomSafe)
        // 內容鋪到螢幕最底，土不會在手勢條上面斷掉
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func pageBox<Content: View>(_ tag: Int, _ current: Int, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .containerRelativeFrame(.horizontal)
            .accessibilityHidden(tag != current)
            .id(tag)
    }
}

/// 推進去的第二層各畫哪一頁
struct RouteView: View {
    var route: Route

    var body: some View {
        switch route {
        case .sentence: SentenceView()
        case .basket: BasketView().navigationTitle("竹籃")
        case .family: VeggieFamilyView(config: .shuji)
        case .skipReasons: SkipReasonsView().navigationTitle("跳過的理由")
        case .ai: AIHubView()
        }
    }
}
