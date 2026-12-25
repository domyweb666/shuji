import SwiftUI

/// 我的習慣：從設定推進來的一頁。
/// 多米 2026-12-10：「不要填字」。每一欄是一列，點一下從選項挑、打勾就換，不用打字；
/// 選項照這類習慣準備好（HabitPresets），種下去時每一欄都已經有預設。真的想自己寫，選單最底下有一列。
/// 原本「幫我想不順的時候怎麼辦」那顆按鈕拿掉（AI 放於無形）：不順的時候的選單最底下多一列「再幫我想幾個」。
struct SentenceView: View {
    @Environment(Store.self) private var store
    @State private var picking: HabitPresets.Field? = nil

    private var habit: Habit? { store.state.habit }

    var body: some View {
        DomyScreen {
            DomySection(title: "開關句", footer: habit.map { "如果\($0.trigger)，我就\($0.floor)。" }) {
                row(.trigger)
                RowSep()
                row(.floor)
            }
            // 讓健康 App 幫我記（完整版第 6 項，HealthLinkRow.swift）
            HabitHealthSection()
            DomySection(title: "卡住的時候") {
                row(.backup)
                RowSep()
                row(.why)
            }
            // 規劃時跟蛋一起想的三件（多米 2026-11-26 加）
            DomySection(title: "身邊的事", footer: "每一列點一下，挑一個就換好。") {
                row(.rival)
                RowSep()
                row(.block)
                RowSep()
                row(.reward)
            }
            if let trial = store.state.runningTrial, store.today < trial.end {
                DomySection(footer: Copy.t(.d9, ["change": Copy.changeLabel(trial.change, group: trial.group),
                                                 "date": trial.end.adding(-1).short])) {
                    RowButton(text: Copy.t(.d9stop), chevron: false) { store.stopTrial(trial.id) }
                }
            }
            // 從設定頁搬過來的兩列：重新規劃習慣、跳過的理由（房間三面牆 2026-12-25）
            HabitPlanSection()
            // 最底一區：加一個習慣、收起這個習慣（改版 1209 第 5 項，元件在 SettingsView.swift）
            HabitManageSection()
        }
        .navigationTitle("我的習慣")
        .sheet(item: $picking) { f in HabitFieldPicker(field: f) }
        .task {
            // 從「卡住了」那幾列過來：等推進的動畫停了，直接打開那一欄的選單
            guard let target = store.settingsTarget else { return }
            store.settingsTarget = nil
            try? await Task.sleep(for: .seconds(0.6))
            picking = HabitPresets.Field(target)
        }
        .onDisappear {
            // 從這週的田過來、沒改就離開：之後的改動不算在這週的田。等選單先存完再清
            DispatchQueue.main.async { store.pendingVia = nil }
        }
    }

    private func row(_ f: HabitPresets.Field) -> some View {
        HabitFieldRow(field: f, value: habit?.presetValue(f) ?? "", enabled: habit != nil) { picking = f }
    }
}

/// 我的習慣多的一區（房間三面牆 2026-12-25，原本在設定頁）：重新規劃習慣、跳過的理由。
/// 沒有在養的時候剩「跳過的理由」一列（照舊設定頁的條件）
struct HabitPlanSection: View {
    @Environment(Store.self) private var store
    @State private var replanning: Bool = false

    var body: some View {
        let count: Int = store.state.settings.skipReasons.count
        DomySection {
            if store.state.habit != nil {
                RowButton(text: "重新規劃習慣") { replanning = true }
                RowSep()
            }
            // 我的習慣在第二層：往下推用 append，返回才會回到這一頁
            RowButton(text: "跳過的理由", value: "\(count) 個") { store.route.append(.skipReasons) }
        }
        // 舊的等對答「種下去」那一刻才收（Store.plant），中途取消什麼都沒動
        .fullScreenCover(isPresented: $replanning) { ReplanView() }
    }
}

/// 我的習慣的一列：上面小字是哪一欄，下面是現在的內容，右邊箭頭。點了開選單
struct HabitFieldRow: View {
    var field: HabitPresets.Field
    var value: String
    var enabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Sp.s3) {
                VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                    Text(field.label)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.fg2)
                    Text(value.isEmpty ? "還沒選" : value)
                        .domyType(Ty.body)
                        .foregroundStyle(value.isEmpty ? Theme.fg2 : Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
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
        .accessibilityLabel("\(field.label)：\(value.isEmpty ? "還沒選" : value)")
        .accessibilityHint("點兩下換一個")
        .id(field)
    }
}

