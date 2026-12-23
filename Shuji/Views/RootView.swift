import SwiftUI
import UIKit
import VeggieKit

/// 三頁：農場｜今天｜紀錄（2026-12-22 重排，設定收到農場、紀錄右上角的齒輪），左右滑換頁，下面沒有分頁列（多米 2026-12-13：「不用下面選單了，改用左右滑」）。
/// 最下面只留三個小點告訴你在第幾頁。
/// 從沒種過（第一次用）才是整頁的首次設定；收起最後一個之後三頁照舊在，今天頁換成空狀態（03 第 1 項）。
struct RootView: View {
    @Environment(Store.self) private var store
    @State private var bottomSafe: CGFloat = 0
    /// 畫面上停在哪一頁，跟 store.page 互相同步
    @State private var shown: Int? = 1
    /// 自動跳出來的那一張
    @State private var ask: AutoAsk? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme
    private static let minute = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    /// 三頁的名字（小點的讀屏用）
    private static let pageNames: [String] = ["農場", "今天", "紀錄"]

    /// 頁點在不在：第一次用（首次設定）和推進第二層時不在
    private var dotsShown: Bool { !store.state.isFirstRun && store.route.isEmpty }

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
                    // 疊在頁點上面
                    .padding(.bottom, dotsShown ? PageDots.clearance : Sp.s8)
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

    /// 停在今天頁而且牠的家在畫面上：狀態列那一條跟牆同色。條件跟 TodayView.body 走到 content 的一樣
    private var onWall: Bool {
        shown == 1 && !store.state.isFirstRun && store.state.justDug == nil && store.state.habit != nil && !store.showLetGoEnd
    }

    private var topColor: Color { onWall ? Theme.homeWall(scheme) : Theme.canvas }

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
            topColor.frame(height: 0).background(topColor.ignoresSafeArea(edges: .top)) // domy-ignore: 只借安全區那一條，自己不佔高
                .animation(Feel.change, value: onWall)
        }
        .background {
            // 不算鍵盤，只要手勢條那一段
            GeometryReader { geo in
                Color.clear.onChange(of: geo.safeAreaInsets.bottom, initial: true) { _, v in bottomSafe = v }
            }
            .ignoresSafeArea(.keyboard)
        }
        .overlay(alignment: .bottom) {
            if dotsShown {
                PageDots(count: RootView.pageNames.count, names: RootView.pageNames, selection: page)
                    .padding(.bottom, bottomSafe > 0 ? 0 : Sp.s2)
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
            if let v, v != page.wrappedValue {
                page.wrappedValue = v
                Haptic.select()
            }
        }
        .onChange(of: page.wrappedValue) { _, v in
            if shown != v { withAnimation(Feel.transition) { shown = v } }
        }
        .scrollIndicators(.hidden)
        // 底下只讓出頁點那一條
        .environment(\.domyBottomInset, PageDots.height + Sp.s2 + bottomSafe)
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

/// 最下面三個小點：在第幾頁。讀屏是一個可以上下滑調整的元件
struct PageDots: View {
    var count: Int
    var names: [String]
    @Binding var selection: Int

    /// 小點那一條的高度（含上下留白）
    static let height: CGFloat = Sz.touch
    /// 提示條要墊多高才不蓋到小點
    static var clearance: CGFloat { height + Sp.s2 }
    private static let dot: CGFloat = 7 // domy-ignore: 頁點大小

    var body: some View {
        HStack(spacing: Sp.s2) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(i == selection ? Theme.fg : Theme.fg.opacity(0.28))
                    .frame(width: PageDots.dot, height: PageDots.dot)
                    .scaleEffect(i == selection ? 1.15 : 1)
            }
        }
        .padding(.horizontal, Sp.s3)
        .padding(.vertical, Sp.s2)
        .background(.ultraThinMaterial, in: Capsule())
        .frame(height: PageDots.height)
        // 只是告訴你在哪一頁，手指照樣滑得到底下的土
        .allowsHitTesting(false)
        .animation(Feel.change, value: selection)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("頁面")
        .accessibilityValue(names.indices.contains(selection) ? "\(names[selection])，第 \(selection + 1) 頁，共 \(count) 頁" : "")
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: selection = min(count - 1, selection + 1)
            case .decrement: selection = max(0, selection - 1)
            @unknown default: break
            }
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
        // 原本的「全部習慣」收進農場了（2026-12-22 第二批）。Route.basket 留著，畫的是同一頁。
        // 農場現在是第 0 頁，沒有地方再推 .basket／.farm 了，這兩個留著當保險
        case .basket: FarmView()
        case .family: VeggieFamilyView(config: .shuji)
        case .skipReasons: SkipReasonsView().navigationTitle("跳過的理由")
        case .ai: AIHubView()
        case .achievements: VeggieAchievementsView(book: store.achievements)
        case .nursery: NurseryView()
        case .slimeFamily: SlimeFamilyView()
        case .postcards: PostcardsView()
        case .homeView: HomeViewPicker()
        case .farm: FarmView()
        case .settings: SettingsView().navigationTitle("設定")
        case .support:
            // 走 route 推進來，頁點才會藏起來（對話頁最下面是輸入列）；這款 app 沒有浮動分頁列，onChatVisible 不用接
            if let chat = SupportChatSetup.config {
                SupportChatListView(config: chat, style: SupportChatSetup.style)
            }
        }
    }
}
