import SwiftUI

/// 竹籃與排隊：從田右上角推進來
struct BasketView: View {
    @Environment(Store.self) private var store
    @State private var queueText = ""
    @FocusState private var queueFocused: Bool
    @State private var picked: PotatoPick? = nil
    @State private var pickedUnfinished: UnfinishedHabit? = nil

    struct PotatoPick: Identifiable {
        let index: Int
        var id: Int { index }
    }

    var body: some View {
        DomyScreen {
            basketSection
            if !store.state.unfinished.isEmpty { unfinishedSection }
            queueSection
        }
        .sheet(item: $pickedUnfinished) { UnfinishedSheet(item: $0) }
        .sheet(item: $picked) { pick in
            if store.state.basket.indices.contains(pick.index) {
                PotatoSheet(potato: store.state.basket[pick.index])
            }
        }
    }

    // MARK: 排隊

    private var queueSection: some View {
        DomySection(title: "排隊") {
            ForEach(queueRows) { row in
                let i = row.index
                let q = row.text
                HStack(spacing: Sp.s3) {
                    Text("\(i + 1)")
                        .domyType(Ty.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Theme.fg2)
                        .frame(width: Sp.s5)
                        .contentTransition(.numericText(value: Double(i)))
                    Text(q).domyType(Ty.body).foregroundStyle(Theme.fg)
                    Spacer(minLength: 0)
                    DomyButton("移除", variant: .quiet, size: .compact) {
                        Haptic.remove()
                        withAnimation(Feel.change) { store.removeQueue(at: i) }
                    }
                    .accessibilityLabel("移除 \(q)")
                }
                .padding(.leading, Sp.s4)
                .padding(.trailing, Sp.s2)
                .frame(minHeight: Sz.row)
                RowSep()
            }
            HStack(spacing: Sp.s2) {
                TextField("之後想種的，寫一行", text: $queueText)
                    .focused($queueFocused)
                    .submitLabel(.done)
                    .onSubmit { addQueue() }
                    .onChange(of: queueText) { _, v in if v.count > 40 { queueText = String(v.prefix(40)) } }
                    .domyField(focused: queueFocused)
                DomyButton("加入", size: .compact, disabled: queueText.trimmingCharacters(in: .whitespaces).isEmpty) { addQueue() }
            }
            .padding(Sp.s4)
        }
    }

    private func addQueue() {
        withAnimation(Feel.change) { store.addQueue(queueText) }
        queueText = ""
    }

    struct QueueRow: Identifiable {
        let id: String
        let index: Int
        let text: String
    }

    /// 每一列要有自己的身分，移掉中間那一列時才是那一列淡出、下面的往上補。
    /// 同樣的字可以排兩次，所以身分是「字＋第幾次出現」。
    private var queueRows: [QueueRow] {
        var seen: [String: Int] = [:]
        return store.state.queue.enumerated().map { i, q in
            let n = seen[q, default: 0]
            seen[q] = n + 1
            return QueueRow(id: "\(q)#\(n)", index: i, text: q)
        }
    }

    // MARK: 竹籃（Q12）

    private var basketSection: some View {
        DomySection {
            if store.state.basket.isEmpty {
                DomyEmptyState(icon: "basket", title: "竹籃還是空的", detail: "長好的習慣會收在這裡。")
            } else {
                ForEach(Array(store.state.basket.enumerated()), id: \.offset) { i, p in
                    if i > 0 { RowSep() }
                    Button { picked = PotatoPick(index: i) } label: {
                        HStack(spacing: Sp.s3) {
                            PotatoBadge()
                            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                                Text(p.floor).domyType(Ty.body).foregroundStyle(Theme.fg)
                                Text("\(p.nodes) 條根 · 回來 \(p.ret) 次 · \(p.days) 天")
                                    .domyType(Ty.footnote)
                                    .foregroundStyle(Theme.fg2)
                            }
                            Spacer(minLength: 0)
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
                }
            }
        }
    }

    // MARK: 種到一半的

    private var unfinishedSection: some View {
        DomySection(title: "種到一半的") {
            ForEach(Array(store.state.unfinished.enumerated()), id: \.element.id) { i, u in
                if i > 0 { RowSep() }
                Button { pickedUnfinished = u } label: {
                    HStack(spacing: Sp.s3) {
                        SproutBadge()
                        VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                            Text(u.habit.floor).domyType(Ty.body).foregroundStyle(Theme.fg)
                            Text("做了 \(u.done) 天 · \(u.habit.planted.short) – \(u.end.short)")
                                .domyType(Ty.footnote)
                                .monospacedDigit()
                                .foregroundStyle(Theme.fg2)
                        }
                        Spacer(minLength: 0)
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
            }
        }
    }
}
