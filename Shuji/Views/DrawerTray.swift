import SwiftUI
import UIKit
import VeggieKit

// 2026-12-28 起沒有地方打開它：抽屜面板改成直接進整頁設定（Route.settings）。先留著，多米確定不要再刪。
//
// 木櫃的抽屜拉出來的那個木盤（docs/房間三面牆-規格.md 第四節「抽屜」、第七節 D 包；畫板 08）。取代原本的設定頁。
// 對外介面（地基定的，不准動）：
//
// 1. `DrawerTray()`，沒有參數。RootView 疊在最上層（分頁膠囊上面、提示條下面），跟整個畫面一樣大。
// 2. 開關是 `RoomState.shared.drawerOpen`：窗台的 CabinetDrawer 設成 true，這一層自己畫、自己收（設回 false）。
//    開著的時候 RootView 會把分頁膠囊藏起來（RoomState.coversTabs）。
// 3. Store 從環境拿。沒開的時候不能擋到後面的點擊，讀屏也不能看到它。
//
// 畫面：整個畫面壓暗 0.3，木盤貼著畫面底從下面滑上來（木櫃就在那裡）。盤裡五張紙卡高 60 排兩欄，「完整版」佔整排；
// 盤的下面是抽屜的面板與銅把手。點暗的地方或把手收起來。
// 是自己疊的層，不是系統的卡：讀屏設成對話框（.isModal），後面的東西點不到。
// 四張頁與裡面的列在 DrawerPages.swift。

/// 木盤自己的尺寸（Domy 代號沒有的那幾個）
private enum DrawerSize {
    /// 一張紙卡多高
    static let card: CGFloat = 60 // domy-ignore: 插畫尺寸
    /// 抽屜面板（把手那一片）多高
    static let front: CGFloat = 60 // domy-ignore: 插畫尺寸
    /// 木盤與面板的框線
    static let line: CGFloat = 3 // domy-ignore: 插畫尺寸
    /// 盤裡最上面那道影子多高
    static let shade: CGFloat = 14 // domy-ignore: 插畫尺寸
    /// 整個畫面壓暗多少
    static let dim: Double = 0.3
}

