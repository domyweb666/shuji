import SwiftUI
import UIKit
import VeggieKit

/// 三頁：大家｜今天｜紀錄（2026-12-22 重排，設定收到大家、紀錄右上角的齒輪），左右滑換頁（多米 2026-12-13：「不用下面選單了，改用左右滑」）。
/// 最下面是一顆紙色膠囊寫「大家／今天／紀錄」，可以點（2026-12-23 介面重新規劃，原本是三個不能點的小點）。三頁的底都是牆色。
/// 從沒種過（第一次用）才是整頁的首次設定；收起最後一個之後三頁照舊在，今天頁換成空狀態（03 第 1 項）。
struct RootView: View {
    @Environment(Store.self) private var store
    @State private var bottomSafe: CGFloat = 0
    /// 畫面上停在哪一頁，跟 store.page 互相同步
    @State private var shown: Int? = 1
    /// 點膠囊跳頁的目的地。跳到隔一頁時會捲過中間那頁，到站之前不把途中的頁寫回 store.page
    @State private var heading: Int? = nil
    /// 自動跳出來的那一張
    @State private var ask: AutoAsk? = nil
    @Environment(\.scenePhase) private var scenePhase
    private static let minute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    /// 三頁的名字（分頁膠囊上的字）
    private static let pageNames: [String] = ["大家", "今天", "紀錄"]

    /// 分頁膠囊在不在：第一次用（首次設定）和推進第二層時不在
    private var tabsShown: Bool { !store.state.isFirstRun && store.route.isEmpty }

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
                    // 疊在分頁膠囊上面，隔 8
                    .padding(.bottom, tabsShown ? PageTabs.toastClearance : Sp.s8)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // 「有新版本」卡片（從上面出來，不蓋地瓜）、更新後第一次打開的「新功能」頁（Shuji/UpdateNotice/）
        .modifier(UpdateNoticeHost(notice: UpdateNoticeSetup.notice, style: UpdateNoticeSetup.style, blocked: noticeBlocked))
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

    /// 「有新版本」卡片先不出現的時候：首次設定、推進第二層（上面是導覽列）、自動問的卡開著、成就正從上面跳出來。
    /// 卡片一出現就記成「提示過」，所以看不到的時候不讓它出現
    private var noticeBlocked: Bool {
        store.state.isFirstRun || !store.route.isEmpty || ask != nil || store.achievements.banner != nil
    }

    /// 停在今天頁、沒推進第二層才問。這次打開問過了就排下次（Store.takeAsk）。
    /// 「新功能」頁開著就不問：一次只跳一個，這張留到下次打開
    private func presentAsk() {
        // 便當還沒挑：挑好了 TodayStage 會再叫一次
        if let id = store.state.habit?.id, store.state.lunchWaiting(id, today: store.today) { return }
        guard ask == nil, !store.postcardOpen, store.page == 1, store.route.isEmpty, UpdateNoticeSetup.notice.whatsNew == nil else { return }
        ask = store.takeAsk()
    }

    /// 讀屏開著：提示條念出來（Store 那邊不會自動收）
    private func announceToast() {
        guard UIAccessibility.isVoiceOverRunning, let text = store.toast else { return }
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    private func tabs(page: Binding<Int>) -> some View {
        ZStack(alignment: .top) {
            Theme.wall.ignoresSafeArea()
            if store.state.isFirstRun {
                OnboardingView()
                    .transition(.opacity)
            } else {
                pager(page: page)
            }
        }
        .overlay(alignment: .top) {
            // 捲上去的字不要疊在時間上：狀態列那一條三頁都是牆色
            Theme.wall.frame(height: 0).background(Theme.wall.ignoresSafeArea(edges: .top)) // domy-ignore: 只借安全區那一條，自己不佔高
        }
        .background {
            // 不算鍵盤，只要手勢條那一段
            GeometryReader { geo in
                Color.clear.onChange(of: geo.safeAreaInsets.bottom, initial: true) { _, v in bottomSafe = v }
            }
            .ignoresSafeArea(.keyboard)
        }
        .overlay(alignment: .bottom) {
            if tabsShown {
                // 底邊離安全區 8
                PageTabs(names: RootView.pageNames, selection: page)
                    .padding(.bottom, Sp.s2)
                    .ignoresSafeArea(.keyboard)
            }
        }
    }

    /// 左右滑的三頁（2026-12-13 從系統分頁列換回來，分頁列整條拿掉）。
    /// 不用 TabView(.page)：它的頁面只有安全區那麼高，忽略安全區之後內容會上下置中、標題跑掉
    private func pager(page: Binding<Int>) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                pageBox(0, page.wrappedValue) { FarmView(paged: true) }
                pageBox(1, page.wrappedValue) { TodayView() }
                pageBox(2, page.wrappedValue) { FieldView() }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $shown)
        // 起始停在中間那頁（今天），不靠 scrollPosition 的起始值
        .defaultScrollAnchor(.center)
        .onAppear { shown = page.wrappedValue }
        .onChange(of: shown) { _, v in
            guard let v, v != page.wrappedValue else { return }
            // 點膠囊跳到隔一頁：途中經過的那頁不算數
            if let goal = heading, v != goal { return }
            page.wrappedValue = v
            Haptic.select()
        }
        .onChange(of: page.wrappedValue) { _, v in
            guard shown != v else { return }
            heading = v
            withAnimation(Feel.transition) { shown = v }
        }
        .task(id: heading) {
            // 捲到站就放手；這段時間手指又滑到別頁的話，照畫面上那頁為準
            guard heading != nil else { return }
            try? await Task.sleep(for: .seconds(0.6))
            guard !Task.isCancelled else { return }
            heading = nil
            if let now = shown, now != page.wrappedValue { page.wrappedValue = now }
        }
        .scrollIndicators(.hidden)
        // 捏著牠的時候不翻頁
        .modifier(SlimeHoldLock())
        // 底下讓出分頁膠囊那一條
        .environment(\.domyBottomInset, PageTabs.clearance + bottomSafe)
        // 內容鋪到螢幕最底，木櫃不會在手勢條上面斷掉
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
    @Environment(Store.self) private var store

    var body: some View {
        switch route {
        case .sentence: SentenceView()
        // 原本的「全部習慣」收進大家頁了（2026-12-22 第二批）。Route.basket 留著，畫的是同一頁。
        // 大家現在是第 0 頁，沒有地方再推 .basket／.farm 了，這兩個留著當保險
        case .basket: FarmView()
        case .family: VeggieFamilyView(config: .shuji)
        case .skipReasons: SkipReasonsView().navigationTitle("跳過的理由")
        // AI 那一頁（連電腦的 Claude）2026-12-25 拿掉，沒有地方再推 .ai。Route.ai 留著當保險，畫設定頁
        case .ai: SettingsView().navigationTitle("設定")
        case .achievements: VeggieAchievementsView(book: store.achievements)
        // 苗圃那一頁（NurseryView）拿掉了（2026-12-23 收尾）：今天頁點牠是彈一張卡，沒有地方推 .nursery。
        // Route.nursery 留著當保險，畫大家頁（在養的那一隻也在上面）
        case .nursery: FarmView()
        case .slimeFamily: SlimeFamilyView()
        case .postcards: PostcardsView()
        case .homeView: HomeViewPicker()
        case .farm: FarmView()
        case .settings: SettingsView().navigationTitle("設定")
        case .support:
            // 走 route 推進來，分頁膠囊才會藏起來（對話頁最下面是輸入列），onChatVisible 不用接
            if let chat = SupportChatSetup.config {
                SupportChatListView(config: chat, style: SupportChatSetup.style)
            }
        }
    }
}
