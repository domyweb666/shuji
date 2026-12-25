import SwiftUI
import UIKit
import VeggieKit

// 抽屜裡的四張頁（docs/房間三面牆-規格.md 第四節「設定頁每一列」、第七節 D 包）：提醒、外觀、匯出還原、支援對話。
// 每一張是一張 SheetFrame 的卡，由 DrawerTray 開。原本設定頁的每一列拆成下面一個一個小 View，
// 舊的設定頁（SettingsView，Route.settings 還開得到）也用同一批，兩邊行為一樣。
//
// 哪一列在哪一張：
// - 提醒：每天提醒、時間（DrawerRemindRows）、通知（DrawerNotifyRow）
// - 外觀：窗外風景（DrawerWindowRow）、顯示連續天數（DrawerStreakRow）、外觀（DrawerAppearanceRow）、觸覺回饋（DrawerHapticsRow）
// - 匯出還原：匯出、匯入、恢復購買（DrawerDataRows）
// - 支援對話：支援對話、意見回饋、評分、分享、其他 app、隱私權（DrawerSupportRows）、產品更新（UpdateNoticeRow）、
//   測試區（DrawerDebugSection，Debug 才有）、更新提示測試鈕（UpdateNotice.testable 才有）、頁尾版本（VeggieFooter）

/// 抽屜裡點了哪一張紙卡。前四張各開一頁，「完整版」開付費頁
enum DrawerSheet: String, Identifiable, CaseIterable {
    case remind, look, data, support, paywall

    var id: String { rawValue }

    /// 紙卡上的字，也是那一頁的標題
    var title: String {
        switch self {
        case .remind: return "提醒"
        case .look: return "外觀"
        case .data: return "匯出還原"
        case .support: return SupportChatText.title
        case .paywall: return "完整版"
        }
    }
}

/// 抽屜裡的一頁。
/// go：這一頁上要推進第二層的列（窗外風景、支援對話、其他 app），由開它的人先把卡與抽屜收起來再推。
/// leave：測試區的「載入示範資料」「全部清除」做之前先回到最外面。
struct DrawerPage: View {
    var which: DrawerSheet
    var go: (Route) -> Void
    var leave: () -> Void
    @Environment(Store.self) private var store

    var body: some View {
        // 支援對話那一頁列多（還有測試區與頁尾），給整頁；其他三張照內容高
        SheetFrame(full: which == .support, close: true) {
            SheetTitle(which.title)
            rows
        }
        // 提示條是 RootView 畫的，會被這張卡蓋住：卡上自己再畫一份（恢復購買、通知沒有開、沒有寄信的 app）
        .overlay(alignment: .bottom) { DrawerToast() }
        // 截圖測試直接開這一頁時也拿得到 VeggieKit 的顏色
        .veggieStyle(.shuji)
    }

    @ViewBuilder private var rows: some View {
        switch which {
        case .remind: remind
        case .look: look
        case .data: Card { DrawerDataRows(full: false) }
        case .support: support
        case .paywall: EmptyView()
        }
    }

    /// 沒有在養的時候沒有每天提醒，剩「通知」一列（照舊設定頁的條件）
    private var remind: some View {
        Card {
            if store.state.habit != nil {
                DrawerRemindRows()
                RowSep()
            }
            DrawerNotifyRow()
        }
    }

    private var look: some View {
        Card {
            DrawerWindowRow { go(.homeView) }
            RowSep()
            DrawerStreakRow()
            RowSep()
            DrawerAppearanceRow()
            RowSep()
            DrawerHapticsRow()
        }
    }

    @ViewBuilder private var support: some View {
        Card { DrawerSupportRows(go: go) }
        // 產品更新：關掉就不查 App Store 有沒有新版本、不跳提示
        Card { UpdateNoticeRow(notice: UpdateNoticeSetup.notice) }
        #if DEBUG
        DrawerDebugSection(leave: leave)
        #endif
        // 更新提示的測試鈕：開發版和 TestFlight 才有，App Store 下載的看不到
        if UpdateNotice.testable {
            UpdateNoticeTestGroup(notice: UpdateNoticeSetup.notice) { store.show(UpdateNoticeText.testCleared) }
        }
        VeggieFooter(config: VeggieConfig.shuji, logo: Image("AppLogo")) { store.show($0) }
    }
}