/// 抽屜拉開的那一層
struct DrawerTray: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 點了哪一張紙卡（開著的那一頁）
    @State private var sheet: DrawerSheet? = nil
    @AppStorage(Appearance.storageKey) private var appearanceCode = Appearance.system.rawValue
    /// 多米回了幾則還沒讀（SupportChatUnread 存的）
    @AppStorage(SupportChatSetup.unreadKey) private var supportUnread = 0
    private let purchases = Purchases.shared

    var body: some View {
        let open: Bool = RoomState.shared.drawerOpen
        let slide: AnyTransition = reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
        ZStack(alignment: .bottom) {
            if open {
                dim
                    .zIndex(0)
                    .transition(.opacity)
            }
            if open {
                DrawerTrayBox(remind: remindValue, look: lookValue, unread: supportUnread, bought: purchases.isFull,
                              pick: { which in sheet = which }, close: { close() })
                    .zIndex(1)
                    .transition(slide)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(Feel.transition, value: open)
        .sheet(item: $sheet) { which in page(which) }
        .onChange(of: open) { _, now in
            // 讀屏：焦點移進抽屜
            if now { UIAccessibility.post(notification: .screenChanged, argument: nil) }
        }
        .onChange(of: store.route.isEmpty) { _, empty in
            // 推進第二層了：抽屜不留在後面
            if !empty { close() }
        }
    }

    /// 壓暗的那一層：鋪到安全區外，點了收起來。讀屏不唸（收起來的動作在木盤上）
    private var dim: some View {
        Theme.shadow.opacity(DrawerSize.dim)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { close() }
            .accessibilityHidden(true)
    }

    /// 「提醒」右邊：有在養、提醒開著才寫時間
    private var remindValue: String? {
        let on: Bool = store.state.settings.check
        guard store.state.habit != nil, on else { return nil }
        let hour: Int = store.state.settings.checkHour
        let minute: Int = store.state.settings.checkMinute
        return String(format: "%02d:%02d", hour, minute)
    }

    /// 「外觀」右邊：跟系統、淺色、深色
    private var lookValue: String {
        (Appearance(rawValue: appearanceCode) ?? .system).title
    }

    @ViewBuilder private func page(_ which: DrawerSheet) -> some View {
        if which == .paywall {
            PaywallSheet()
        } else {
            DrawerPage(which: which, go: { route in go(route) }, leave: { leave() })
        }
    }

    private func close() {
        guard RoomState.shared.drawerOpen else { return }
        Haptic.select()
        RoomState.shared.drawerOpen = false
    }

    /// 頁上要推進第二層的列：卡與抽屜先收起來，再推
    private func go(_ route: Route) {
        sheet = nil
        RoomState.shared.drawerOpen = false
        store.route = [route]
    }

    /// 測試區要回到最外面：卡與抽屜都收起來
    private func leave() {
        sheet = nil
        RoomState.shared.drawerOpen = false
        store.route = []
    }
}

/// 木盤：五張紙卡，下面接抽屜的面板。寬度撐滿給的位子（大螢幕封頂在內容寬）
private struct DrawerTrayBox: View {
    var remind: String?
    var look: String
    var unread: Int
    var bought: Bool
    var pick: (DrawerSheet) -> Void
    var close: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            cards
                .padding(.horizontal, Sp.s3)
            front
                .padding(.horizontal, Sp.s1)
        }
        .frame(maxWidth: Theme.contentMaxWidth)
        .padding(.bottom, Sp.s2)
        // 紙卡高度固定，字級封頂跟木櫃上的按鈕一樣
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        // 自己疊的層：讀屏當成對話框，後面的窗台點不到
        .accessibilityElement(children: .contain)
        .accessibilityLabel("抽屜")
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .accessibilityAction(named: "關上抽屜") { close() }
    }

    /// 盤裡的五張紙卡：兩欄兩列，「完整版」佔整排
    private var cards: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: Rd.sm, topTrailingRadius: Rd.sm, style: .continuous)
        return VStack(spacing: Sp.s3) {
            HStack(spacing: Sp.s3) {
                card(.remind, value: remind)
                card(.look, value: look)
            }
            HStack(spacing: Sp.s3) {
                card(.data, value: nil)
                card(.support, value: nil, badge: unread)
            }
            // 沒買就不寫值；畫面上不出現價格
            card(.paywall, value: bought ? "已購買" : nil)
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s5)
        .frame(maxWidth: .infinity)
        .background(Theme.roomLine, in: shape)
        .overlay(alignment: .top) { shade.clipShape(shape) }
        .overlay(shape.strokeBorder(Theme.roomEdge.opacity(0.7), lineWidth: DrawerSize.line))
    }

    /// 盤裡最上面一道往下淡掉的影子（看起來是凹進去的）
    private var shade: some View {
        LinearGradient(colors: [Theme.roomEdge.opacity(0.45), Theme.roomEdge.opacity(0)],
                       startPoint: .top, endPoint: .bottom)
            .frame(height: DrawerSize.shade)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func card(_ which: DrawerSheet, value: String?, badge: Int = 0) -> some View {
        DrawerPaperCard(title: which.title, value: value, badge: badge) {
            Haptic.select()
            pick(which)
        }
    }

    /// 抽屜的面板：木頭、一支銅把手。點了收起來
    private var front: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        return Button(action: close) {
            RoomBrassBar(size: RoomSize.drawerPull, edge: true)
                .frame(maxWidth: .infinity)
                .frame(height: DrawerSize.front)
                .background {
                    Image("Home-Front")
                        .resizable()
                        .scaledToFill()
                        .brightness(0.06)
                }
                .clipShape(shape)
                .overlay(shape.strokeBorder(Theme.roomEdge.opacity(0.7), lineWidth: DrawerSize.line))
                .contentShape(shape)
                .domyShadow(DomyTokens.Elevation.level2)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("關上抽屜")
    }
}

/// 盤裡的一張紙卡：紙色、高 60，左邊名稱、右邊一個小小的值（或未讀的數字）。底下一道硬邊，像躺在木頭上
private struct DrawerPaperCard: View {
    var title: String
    var value: String?
    var badge: Int
    var action: () -> Void

    /// 讀屏念的值：右邊的字，或「N 則新回覆」
    private var spoken: String {
        if badge > 0 { return SupportChatText.unreadBadge(badge) }
        return value ?? ""
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.md, style: .continuous)
        Button(action: action) {
            HStack(spacing: Sp.s2) {
                Text(title)
                    .font(Ty.headline.font.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                side
            }
            .padding(.horizontal, Sp.s4)
            .frame(maxWidth: .infinity)
            .frame(height: DrawerSize.card)
            // 硬邊只投在底板上，字不投影
            .background { shape.fill(Theme.paper).woodEdge() }
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(title)
        .accessibilityValue(spoken)
    }

    @ViewBuilder private var side: some View {
        if badge > 0 {
            Text("\(badge)")
                .font(Ty.caption.font.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, Sp.s2)
                .frame(minWidth: RoomSize.badge)
                .frame(height: RoomSize.badge)
                .background(Theme.accent, in: Capsule())
                .fixedSize()
        } else if let value {
            Text(value)
                .font(Ty.footnote.font)
                .monospacedDigit()
                .foregroundStyle(Theme.sub)
                .lineLimit(1)
                .fixedSize()
        }
    }
}
