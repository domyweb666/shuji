import SwiftUI
import VeggieKit

// 完整版 F 包在別的頁上露出來的小東西（docs/完整版買斷-規格.md 第 7、8 項與季稽核）：
// - RecordStreakLine：紀錄頁大標題下面那一行「連著 12 天」
// - FullExtrasSection：設定裡多一張卡，三列「顯示連續天數」「看這一季」「以前的回顧」
// - PastReviewsSheet：「以前的回顧」點進去，列出有資料的年份
// 沒買的人：三列右邊都寫「完整版」，點了開付費頁；買了第一列才是開關。

/// 紀錄頁大標題下面那一行：連著幾天有做。只有完整版、設定開著、數字 1 以上才出現。
/// 樣子跟 FieldView.headerLine 一樣（壓在牆上，用 sub）
struct RecordStreakLine: View {
    @Environment(Store.self) private var store
    private let purchases = Purchases.shared

    var body: some View {
        if let line = store.state.streakLine(today: store.today, full: purchases.can(.streak)) {
            Text(line)
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.sub)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 設定裡 F 包那一張卡。列的樣子照 SettingsView（圖示＋名稱＋右邊的狀態或箭頭）
struct FullExtrasSection: View {
    @Environment(Store.self) private var store
    @State private var sheet: Which? = nil
    private let purchases = Purchases.shared

    enum Which: Identifiable {
        case paywall(FullFeature)
        case audit(String)
        case past

        var id: String {
            switch self {
            case .paywall(let f): return "paywall-" + f.rawValue
            case .audit(let habit): return "audit-" + habit
            case .past: return "past"
            }
        }
    }

    var body: some View {
        let today: DayKey = store.today
        // 現在看的這一隻養滿 90 天才有「看這一季」
        let auditID: String? = store.state.habit.flatMap { h in
            store.state.seasonReady(h.id, today: today) ? h.id : nil
        }
        let years: [Int] = store.state.pastReviewYears(today: today)
        DomySection {
            // 買了才是開關；沒買的跟下面兩列一樣，右邊寫「完整版」，點了開付費頁
            if purchases.can(.streak) {
                row { VeggieToggleRow(icon: "flame", title: StreakWords.toggle, isOn: streakOn) }
            } else {
                pushRow("flame", StreakWords.toggle, value: StreakWords.locked) {
                    sheet = .paywall(.streak)
                }
            }
            if let auditID {
                RowSep()
                pushRow("leaf", SeasonWords.entry, value: purchases.can(.audit) ? nil : SeasonWords.locked) {
                    sheet = purchases.can(.audit) ? .audit(auditID) : .paywall(.audit)
                }
            }
            if !years.isEmpty {
                RowSep()
                pushRow("calendar", YearReviewWords.past,
                        value: purchases.can(.yearReview) ? nil : YearReviewWords.locked) {
                    sheet = purchases.can(.yearReview) ? .past : .paywall(.yearReview)
                }
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .paywall(let feature): PaywallSheet(from: feature)
            case .audit(let habit): SeasonAuditSheet(habitID: habit)
            case .past: PastReviewsSheet(years: years)
            }
        }
    }

    /// 買了才看得到這個開關（沒買的那一列是「完整版」，見上面）。
    /// 開著的時候剛好退款：顯示成關的，點了開付費頁，開關不動
    private var streakOn: Binding<Bool> {
        Binding(
            get: { purchases.can(.streak) && store.state.settings.streakOn },
            set: { on in
                if purchases.can(.streak) {
                    store.updateSettings { $0.streakOn = on }
                } else {
                    sheet = .paywall(.streak)
                }
            }
        )
    }

    private func row<V: View>(@ViewBuilder _ content: () -> V) -> some View {
        content().padding(.horizontal, Sp.s4)
    }

    private func pushRow(_ icon: String, _ title: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            row { VeggieRow(icon: icon, title: title, value: value, accessory: .push) }
        }
        .buttonStyle(DomyRowPressStyle())
    }
}

/// 設定 →「以前的回顧」：一年一列，點了打開那一年的六頁
struct PastReviewsSheet: View {
    var years: [Int]
    @Environment(Store.self) private var store
    @State private var open: YearReview? = nil

    var body: some View {
        SheetFrame {
            VStack(alignment: .leading, spacing: Sp.s5) {
                SheetTitle(YearReviewWords.past)
                Card {
                    ForEach(Array(years.enumerated()), id: \.element) { i, year in
                        if i > 0 { RowSep() }
                        RowButton(text: YearReviewWords.title(year)) {
                            open = store.state.yearReview(year: year, today: store.today)
                        }
                    }
                }
            }
        }
        .sheet(item: $open) { review in
            YearReviewView(review: review)
        }
    }
}