/// 卡上的提示條：跟 RootView 那一條同一句、同一顆鈕，疊在卡的最下面
struct DrawerToast: View {
    @Environment(Store.self) private var store

    var body: some View {
        ZStack {
            if let text = store.toast {
                ToastView(text: text, icon: store.toastIcon, action: store.toastAction,
                          perform: { store.tapToastAction() }, close: { store.dismissToast() })
                    .id(store.toastSerial)
                    .padding(.bottom, Sp.s4)
                    .transition(.opacity)
            }
        }
        .animation(Feel.transition, value: store.toastSerial)
        .animation(Feel.transition, value: store.toast == nil)
    }
}

// MARK: 列的樣子

/// 「圖示＋名稱＋右邊的狀態＋箭頭」的一列，點了往下一層（照舊設定頁的 pushRow）
struct DrawerPushRow: View {
    var icon: String
    var title: String
    var value: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VeggieRow(icon: icon, title: title, value: value, accessory: .push)
                .padding(.horizontal, Sp.s4)
        }
        .buttonStyle(DomyRowPressStyle())
    }
}

/// 「圖示＋名稱＋開關」的一列
struct DrawerSwitchRow: View {
    var icon: String
    var title: String
    var isOn: Binding<Bool>

    var body: some View {
        VeggieToggleRow(icon: icon, title: title, isOn: isOn)
            .padding(.horizontal, Sp.s4)
    }
}

// MARK: 提醒

/// 每天提醒的開關；開著的時候下面多一列時間。外面先確認有在養的習慣才放
struct DrawerRemindRows: View {
    @Environment(Store.self) private var store

    var body: some View {
        let on: Bool = store.state.settings.check
        VStack(spacing: 0) {
            DrawerSwitchRow(icon: "alarm", title: "每天提醒",
                            isOn: Binding(get: { store.state.settings.check }, set: { setCheck($0) }))
            if on {
                RowSep()
                timeRow
            }
        }
    }

    private var timeRow: some View {
        HStack(spacing: Sp.s3) {
            // 空的 24 圖示欄，字跟上面幾列對齊在 52（9 改法 7）
            Color.clear
                .frame(width: Sp.s6, height: Sp.s6)
                .accessibilityHidden(true)
            Text("時間").domyType(Ty.body).foregroundStyle(Theme.fg)
            Spacer()
            DatePicker("時間", selection: timeBinding, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(Theme.accent)
        }
        .frame(minHeight: Sz.row)
        .padding(.horizontal, Sp.s4)
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: store.state.settings.checkHour,
                                      minute: store.state.settings.checkMinute,
                                      second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c: DateComponents = Calendar.current.dateComponents([.hour, .minute], from: d)
                store.updateSettings {
                    $0.checkHour = c.hour ?? 21
                    $0.checkMinute = c.minute ?? 0
                }
            }
        )
    }

    /// 每天提醒（3-03）：開關先停在開、跳系統詢問，被拒才彈回關，提示條給「打開設定」
    private func setCheck(_ on: Bool) {
        if !on {
            store.setReminder(false)
            return
        }
        store.setReminder(true)
        let s: Store = store
        Task {
            let ok: Bool = await CheckNotification.requestAuthorization()
            guard !ok else { return }
            s.setReminder(false)
            s.show("通知沒有開", icon: "bell.slash", action: "打開設定") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
    }
}

/// 通知：開系統設定裡這個 app 那一頁
struct DrawerNotifyRow: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        } label: {
            VeggieRow(icon: "bell", title: VeggieText.notifications, accessory: .external)
                .padding(.horizontal, Sp.s4)
        }
        .buttonStyle(DomyRowPressStyle())
    }
}

// MARK: 外觀

/// 窗外風景：右邊寫現在是哪一扇，點了進 Route.homeView（怎麼進由外面給）
struct DrawerWindowRow: View {
    var action: () -> Void
    @Environment(Store.self) private var store

    var body: some View {
        let now: String = store.pickedHomeView?.title ?? HomeViewPicker.autoTitle
        DrawerPushRow(icon: "photo", title: "窗外風景", value: now, action: action)
    }
}

/// 顯示連續天數：買了是開關；沒買右邊寫「完整版」，點了開付費頁（照 FullExtrasSection 的第一列）
struct DrawerStreakRow: View {
    @Environment(Store.self) private var store
    @State private var paywall: Bool = false
    private let purchases = Purchases.shared

