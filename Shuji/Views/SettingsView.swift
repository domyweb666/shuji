import SwiftUI
import UIKit
import VeggieKit

/// 設定（2026-11-25 多米選 A）：四張卡都不放標題，成就（深色卡，2026-12-13）→ app 專屬 → 一般 → 資料與購買 → 支援與關於 → 頁尾。
/// 列一律是「圖示＋名稱＋右邊的狀態或箭頭」（VeggieKit），不放常駐說明（3-4）。
/// 開關句要打字的欄位收進 SentenceView。
struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var sheet: SettingsSheet? = nil
    @State private var confirmWipe = false
    @State private var replanning = false
    @State private var restoring = false
    @AppStorage(Appearance.storageKey) private var appearanceCode = Appearance.system.rawValue
    @AppStorage(VeggieHaptics.storageKey) private var hapticsOn = true
    @AppStorage("shuji.ai.devToken") private var devToken = ""
    @AppStorage("shuji.ai.baseURL") private var aiBaseURL = ""
    /// 多米回了幾則還沒讀，所有回報加起來（App 回到前景時問官網、清單頁撈到時加總，SupportChatUnread 存的）
    @AppStorage(SupportChatSetup.unreadKey) private var supportUnread = 0
    private let purchases = Purchases.shared
    private let config = VeggieConfig.shuji

    enum SettingsSheet: String, Identifiable {
        case export, restore, paywall, mail
        var id: String { rawValue }
    }

    private var habit: Habit? { store.state.habit }

    var body: some View {
        // 2026-12-22 三頁重排：設定不是一頁了，從齒輪推進來（Route.settings）。
        // 標題由導覽列給（RouteView 的 navigationTitle），這裡不再畫大標；底部也不用讓頁點
        DomyScreen {
            // 成就（2026-12-13 多米：照豆鍵，設定頁最上面一張深色卡，貼紙一排可以橫滑）
            AchievementsEntry(book: store.achievements,
                              progress: ShujiAchievements.progress(store.state, today: store.today)) {
                store.route.append(.achievements)
            }
            habitSection
            generalSection
            dataSection
            supportSection
            #if DEBUG
            debugSection
            #endif
            // 更新提示的測試鈕：開發版和 TestFlight 才有，App Store 下載的看不到
            if UpdateNotice.testable {
                UpdateNoticeTestGroup(notice: UpdateNoticeSetup.notice) { store.show(UpdateNoticeText.testCleared) }
            }
            VeggieFooter(config: config, logo: Image("AppLogo")) { store.show($0) }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .export: ExportSheet()
            case .restore: RestoreSheet()
            case .paywall: PaywallSheet()
            case .mail:
                FeedbackMailView(recipient: config.supportEmail ?? "", feedback: Feedback(config: config)) { sheet = nil }
                    .ignoresSafeArea()
            }
        }
        // 「重新規劃習慣？」確認框拿掉：舊的等對答「種下去」那一刻才收（Store.plant），中途取消什麼都沒動
        .fullScreenCover(isPresented: $replanning) { ReplanView() }
        .confirmationDialog("全部清除？", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("清除全部，不可復原", role: .destructive) {
                Haptic.remove()
                // 設定在第二層：清完要回到最外面（首次設定）
                store.route = []
                store.wipe()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("史萊姆、農場、設定都會刪掉。先匯出備份比較穩。")
        } // 只有 Debug 測試區按得到；正式版照原型，不給清
    }

    // MARK: 列

    private func row<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content().padding(.horizontal, Sp.s4)
    }

    private func pushRow(_ icon: String, _ title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            row { VeggieRow(icon: icon, title: title, value: value, accessory: .push) }
        }
        .buttonStyle(DomyRowPressStyle())
    }

    private func toggleRow(_ icon: String, _ title: String, isOn: Binding<Bool>) -> some View {
        row { VeggieToggleRow(icon: icon, title: title, isOn: isOn) }
    }

    private func menuRow<V: Hashable>(_ icon: String, _ title: String, options: [V], selection: Binding<V>,
                                      name: @escaping (V) -> String) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(options, id: \.self) { Text(name($0)).tag($0) }
            }
        } label: {
            // 點了是選單不是下一頁：右邊上下箭頭，不用 ›（改版第 9 項，2-16）
            row {
                HStack(spacing: Sp.s2) {
                    VeggieRow(icon: icon, title: title, value: name(selection.wrappedValue), accessory: .none)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(Ty.caption.font)
                        .foregroundStyle(Theme.fg3)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: 這個習慣

    /// 沒有習慣時只留「窗外風景」「跳過的理由」（03 第 1 項改法 4；AI 那列 2026-12-10 拿掉，成就 2026-12-13 移到最上面那張卡）
    private var habitSection: some View {
        DomySection {
            if let habit {
                // 右邊不寫習慣名（多米 2026-12-13：紅框那裡不要有字）
                // 設定自己就在第二層：往下推用 append，返回才會回到設定
                pushRow("text.quote", "我的習慣") { store.route.append(.sentence) }
                RowSep()
                pushRow("arrow.triangle.2.circlepath", "重新規劃習慣") { replanning = true }
                RowSep()
            }
            pushRow("photo", "窗外風景", value: store.pickedHomeView?.title ?? HomeViewPicker.autoTitle) {
                store.route.append(.homeView)
            }
            RowSep()
            pushRow("forward", "跳過的理由", value: "\(store.state.settings.skipReasons.count) 個") { store.route.append(.skipReasons) }
            if habit != nil {
                RowSep()
                toggleRow("alarm", "每天提醒", isOn: Binding(get: { store.state.settings.check }, set: { setCheck($0) }))
                if store.state.settings.check {
                    RowSep()
                    timeRow
                }
            }
            // 史萊姆的開關 2026-12-22 拿掉（史萊姆永遠在）；settings.slimeOn 欄位照樣讀寫
            // 原本最後一列是「AI」，多米 2026-12-10 拿掉（AI 的建議混在我的習慣的選項裡，
            // 連電腦從對話規劃的「⋯」進得去）；之後換成「成就」，2026-12-13 成就改成最上面那張卡
        }
    }

    private var timeRow: some View {
        row {
            HStack(spacing: Sp.s3) {
                // 空的 24 圖示欄，字跟上面幾列對齊在 52（9 改法 7）
                Color.clear
                    .frame(width: Sp.s6, height: Sp.s6)
                    .accessibilityHidden(true)
                Text("時間").domyType(Ty.body).foregroundStyle(Theme.fg)
                Spacer()
                DatePicker("時間", selection: checkTimeBinding, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .tint(Theme.accent)
            }
            .frame(minHeight: Sz.row)
        }
    }

    private var checkTimeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: store.state.settings.checkHour,
                                      minute: store.state.settings.checkMinute,
                                      second: 0, of: Date()) ?? Date()
            },
            set: { d in
                let c = Calendar.current.dateComponents([.hour, .minute], from: d)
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
        let s = store
        Task {
            let ok = await CheckNotification.requestAuthorization()
            guard !ok else { return }
            s.setReminder(false)
            s.show("通知沒有開", icon: "bell.slash", action: "打開設定") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        }
    }

    // MARK: 一般

    private var generalSection: some View {
        DomySection {
            menuRow("circle.lefthalf.filled", VeggieText.appearance, options: Appearance.allCases.map(\.rawValue),
                    selection: $appearanceCode,
                    name: { (Appearance(rawValue: $0) ?? .system).title })
                .onChange(of: appearanceCode) { _, _ in Appearance.stored.apply() }
            RowSep()
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                row { VeggieRow(icon: "bell", title: VeggieText.notifications, accessory: .external) }
            }
            .buttonStyle(DomyRowPressStyle())
            RowSep()
            toggleRow("iphone.radiowaves.left.and.right", VeggieText.haptics, isOn: $hapticsOn)
            RowSep()
            // 產品更新：關掉就不查 App Store 有沒有新版本、不跳提示
            UpdateNoticeRow(notice: UpdateNoticeSetup.notice)
        }
    }

    // MARK: 資料與購買

    private var dataSection: some View {
        DomySection {
            pushRow("square.and.arrow.up", VeggieText.exportData) { sheet = .export }
            RowSep()
            pushRow("square.and.arrow.down", VeggieText.importData) { sheet = .restore }
            RowSep()
            pushRow("star.circle", "完整版", value: purchases.isFull ? "已購買" : purchases.product?.displayPrice) { sheet = .paywall }
            RowSep()
            Button { Task { await restore() } } label: {
                row { VeggieRow(icon: "arrow.clockwise", title: VeggieText.restore) }
            }
            .buttonStyle(DomyRowPressStyle())
            .disabled(restoring)
        }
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

    // MARK: 支援與關於

    /// 評分、分享要有 Apple ID 才出現（還沒上架，分享出去也找不到）。
    /// 支援對話放第一列，寄信的「意見回饋」留在它下面；有未讀時右邊寫「1 則新回覆」
    private var supportSection: some View {
        DomySection {
            if SupportChatSetup.config != nil {
                pushRow("bubble.left", SupportChatText.title,
                        value: supportUnread > 0 ? SupportChatText.unreadBadge(supportUnread) : nil) {
                    store.route.append(.support)
                }
                RowSep()
            }
            Button { writeFeedback() } label: {
                row { VeggieRow(icon: "envelope", title: VeggieText.feedback, accessory: .push) }
            }
            .buttonStyle(DomyRowPressStyle())
            if let url = config.writeReviewURL {
                RowSep()
                Link(destination: url) {
                    row { VeggieRow(icon: "star", title: VeggieText.rate, accessory: .external) }
                }
                .buttonStyle(.plain)
                RowSep()
                ShareLink(item: config.shareText) {
                    row { VeggieRow(icon: "square.and.arrow.up", title: VeggieText.share, accessory: .external) }
                }
                .buttonStyle(.plain)
            }
            aboutRows
        }
    }

    @ViewBuilder
    private var aboutRows: some View {
        if !VeggieApp.others(excluding: config.slug).isEmpty {
            RowSep()
            pushRow("square.grid.2x2", VeggieText.family) { store.route.append(.family) }
        }
        if let url = config.privacyURL {
            RowSep()
            Link(destination: url) {
                row { VeggieRow(icon: "hand.raised", title: VeggieText.privacy, accessory: .external) }
            }
            .buttonStyle(.plain)
        }
    }

    private func writeFeedback() {
        if Feedback.canUseMailSheet {
            sheet = .mail
            return
        }
        guard let address = config.supportEmail, let url = Feedback(config: config).mailtoURL(to: address) else { return }
        openURL(url) { accepted in
            if !accepted { store.show("這支手機沒有可以寄信的 app") }
        }
    }

    // MARK: 測試區（正式版沒有）

    #if DEBUG
    private var debugSection: some View {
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
                // 設定在第二層：載入後回今天頁
                store.route = []
                store.loadDemo()
            }
            RowSep()
            RowButton(text: "全部清除", chevron: false, tone: .danger) { confirmWipe = true }
            RowSep()
            DomyToggleRow(label: "假裝買了完整版",
                          isOn: Binding(get: { purchases.debugFull }, set: { purchases.debugFull = $0 }))
            RowSep()
            debugField("AI 伺服器網址（空白用 Info.plist 的）", text: $aiBaseURL)
            RowSep()
            debugField("開發用通行碼（模擬器沒有 App Attest）", text: $devToken)
        }
    }

    private func debugField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            Eyebrow(label)
            TextField("", text: text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(.system(Ty.footnote.textStyle, design: .monospaced))
                .foregroundStyle(Theme.fg)
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s3)
    }
    #endif
}

