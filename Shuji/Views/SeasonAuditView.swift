import SwiftUI

// 季稽核的畫面（完整版）。規則與四段字在 Core/SeasonAudit.swift，這裡只畫。
// 這是手機自己算的新入口；舊的 AI 季稽核（AI/AIViews.swift 的 AuditSheet）不再用。
// - SeasonAuditEntry：牠的卡上的「看這一季」（養滿 90 天才出現）。設定裡那一列在 RecordExtras.swift
// - SeasonAuditSheet：結果那張紙卡，一段字加對應的按鈕

/// 牠的卡上那顆「看這一季」。沒買的人也看得到，點了開付費頁
struct SeasonAuditEntry: View {
    var habitID: String
    @Environment(Store.self) private var store
    /// 這顆按鈕所在的那張卡（牠的卡）：按了會離開的按鈕要連它一起收
    @Environment(\.dismiss) private var dismiss
    @State private var showing: Bool = false
    @State private var paywall: Bool = false
    private let purchases = Purchases.shared

    var body: some View {
        if store.state.seasonReady(habitID, today: store.today) {
            let full: Bool = purchases.can(.audit)
            DomyButton(full ? SeasonWords.entry : SeasonWords.entry + "（" + SeasonWords.locked + "）",
                       variant: .secondary) {
                if full { showing = true } else { paywall = true }
            }
            .sheet(isPresented: $showing) {
                SeasonAuditSheet(habitID: habitID, leave: { dismiss() })
            }
            .sheet(isPresented: $paywall) { PaywallSheet(from: .audit) }
        }
    }
}

/// 這一季的結果：一張紙卡，上面是哪一隻、那段字，下面是對應的按鈕。
/// 加量、換時機導到「我的習慣」；放手、不養了接現有的 Store.startLetGo、Store.shelveHabit
struct SeasonAuditSheet: View {
    var habitID: String
    /// 按了會離開這裡的按鈕（去改習慣、放手、不養了）時叫一下：外面把自己那一層也收掉
    var leave: () -> Void = {}
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let audit: SeasonAudit? = store.state.seasonAudit(habitID, today: store.today)
        SheetFrame {
            VStack(alignment: .leading, spacing: Sp.s5) {
                SheetTitle(SeasonWords.title)
                if let audit {
                    card(audit)
                } else {
                    // 開著的時候資料變了（例如剛收起來）：只留一顆關掉
                    DomyButton(SeasonWords.fine) { dismiss() }
                }
            }
        }
    }

    /// 哪一隻：取過名字是「小芋・每天寫作」，沒取過就只有習慣名
    private var who: String? {
        guard let p = store.state.slimeProfile(habitID, today: store.today) else { return nil }
        return p.name == p.kindName ? p.title : "\(p.name)・\(p.title)"
    }

    private func card(_ audit: SeasonAudit) -> some View {
        VStack(alignment: .leading, spacing: Sp.s5) {
            VStack(alignment: .leading, spacing: Sp.s2) {
                if let who {
                    Text(who)
                        .domyType(Ty.footnote)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(verbatim: SeasonWords.text(audit))
                    .domyType(Ty.body)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            buttons(audit.advice)
        }
        .paperCard(pad: Sp.s5)
    }

    @ViewBuilder
    private func buttons(_ advice: SeasonAdvice) -> some View {
        switch advice {
        case .more:
            HStack(spacing: Sp.s3) {
                DomyButton(SeasonWords.fine, variant: .secondary) { dismiss() }
                DomyButton(SeasonWords.adjust) { edit(nil) }
            }
        case .keep:
            DomyButton(SeasonWords.fine) { dismiss() }
        case .retime:
            HStack(spacing: Sp.s3) {
                DomyButton(SeasonWords.fine, variant: .secondary) { dismiss() }
                DomyButton(SeasonWords.retime) { edit(.trigger) }
            }
        case .stop:
            // 三顆一樣重，不幫他選。最下面那顆只是關掉，什麼都不改
            VStack(spacing: Sp.s3) {
                HStack(spacing: Sp.s3) {
                    DomyButton(SeasonWords.letgo, variant: .secondary) { letGo() }
                    DomyButton(SeasonWords.quit, variant: .secondary) { quit() }
                }
                DomyButton(SeasonWords.later, variant: .secondary) { dismiss() }
            }
        }
    }

    /// 看的不是現在這一隻（從大家頁點別隻的卡進來）：先換過去，後面的動作都是對「現在這一隻」做的
    private func focus() {
        if store.state.habit?.id != habitID { store.switchHabit(to: habitID) }
    }

    private func close() {
        dismiss()
        leave()
    }

    /// 加量、換時機：到「我的習慣」那一頁改
    private func edit(_ target: SettingsTarget?) {
        focus()
        close()
        store.openSentence(target)
    }

    /// 放手：接現有的放手（兩週照常做、不用記）
    private func letGo() {
        focus()
        close()
        guard store.state.habit?.id == habitID else { return }
        store.startLetGo()
    }

    /// 不養了：接現有的「收起這個習慣」（提示條可以復原）
    private func quit() {
        focus()
        close()
        guard store.state.habit?.id == habitID else { return }
        Haptic.remove()
        store.shelveHabit()
    }
}