    var body: some View {
        let full: Bool = purchases.can(.streak)
        VStack(spacing: 0) {
            if full {
                DrawerSwitchRow(icon: "flame", title: StreakWords.toggle, isOn: streakOn)
            } else {
                DrawerPushRow(icon: "flame", title: StreakWords.toggle, value: StreakWords.locked) { paywall = true }
            }
        }
        .sheet(isPresented: $paywall) { PaywallSheet(from: .streak) }
    }

    /// 開著的時候剛好退款：顯示成關的，點了開付費頁，開關不動
    private var streakOn: Binding<Bool> {
        Binding(
            get: { purchases.can(.streak) && store.state.settings.streakOn },
            set: { on in
                if purchases.can(.streak) {
                    store.updateSettings { $0.streakOn = on }
                } else {
                    paywall = true
                }
            }
        )
    }
}

/// 外觀（跟系統、淺色、深色）：點了是選單，右邊上下箭頭
struct DrawerAppearanceRow: View {
    @AppStorage(Appearance.storageKey) private var code = Appearance.system.rawValue

    var body: some View {
        Menu {
            Picker(VeggieText.appearance, selection: $code) {
                ForEach(Appearance.allCases, id: \.rawValue) { one in
                    Text(one.title).tag(one.rawValue)
                }
            }
        } label: {
            // 點了是選單不是下一頁：右邊上下箭頭，不用 ›（改版第 9 項，2-16）
            HStack(spacing: Sp.s2) {
                VeggieRow(icon: "circle.lefthalf.filled", title: VeggieText.appearance,
                          value: (Appearance(rawValue: code) ?? .system).title, accessory: .none)
                Image(systemName: "chevron.up.chevron.down")
                    .font(Ty.caption.font)
                    .foregroundStyle(Theme.fg3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Sp.s4)
        }
        .buttonStyle(.plain)
        .onChange(of: code) { _, _ in Appearance.stored.apply() }
    }
}

/// 觸覺回饋的開關
struct DrawerHapticsRow: View {
    @AppStorage(VeggieHaptics.storageKey) private var hapticsOn = true

    var body: some View {
        DrawerSwitchRow(icon: "iphone.radiowaves.left.and.right", title: VeggieText.haptics, isOn: $hapticsOn)
    }
}

// MARK: 匯出還原

/// 匯出、匯入、恢復購買。full: true 時中間多一列「完整版」（舊設定頁才放；抽屜裡「完整版」是自己一張紙卡）
struct DrawerDataRows: View {
    var full: Bool
    @Environment(Store.self) private var store
    @State private var sheet: Which? = nil
    @State private var restoring: Bool = false
    private let purchases = Purchases.shared

    enum Which: String, Identifiable {
        case export, restore, paywall
        var id: String { rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            DrawerPushRow(icon: "square.and.arrow.up", title: VeggieText.exportData) { sheet = .export }
            RowSep()
            DrawerPushRow(icon: "square.and.arrow.down", title: VeggieText.importData) { sheet = .restore }
            RowSep()
            if full {
                paywallRow
                RowSep()
            }
            Button { Task { await restore() } } label: {
                VeggieRow(icon: "arrow.clockwise", title: VeggieText.restore)
                    .padding(.horizontal, Sp.s4)
            }
            .buttonStyle(DomyRowPressStyle())
            .disabled(restoring)
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .export: ExportSheet()
            case .restore: RestoreSheet()
            case .paywall: PaywallSheet()
            }
        }
    }

    private var paywallRow: some View {
        let value: String? = purchases.isFull ? "已購買" : purchases.product?.displayPrice
        return DrawerPushRow(icon: "star.circle", title: "完整版", value: value) { sheet = .paywall }
    }

    private func restore() async {
        restoring = true
        defer { restoring = false }
        let result: Purchases.Restored = await purchases.restore()
        purchases.notice = nil
        switch result {
        case .found: store.show(VeggieText.restored)
        case .nothing: store.show(VeggieText.restoreNothing)
        case .unknown: store.show(VeggieText.restoreFailed)
        case .cancelled: break
        }
    }
}

// MARK: 支援對話

/// 支援與關於那幾列。評分、分享要有 Apple ID 才出現（還沒上架，分享出去也找不到）。
/// 支援對話放第一列，寄信的「意見回饋」留在它下面；有未讀時右邊寫「1 則新回覆」。
/// go：支援對話、其他 app 要推進第二層，怎麼推由外面給
struct DrawerSupportRows: View {
    var go: (Route) -> Void
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var mail: Bool = false
    /// 多米回了幾則還沒讀，所有回報加起來（SupportChatUnread 存的）
    @AppStorage(SupportChatSetup.unreadKey) private var supportUnread = 0
    private let config = VeggieConfig.shuji