/// 進設定的齒輪：農場頁、紀錄頁標題列右上角各一顆（今天頁右上角是「跳過」，不放）。
/// 圓的小鈕，跟紀錄頁的獎盃同一個樣子
struct SettingsGearButton: View {
    @Environment(Store.self) private var store

    var body: some View {
        Button { store.route = [.settings] } label: {
            Image(systemName: "gearshape")
                .font(Ty.callout.font)
                .foregroundStyle(Theme.fg)
                .frame(width: Sz.touch, height: Sz.touch)
                .background(Theme.surface, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("設定")
    }
}

/// 設定 → 我的習慣最底一區：「加一個習慣」「收起這個習慣」。不管養幾個都在這裡（5 改法 1）；
/// 兩個以上時今天頁切換選單多一份捷徑。收起不問、直接收，提示條給「復原」（1 改法 2）
struct HabitManageSection: View {
    @Environment(Store.self) private var store
    @State private var adding = false
    @State private var paywall = false

    var body: some View {
        DomySection {
            RowButton(text: HabitSwitcher.addTitle(canAdd: store.canAddHabit, full: Purchases.shared.isFull),
                      value: HabitSwitcher.addSub(canAdd: store.canAddHabit, full: Purchases.shared.isFull),
                      chevron: false, tone: .action,
                      disabled: !store.canAddHabit && Purchases.shared.isFull) {
                if store.canAddHabit { adding = true } else if !Purchases.shared.isFull { paywall = true }
            }
            if store.state.habit != nil {
                RowSep()
                RowButton(text: "收起這個習慣", chevron: false, tone: .danger) {
                    // 收起之後這一頁沒有對象了：先回設定（設定在第二層；不是從設定進來的就整個收掉）
                    let back: [Route] = store.route.contains(.settings) ? [.settings] : []
                    store.route = back
                    store.shelveHabit()
                }
            }
        }
        .fullScreenCover(isPresented: $adding) { AddHabitView() }
        .sheet(isPresented: $paywall) { PaywallSheet() }
    }
}
