import SwiftUI

// 農場下面兩段（docs/史萊姆為主-第二批規格.md 第 1 項）：收起來的、之後想養的。
// 做法照 BasketView 搬過來，行為一樣；卡片和小籤用 BasketCards.swift 原本那幾個。

/// 收起來的：養到一半先停下來的，一格一個，虛線框。點了開原本那張卡（種回來、排進排隊）
struct FarmShelved: View {
    var items: [UnfinishedHabit]
    @State private var picked: UnfinishedHabit? = nil

    var body: some View {
        let rows: [[UnfinishedHabit]] = FarmView.chunks(items)
        VStack(alignment: .leading, spacing: Sp.s3) {
            SectionTitle("收起來的")
            VStack(spacing: Sp.s3) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    // 同一列兩張一樣高
                    HStack(alignment: .top, spacing: Sp.s3) {
                        ForEach(row) { item in
                            HabitCard(name: item.habit.title, status: "先停下來・做了 \(item.done) 天", dashed: true,
                                      action: { picked = item }) {
                                ShelvedSproutArt()
                            }
                            // 虛線框裡本來是透的，字直接壓在田上讀不清楚
                            .background(Theme.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
                        }
                        if row.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sheet(item: $picked) { item in
            UnfinishedSheet(item: item)
        }
    }
}

/// 之後想養的：排隊的小籤，最後一籤是「加一個」，點了下面出輸入框。點小籤問要不要拿掉
struct FarmQueue: View {
    @Environment(Store.self) private var store
    @State private var queueText: String = ""
    @FocusState private var queueFocused: Bool
    @State private var adding: Bool = false
    @State private var removing: QueueRow? = nil

    struct QueueRow: Identifiable {
        let id: String
        let index: Int
        let text: String
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            SectionTitle("之後想養的")
            WrapChips(spacing: Sp.s2) {
                ForEach(queueRows) { row in
                    QueueChip(number: row.index + 1, text: row.text) { removing = row }
                }
                AddQueueChip { tapAdd() }
            }
            if adding { addField }
        }
        .confirmationDialog(Text(verbatim: removeTitle), isPresented: removeShown,
                            titleVisibility: .visible, presenting: removing) { row in
            Button("從之後想養的拿掉", role: .destructive) { remove(row) }
            Button("取消", role: .cancel) {}
        }
    }

    private func tapAdd() {
        if adding {
            queueFocused = true
        } else {
            withAnimation(Feel.change) { adding = true }
        }
    }

    private var addField: some View {
        HStack(spacing: Sp.s2) {
            TextField("寫一個之後想養的", text: $queueText)
                .focused($queueFocused)
                .submitLabel(.done)
                .onSubmit { addQueue() }
                .onChange(of: queueText) { _, v in if v.count > 40 { queueText = String(v.prefix(40)) } }
                .domyField(focused: queueFocused)
            DomyButton("加入", size: .compact, disabled: queueText.trimmingCharacters(in: .whitespaces).isEmpty) { addQueue() }
        }
        .padding(Sp.s3)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .onAppear { queueFocused = true }
    }

    private func addQueue() {
        let v: String = queueText.trimmingCharacters(in: .whitespacesAndNewlines)
        withAnimation(Feel.change) {
            if !v.isEmpty { store.addQueue(v) }
            adding = false
        }
        queueText = ""
        queueFocused = false
    }

    /// 問要不要拿掉時的標題：那一籤的字
    private var removeTitle: String {
        guard let r = removing else { return "" }
        return "「" + r.text + "」"
    }

    private var removeShown: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
    }

    /// 拿掉那一籤。問的時候排隊可能變了，先確認那個位置還是同一句
    private func remove(_ row: QueueRow) {
        let q: [String] = store.state.queue
        guard q.indices.contains(row.index), q[row.index] == row.text else { return }
        Haptic.remove()
        withAnimation(Feel.change) { store.removeQueue(at: row.index) }
    }

    /// 每一籤要有自己的身分，拿掉中間那一籤時才是那一籤淡出、後面的往前補。
    /// 同樣的字可以排兩次，所以身分是「字＋第幾次出現」
    private var queueRows: [QueueRow] {
        var seen: [String: Int] = [:]
        var out: [QueueRow] = []
        for (i, q) in store.state.queue.enumerated() {
            let n: Int = seen[q, default: 0]
            seen[q] = n + 1
            out.append(QueueRow(id: "\(q)#\(n)", index: i, text: q))
        }
        return out
    }
}

/// 以前養成的：沒住進農場的舊紀錄（沒有習慣編號的舊地瓜、同一句養成過好幾次的前幾次、重新種回去的那次）。
/// 以前在全部習慣頁看得到，搬到農場不能不見。點了開原本那張卡
struct FarmOlder: View {
    var items: [Older]
    @State private var picked: Older? = nil

    struct Older: Identifiable {
        /// 在 basket 的第幾個
        let index: Int
        let potato: Potato
        var id: Int { index }
    }

    var body: some View {
        let rows: [[Older]] = FarmView.chunks(items)
        VStack(alignment: .leading, spacing: Sp.s3) {
            SectionTitle("以前養成的")
            VStack(spacing: Sp.s3) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(alignment: .top, spacing: Sp.s3) {
                        ForEach(row) { item in
                            HabitCard(name: item.potato.floor, status: "養了 \(item.potato.days) 天",
                                      action: { picked = item }) {
                                DugPotatoArt()
                            }
                        }
                        if row.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .sheet(item: $picked) { item in
            PotatoSheet(potato: item.potato)
        }
    }
}
