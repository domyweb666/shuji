import SwiftUI

/// 全部習慣：從紀錄頁右上角推進來（多米 2026-12-13 選方向 B「地瓜收藏」，原本叫竹籃）。
/// 一個習慣一張卡：長好的畫地瓜、還在長的畫土裡的地瓜、先停下來的是虛線卡；
/// 一顆都還沒長好時多一張虛線地瓜，寫第一顆大約哪天長好。最下面是之後想養的小籤。
/// 卡片、小籤、插畫在 BasketCards.swift。資料欄位照舊（basket、unfinished、queue），存檔格式沒變。
struct BasketView: View {
    @Environment(Store.self) private var store
    @State private var queueText = ""
    @FocusState private var queueFocused: Bool
    @State private var adding = false
    @State private var removing: QueueRow? = nil
    @State private var picked: PotatoPick? = nil
    @State private var pickedUnfinished: UnfinishedHabit? = nil

    struct PotatoPick: Identifiable {
        let index: Int
        var id: Int { index }
    }

    var body: some View {
        DomyScreen {
            if let summary {
                Text(summary)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                    .contentTransition(.numericText())
            }
            cardGrid
            queueSection
        }
        .sheet(item: $pickedUnfinished) { UnfinishedSheet(item: $0) }
        .sheet(item: $picked) { pick in
            if store.state.basket.indices.contains(pick.index) {
                PotatoSheet(potato: store.state.basket[pick.index])
            }
        }
        .confirmationDialog(Text(verbatim: removeTitle), isPresented: removeShown,
                            titleVisibility: .visible, presenting: removing) { row in
            Button("從之後想養的拿掉", role: .destructive) { remove(row) }
            Button("取消", role: .cancel) {}
        }
    }

    // MARK: 卡片

    /// 一張卡是哪一種
    enum Item: Identifiable {
        /// 養成了（挖出來的地瓜），index 是在 basket 的第幾個
        case dug(index: Int, potato: Potato)
        /// 還在長
        case growing(habit: Habit, estimate: FieldEstimate?)
        /// 先停下來的（種到一半收起來）
        case shelved(UnfinishedHabit)
        /// 一顆都還沒長好
        case empty(String)

        var id: String {
            switch self {
            case .dug(let i, _): return "dug#\(i)"
            case .growing(let h, _): return "grow#\(h.id)"
            case .shelved(let u): return "stop#\(u.id)"
            case .empty: return "empty"
            }
        }
    }

    /// 兩張一列
    struct CardRow: Identifiable {
        let items: [Item]
        var id: String { items.map(\.id).joined(separator: "|") }
    }

    /// 還在長的：在養的全部，扣掉剛挖出來那個（它已經在養成了）
    private var growing: [Habit] {
        let dug = Set(store.state.basket.compactMap(\.habit))
        return store.state.growing.filter { !dug.contains($0.id) }
    }

    private var items: [Item] {
        let t = store.today
        var out: [Item] = store.state.basket.enumerated().map { Item.dug(index: $0.offset, potato: $0.element) }
        out += growing.map { h in Item.growing(habit: h, estimate: store.state.viewing(h.id).fieldEstimate(today: t)) }
        out += store.state.unfinished.map { Item.shelved($0) }
        if store.state.basket.isEmpty { out.append(.empty(emptyText)) }
        return out
    }

    private var rows: [CardRow] {
        let all = items
        return stride(from: 0, to: all.count, by: 2).map { CardRow(items: Array(all[$0..<min($0 + 2, all.count)])) }
    }

    private var cardGrid: some View {
        VStack(spacing: Sp.s3) {
            ForEach(rows) { row in
                // 同一列兩張一樣高：先量最高的那張，再把兩張拉到一樣高
                HStack(alignment: .top, spacing: Sp.s3) {
                    ForEach(row.items) { card($0) }
                    if row.items.count == 1 { Color.clear.frame(maxWidth: .infinity) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func card(_ item: Item) -> some View {
        switch item {
        case .dug(let i, let p):
            HabitCard(name: name(of: p), status: "\(p.days) 天長好", action: { picked = PotatoPick(index: i) }) {
                DugPotatoArt()
            }
        case .growing(let h, let est):
            HabitCard(name: name(of: h), status: est.map { "還在長・第 \($0.dayNumber) 天" } ?? "還在長",
                      accent: true, action: { open(h) }) {
                GrowingPotatoArt()
            }
        case .shelved(let u):
            HabitCard(name: name(of: u.habit), status: "先停下來・做了 \(u.done) 天", dashed: true,
                      action: { pickedUnfinished = u }) {
                ShelvedSproutArt()
            }
        case .empty(let text):
            EmptyPotatoCard(text: text)
        }
    }

    /// 卡上寫規劃時打的「想養成什麼」，舊的、自己填的沒有，用最小一步（跟切換選單一樣）
    private func name(of h: Habit) -> String { h.name.isEmpty ? h.floor : h.name }

    private func name(of p: Potato) -> String {
        if let id = p.habit, let h = store.state.pastHabits.first(where: { $0.id == id }), !h.name.isEmpty { return h.name }
        return p.floor
    }

    /// 點還在長的：換成看它，回到紀錄頁
    private func open(_ h: Habit) {
        if h.id != store.state.habit?.id { store.switchHabit(to: h.id) }
        store.route = []
    }

    /// 最上面那行：長好 2 顆・還在長 1 顆
    private var summary: String? {
        var parts: [String] = []
        if !store.state.basket.isEmpty { parts.append("長好 \(store.state.basket.count) 顆") }
        let n = growing.count
        if n > 0 { parts.append("還在長 \(n) 顆") }
        return parts.isEmpty ? nil : parts.joined(separator: "・")
    }

    /// 空的那張：在長的裡面最早長好的那顆大約哪天
    private var emptyText: String {
        let t = store.today
        let list = growing
        let finishes = list.compactMap { store.state.viewing($0.id).fieldEstimate(today: t)?.finish }
        if let first = finishes.min() { return "第一顆大約\n\(first.short) 長好" }
        if !list.isEmpty { return "第一顆\n快長好了" }
        return "長好的習慣\n會收在這裡"
    }

    // MARK: 之後想養的

    private var queueSection: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            Text("之後想養的")
                .domyType(Ty.title3)
                .foregroundStyle(Theme.fg)
                .padding(.horizontal, Sp.s1)
                .accessibilityAddTraits(.isHeader)
            WrapChips(spacing: Sp.s2) {
                ForEach(queueRows) { row in
                    QueueChip(number: row.index + 1, text: row.text) { removing = row }
                }
                AddQueueChip {
                    if adding { queueFocused = true } else { withAnimation(Feel.change) { adding = true } }
                }
            }
            if adding { addField }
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
        let v = queueText.trimmingCharacters(in: .whitespacesAndNewlines)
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
        let q = store.state.queue
        guard q.indices.contains(row.index), q[row.index] == row.text else { return }
        Haptic.remove()
        withAnimation(Feel.change) { store.removeQueue(at: row.index) }
    }

    struct QueueRow: Identifiable {
        let id: String
        let index: Int
        let text: String
    }

    /// 每一籤要有自己的身分，拿掉中間那一籤時才是那一籤淡出、後面的往前補。
    /// 同樣的字可以排兩次，所以身分是「字＋第幾次出現」。
    private var queueRows: [QueueRow] {
        var seen: [String: Int] = [:]
        return store.state.queue.enumerated().map { i, q in
            let n = seen[q, default: 0]
            seen[q] = n + 1
            return QueueRow(id: "\(q)#\(n)", index: i, text: q)
        }
    }
}
