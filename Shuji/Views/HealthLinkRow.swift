import SwiftUI

/// 「讓健康 App 幫我記」那一列（完整版第 6 項）。放在紙卡（Card／DomySection）裡當一列用。
/// 沒買的人點了開付費頁；買了的人點了開一張選單：選走路滿幾步或睡滿幾小時，選了才跟系統要讀取權限；
/// 已經在用的可以關掉。這一列自己不存東西，選好了從 onChange 交出去（關掉交 nil）。
/// 編輯現在這個習慣直接用下面的 HabitHealthSection；新增習慣的表單自己接 link／onChange。
struct HealthLinkRow: View {
    static let title = "讓健康 App 幫我記"
    static let note = "走路或睡覺達標的那天，牠自己吃，不用按住。"

    /// 現在的設定；nil 是沒交給健康 App
    var link: HealthLink?
    var enabled: Bool = true
    var onChange: (HealthLink?) -> Void

    private let purchases = Purchases.shared
    @State private var picking = false
    @State private var paywall = false

    private var unlocked: Bool { purchases.can(.health) }

    /// 第二行小字：買了而且選了就寫選的那一個，不然寫這一列是做什麼的
    private var sub: String {
        if unlocked, let link { return HealthSync.label(link) }
        return HealthLinkRow.note
    }

    /// 讀屏念的
    private var spoken: String {
        guard unlocked else { return HealthLinkRow.title + "，完整版才有" }
        guard let link else { return HealthLinkRow.title + "：沒開" }
        return HealthLinkRow.title + "：" + HealthSync.label(link)
    }

    var body: some View {
        Button {
            if unlocked { picking = true } else { paywall = true }
        } label: {
            HStack(spacing: Sp.s3) {
                VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                    Text(HealthLinkRow.title)
                        .domyType(Ty.body)
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                    Text(sub)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if !unlocked { Chip("完整版") }
                Image(systemName: "chevron.right")
                    .font(Ty.footnote.font.weight(.semibold))
                    .foregroundStyle(Theme.fg3)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyRowPressStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : DomyTokens.Motion.pressedOpacity)
        .accessibilityLabel(spoken)
        .accessibilityHint(unlocked ? "點兩下選走路或睡覺" : "點兩下看完整版")
        .sheet(isPresented: $paywall) { PaywallSheet(from: .health) }
        .sheet(isPresented: $picking) {
            HealthLinkSheet(link: link, onChange: onChange)
        }
    }
}

/// 我的習慣頁的那一區：改的是現在看的這個習慣
struct HabitHealthSection: View {
    @Environment(Store.self) private var store

    var body: some View {
        DomySection {
            HealthLinkRow(link: store.state.habit?.health, enabled: store.state.habit != nil) { link in
                store.updateHabit { $0.health = link }
            }
        }
    }
}

/// 選單：走路四個、睡覺三個，現在用的那個打勾。點了先跟系統要那一種的讀取權限，再存、關掉。
/// 已經在用的最下面多一列關掉
struct HealthLinkSheet: View {
    var link: HealthLink?
    var onChange: (HealthLink?) -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// 正在等系統那張權限單：先不讓點第二次
    @State private var asking = false

    var body: some View {
        SheetFrame(close: true) {
            SheetTitle(HealthLinkRow.title)
            SheetNote("選一個。達標的那天牠自己吃，不用按住；沒達標的日子照舊可以自己按。")
            group(.steps, title: "走路")
            group(.sleep, title: "睡覺", footer: "睡覺算的是昨晚，記在起床那一天。")
            if link != nil {
                Card {
                    RowButton(text: "不用健康 App 記了", chevron: false) {
                        Haptic.select()
                        onChange(nil)
                        dismiss()
                    }
                }
            }
            Foot("只讀走路步數和睡眠時間，資料不離開手機。")
        }
    }

    private func group(_ kind: HealthKind, title: String, footer: String? = nil) -> some View {
        let goals: [Double] = HealthSync.choices(kind)
        return DomySection(title: title, footer: footer) {
            ForEach(Array(goals.enumerated()), id: \.offset) { i, goal in
                if i > 0 { RowSep() }
                optionRow(kind, goal)
            }
        }
    }

    private func optionRow(_ kind: HealthKind, _ goal: Double) -> some View {
        let on: Bool = link?.kind == kind && link?.goal == goal
        return Button {
            pick(kind, goal)
        } label: {
            HStack(spacing: Sp.s3) {
                Text(HealthSync.label(kind, goal: goal))
                    .domyType(Ty.body)
                    .fontWeight(on ? .semibold : .regular)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "checkmark")
                    .font(Ty.body.font.weight(.semibold))
                    .foregroundStyle(Theme.strong)
                    .opacity(on ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyRowPressStyle())
        .disabled(asking)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func pick(_ kind: HealthKind, _ goal: Double) {
        guard !asking else { return }
        Haptic.select()
        guard HealthReader.shared.available else {
            store.show("這台裝置沒有健康 App，沒辦法幫你記。")
            dismiss()
            return
        }
        asking = true
        // 從今天開始算，之前的日子不補
        let since: DayKey = store.today
        Task { @MainActor in
            _ = await HealthReader.shared.ask(kind)
            onChange(HealthLink(kind: kind, goal: goal, since: since))
            asking = false
            dismiss()
            // 今天已經達標的話馬上記
            await HealthReader.shared.sync(store)
        }
    }
}