/// 一欄的選單：照這類習慣準備好的選項，現在用的那個打勾，點了就換好、關掉。
/// 最底下一列「自己寫一句」才會出現輸入框（不顯眼，給真的想不到的時候）。
/// 不順的時候原本多一列「再幫我想幾個」（交給 AI），2026-12-25 拿掉
struct HabitFieldPicker: View {
    var field: HabitPresets.Field
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var writing = false
    @State private var text = ""
    @State private var warning: String? = nil
    @FocusState private var typing: Bool

    private var habit: Habit? { store.state.habit }
    private var current: String { habit?.presetValue(field) ?? "" }
    private var options: [String] { habit.map { HabitPresets.options(field, for: $0) } ?? [] }

    var body: some View {
        SheetFrame(close: true) {
            SheetTitle(field.label)
            SheetNote(field.hint)
            Card {
                ForEach(Array(options.enumerated()), id: \.element) { i, o in
                    if i > 0 { RowSep() }
                    optionRow(o)
                }
            }
            Card {
                if writing {
                    CardBody {
                        TextField("寫一句", text: $text)
                            .focused($typing)
                            .submitLabel(.done)
                            .onSubmit { useOwn() }
                            .onChange(of: text) { _, v in
                                if v.count > field.limit { text = String(v.prefix(field.limit)) }
                            }
                            .domyField(focused: typing, error: warning != nil)
                            .accessibilityLabel("自己寫\(field.label)")
                        if let warning {
                            Text(warning)
                                .domyType(Ty.footnote)
                                .foregroundStyle(Theme.danger)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        DomyButton("用這句", size: .compact, fullWidth: true) { useOwn() }
                    }
                } else {
                    RowButton(text: "自己寫一句", chevron: false) {
                        writing = true
                        typing = true
                    }
                }
            }
        }
    }

    private func optionRow(_ o: String) -> some View {
        let on = o == current
        return Button {
            Haptic.select()
            store.setHabitField(field, o)
            dismiss()
        } label: {
            HStack(spacing: Sp.s3) {
                Text(o)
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
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func useOwn() {
        let v = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !v.isEmpty else { return }
        if field == .floor && Wording.isNegative(v) {
            warning = "「就」後面要放一個做得出來的動作。"
            return
        }
        Haptic.select()
        store.setHabitField(field, v)
        dismiss()
    }
}

extension HabitPresets.Field {
    /// 從「卡住了」那幾列帶過來的目標對到哪一欄
    init?(_ t: SettingsTarget) {
        switch t {
        case .trigger: self = .trigger
        case .floor: self = .floor
        case .backup: self = .backup
        case .why: self = .why
        case .rival: self = .rival
        case .block: self = .block
        case .reward: self = .reward
        case .travelFloor: return nil
        }
    }
}

/// 一個「標籤在框外、框在下」的欄位，離開或按完成才交出去。onCommit 回 false 代表退回原值。
struct CommitField: View {
    var label: String
    var helper: String? = nil
    var placeholder: String
    var value: String
    var limit: Int
    var enabled: Bool
    var focus: FocusState<SettingsTarget?>.Binding
    var tag: SettingsTarget
    var error: String? = nil
    /// 放在框下面的說明（helper 放在標籤旁邊）
    var helper2: String? = nil
    var onCommit: (String) -> Bool

    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
                Text(label)
                    .domyType(Ty.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.fg)
                if let helper {
                    Text(helper)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.fg2)
                }
            }
            .padding(.horizontal, Sp.s1)
            TextField(placeholder, text: $text)
                .focused(focus, equals: tag)
                .submitLabel(.done)
                .disabled(!enabled)
                .onSubmit { commit() }
                .onChange(of: text) { _, v in
                    if v.count > limit { text = String(v.prefix(limit)) }
                }
                .onChange(of: focus.wrappedValue) { old, new in
                    if old == tag && new != tag { commit() }
                }
                .domyField(focused: focus.wrappedValue == tag, error: error != nil)
                .accessibilityLabel(label)
                .accessibilityHint(error ?? helper ?? "")
            if let error {
                HStack(alignment: .top, spacing: Sp.s2) {
                    Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                    Text(error).fixedSize(horizontal: false, vertical: true)
                }
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.danger)
                .padding(.horizontal, Sp.s1)
            } else if let helper2 {
                Foot(helper2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(enabled ? 1 : DomyTokens.Motion.pressedOpacity)
        .onAppear { text = value }
        .onDisappear { if focus.wrappedValue == tag { commit() } }
        .onChange(of: value) { _, v in text = v }
    }

    private func commit() {
        let v = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !onCommit(v) { text = value }
    }
}
