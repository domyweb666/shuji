import SwiftUI
import UIKit
import VeggieKit

/// 舊的設定頁。2026-12-25 房間三面牆之後，平常從木櫃的抽屜進（DrawerTray.swift、DrawerPages.swift）；
/// 這一頁留著當保險，Route.settings 還開得到，列跟抽屜那四張頁用同一批小 View（DrawerPages.swift）。
/// 設定（2026-11-25 多米選 A）：四張卡都不放標題，成就（紙卡，2026-12-23 從深色卡改）→ app 專屬 → 一般 → 資料與購買 → 支援與關於 → 頁尾。
/// 列一律是「圖示＋名稱＋右邊的狀態或箭頭」（VeggieKit），不放常駐說明（3-4）。
/// 開關句要打字的欄位收進 SentenceView。
struct SettingsView: View {
    @Environment(Store.self) private var store
    @State private var replanning = false
    private let config = VeggieConfig.shuji

    private var habit: Habit? { store.state.habit }

    var body: some View {
        // 2026-12-22 三頁重排：設定不是一頁了，從齒輪推進來（Route.settings）。
        // 標題由導覽列給（RouteView 的 navigationTitle），這裡不再畫大標；底部也不用讓頁點
        DomyScreen {
            // 成就（設定頁最上面一張紙卡，貼紙一排可以橫滑）
            AchievementsEntry(book: store.achievements,
                              progress: ShujiAchievements.progress(store.state, today: store.today)) {
                store.route.append(.achievements)
            }
            habitSection
            // 完整版 F 包：顯示連續天數、看這一季、以前的回顧（RecordExtras.swift）
            FullExtrasSection()
            generalSection
            // 資料與購買：匯出、匯入、完整版、恢復購買
            DomySection { DrawerDataRows(full: true) }
            // 支援與關於。設定自己就在第二層：往下推用 append，返回才會回到設定
            DomySection { DrawerSupportRows(go: { store.route.append($0) }) }
            #if DEBUG
            // 設定在第二層：載入示範資料、全部清除之前先回到最外面
            DrawerDebugSection(leave: { store.route = [] })
            #endif
            // 更新提示的測試鈕：開發版和 TestFlight 才有，App Store 下載的看不到
            if UpdateNotice.testable {
                UpdateNoticeTestGroup(notice: UpdateNoticeSetup.notice) { store.show(UpdateNoticeText.testCleared) }
            }
            VeggieFooter(config: config, logo: Image("AppLogo")) { store.show($0) }
        }
        // 「重新規劃習慣？」確認框拿掉：舊的等對答「種下去」那一刻才收（Store.plant），中途取消什麼都沒動
        .fullScreenCover(isPresented: $replanning) { ReplanView() }
    }

    // MARK: 這個習慣

    /// 沒有習慣時只留「窗外風景」「跳過的理由」（03 第 1 項改法 4；AI 那列 2026-12-10 拿掉，成就 2026-12-13 移到最上面那張卡）
    private var habitSection: some View {
        DomySection {
            if habit != nil {
                // 右邊不寫習慣名（多米 2026-12-13：紅框那裡不要有字）
                // 設定自己就在第二層：往下推用 append，返回才會回到設定
                DrawerPushRow(icon: "text.quote", title: "我的習慣") { store.route.append(.sentence) }
                RowSep()
                DrawerPushRow(icon: "arrow.triangle.2.circlepath", title: "重新規劃習慣") { replanning = true }
                RowSep()
            }
            DrawerWindowRow { store.route.append(.homeView) }
            RowSep()
            DrawerPushRow(icon: "forward", title: "跳過的理由",
                          value: "\(store.state.settings.skipReasons.count) 個") { store.route.append(.skipReasons) }
            if habit != nil {
                RowSep()
                // 每天提醒與時間（DrawerPages.swift）
                DrawerRemindRows()
            }
            // 史萊姆的開關 2026-12-22 拿掉（史萊姆永遠在）；settings.slimeOn 欄位照樣讀寫
        }
    }

    // MARK: 一般

    private var generalSection: some View {
        DomySection {
            DrawerAppearanceRow()
            RowSep()
            DrawerNotifyRow()
            RowSep()
            DrawerHapticsRow()
            RowSep()
            // 產品更新：關掉就不查 App Store 有沒有新版本、不跳提示
            UpdateNoticeRow(notice: UpdateNoticeSetup.notice)
        }
    }
}

/// 進設定的齒輪：大家頁、紀錄頁標題列右上角各一顆（今天頁右上角是「跳過」，不放）。
/// 圓的小鈕，跟紀錄頁的獎盃同一個樣子
struct SettingsGearButton: View {
    @Environment(Store.self) private var store

    var body: some View {
        Button { store.route = [.settings] } label: {
            Image(systemName: "gearshape")
                .font(Ty.callout.font)
                .foregroundStyle(Theme.ink)
                .frame(width: Sz.touch, height: Sz.touch)
                .background(Theme.paper, in: Circle())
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