    var body: some View {
        VStack(spacing: 0) {
            if SupportChatSetup.config != nil {
                DrawerPushRow(icon: "bubble.left", title: SupportChatText.title,
                              value: supportUnread > 0 ? SupportChatText.unreadBadge(supportUnread) : nil) {
                    go(.support)
                }
                RowSep()
            }
            Button { writeFeedback() } label: {
                VeggieRow(icon: "envelope", title: VeggieText.feedback, accessory: .push)
                    .padding(.horizontal, Sp.s4)
            }
            .buttonStyle(DomyRowPressStyle())
            storeRows
            aboutRows
        }
        .sheet(isPresented: $mail) {
            FeedbackMailView(recipient: config.supportEmail ?? "", feedback: Feedback(config: config)) { mail = false }
                .ignoresSafeArea()
        }
    }

    @ViewBuilder private var storeRows: some View {
        if let url = config.writeReviewURL {
            RowSep()
            Link(destination: url) {
                VeggieRow(icon: "star", title: VeggieText.rate, accessory: .external)
                    .padding(.horizontal, Sp.s4)
            }
            .buttonStyle(.plain)
            RowSep()
            ShareLink(item: config.shareText) {
                VeggieRow(icon: "square.and.arrow.up", title: VeggieText.share, accessory: .external)
                    .padding(.horizontal, Sp.s4)
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var aboutRows: some View {
        if !VeggieApp.others(excluding: config.slug).isEmpty {
            RowSep()
            DrawerPushRow(icon: "square.grid.2x2", title: VeggieText.family) { go(.family) }
        }
        if let url = config.privacyURL {
            RowSep()
            Link(destination: url) {
                VeggieRow(icon: "hand.raised", title: VeggieText.privacy, accessory: .external)
                    .padding(.horizontal, Sp.s4)
            }
            .buttonStyle(.plain)
        }
    }

    private func writeFeedback() {
        if Feedback.canUseMailSheet {
            mail = true
            return
        }
        guard let address = config.supportEmail, let url = Feedback(config: config).mailtoURL(to: address) else { return }
        openURL(url) { accepted in
            if !accepted { store.show("這支手機沒有可以寄信的 app") }
        }
    }
}

// MARK: 測試區（正式版沒有）

#if DEBUG
/// 測試區：往後一天、載入示範資料、全部清除、假裝買了完整版。
/// leave：「載入示範資料」「全部清除」做之前先回到最外面（舊設定頁是清掉 route；抽屜裡還要把卡與抽屜收起來）
struct DrawerDebugSection: View {
    var leave: () -> Void
    @Environment(Store.self) private var store
    @State private var confirmWipe: Bool = false
    private let purchases = Purchases.shared

    var body: some View {
        DomySection(title: "測試區", footer: "原型專用。正式版沒有這一區，也沒有全部清除。") {
            RowLabel(text: "現在是", mini: store.today.long + (store.state.dayOffset != 0 ? "（往後 \(store.state.dayOffset) 天）" : ""))
            RowSep()
            RowButton(text: "往後一天", chevron: false, tone: .action) { store.advance(days: 1) }
            RowSep()
            RowButton(text: "往後一週（不記）", chevron: false, tone: .action) { store.advance(days: 7) }
            RowSep()
            RowButton(text: "回到真正的今天", chevron: false, tone: .action) { store.resetOffset() }
            RowSep()
            RowButton(text: "載入示範資料（會蓋掉目前的）", chevron: false, tone: .action) {
                leave()
                store.loadDemo()
            }
            RowSep()
            RowButton(text: "全部清除", chevron: false, tone: .danger) { confirmWipe = true }
            RowSep()
            DomyToggleRow(label: "假裝買了完整版",
                          isOn: Binding(get: { purchases.debugFull }, set: { purchases.debugFull = $0 }))
        }
        .confirmationDialog("全部清除？", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("清除全部，不可復原", role: .destructive) {
                Haptic.remove()
                leave()
                store.wipe()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("史萊姆、紀錄、設定都會刪掉。先匯出備份比較穩。")
        }
    }
}
#endif
