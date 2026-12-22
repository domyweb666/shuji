import StoreKit
import SwiftUI

// AI 只站在設定時刻和出事時，不站在每天的畫面上（ai/AI交接.md 第一節）。
// 每個 AI 入口都是「幫我想」：結果是候選或建議，由人點選或按「改成這個」才寫進去。
// 失敗、沒網路、次數用完：顯示一句話，手動流程照常。

// MARK: 一次呼叫的狀態

@MainActor
@Observable
final class AICall<O: Decodable> {
    enum Phase {
        case idle
        case loading
        case done(O)
        case unfit(String)
        case failed(String)
    }

    var phase: Phase = .idle
    var needsConsent = false
    /// 失敗是因為點數用完：失敗那句下面多一顆「買點數」
    var outOfCredits = false
    @ObservationIgnored private var pending: (() async -> Void)?
    /// 還在路上的那一次。畫面關掉時取消，電腦那頭才不會一直想、伺服器也不白扣一次
    @ObservationIgnored private var task: Task<Void, Never>?

    var isLoading: Bool {
        if case .loading = phase { return true }
        return false
    }

    var isUnfit: Bool {
        if case .unfit = phase { return true }
        return false
    }

    var output: O? {
        if case .done(let o) = phase { return o }
        return nil
    }

    func run<I: Encodable>(_ task: AITask, _ input: I, habitId: String? = nil) {
        guard !isLoading else { return }
        let job: () async -> Void = { [weak self] in
            await self?.perform(task, input, habitId)
        }
        if !AIClient.shared.hasConsented {
            pending = job
            needsConsent = true
            return
        }
        start(job)
    }

    func consented() {
        AIClient.shared.hasConsented = true
        needsConsent = false
        if let job = pending {
            pending = nil
            start(job)
        }
    }

    func declined() {
        pending = nil
        needsConsent = false
    }

    /// 畫面關掉：不等了。還在想就回到沒按之前，已經回來的結果不動
    func cancel() {
        task?.cancel()
        task = nil
        if isLoading { phase = .idle }
    }

    /// 先把狀態設成載入中再開 Task，連點兩下也只送一次
    private func start(_ job: @escaping () async -> Void) {
        phase = .loading
        outOfCredits = false
        task = Task { await job() }
    }

    private func perform<I: Encodable>(_ task: AITask, _ input: I, _ habitId: String?) async {
        // 取消之後晚到的結果、錯誤都丟掉：不改畫面、不震動
        guard !Task.isCancelled else { return }
        do {
            let out = try await AIClient.shared.run(task, input: input, habitId: habitId, as: O.self)
            guard !Task.isCancelled else { return }
            switch out {
            case .result(let o): phase = .done(o)
            case .unfit(_, let referral): phase = .unfit(referral)
            }
        } catch let f as AIClient.Failure {
            guard !Task.isCancelled else { return }
            outOfCredits = f.noCredits
            phase = .failed(f.message)
            Haptic.error()
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(AIClient.failureMessage(for: error))
            Haptic.error()
        }
    }
}

// MARK: 第一次送去薯記的伺服器之前：說清楚資料去哪。送到自己的電腦不問（QC-0011）

/// 同意頁的內容。在當時那張卡（或那一頁）裡換上來，不另外疊一張卡（第 3 項改法 4）
struct AIConsentPage: View {
    var agree: () -> Void
    var decline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s4) {
            SheetTitle("先說清楚資料去哪")
            Card {
                RowLabel(text: "送到薯記的伺服器，再交給 Anthropic 的 Claude", mini: "伺服器不存你寫的字，只記這台裝置今天用了幾次")
                RowSep()
                RowLabel(text: "只送這一次需要的內容", mini: "例如你的習慣和剛寫的那幾句，不送整份紀錄")
                RowSep()
                RowLabel(text: "Anthropic 依它的隱私政策處理這段文字")
            }
            SheetNote("不想送也沒關係，每一格都可以自己填，app 照常能用。")
            VStack(spacing: Sp.s2) {
                DomyButton("好，送出去") { agree() }
                DomyButton("不用了，我自己填", variant: .secondary) { decline() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 自己開一張卡的同意頁（還沒改成卡內換頁的地方用）
struct AIConsentSheet: View {
    var agree: () -> Void
    var decline: () -> Void

    var body: some View {
        SheetFrame { AIConsentPage(agree: agree, decline: decline) }
    }
}

/// 頁面裡的一塊（種下去助手、對手偵測）：要問同意時，這一塊原地換成同意頁
private struct AIConsentModifier<O: Decodable>: ViewModifier {
    var call: AICall<O>

    @ViewBuilder
    func body(content: Content) -> some View {
        if call.needsConsent {
            AIConsentPage(agree: { call.consented() }, decline: { call.declined() })
        } else {
            content
        }
    }
}

extension View {
    /// 用在頁面裡的一塊。整張彈出卡請在 SheetFrame 裡面自己換（見 ObstacleSheet），卡的高度才不會跟著換
    func aiConsent<O: Decodable>(_ call: AICall<O>) -> some View {
        modifier(AIConsentModifier(call: call))
    }
}

// MARK: 共用零件

/// 載入中、失敗、不適合三種狀態。載入中旁邊一顆「取消」：不等了，回到沒按之前（第 6 項改法 6）
struct AIStatus<O: Decodable>: View {
    var call: AICall<O>

    var body: some View {
        switch call.phase {
        case .loading:
            HStack(spacing: Sp.s3) {
                ProgressView().tint(Theme.accent)
                Text("想一下⋯").domyType(Ty.subheadline).foregroundStyle(Theme.fg2)
                DomyButton("取消", variant: .plain, size: .compact) { call.cancel() }
            }
            .padding(.horizontal, Sp.s1)
            .frame(minHeight: Sz.touch)
        case .failed(let message):
            WarnBox { Text(message) }
            if call.outOfCredits { BuyCreditsButton() }
        case .unfit(let referral):
            ReferralCard(text: referral)
        default:
            EmptyView()
        }
    }
}

/// 護欄包第六節的固定轉介文字，原文顯示。文字裡寫到的專線，下面各一列點了就撥號（跟 UnfitSheet 同一種列）
struct ReferralCard: View {
    var text: String
    @Environment(\.openURL) private var openURL

    private struct Hotline: Hashable {
        var name: String
        var number: String
    }

    private static let hotlines = [
        Hotline(name: "安心專線", number: "1925"),
        Hotline(name: "戒菸專線", number: "0800-63-63-63"),
    ]

    private var lines: [Hotline] {
        ReferralCard.hotlines.filter { text.contains($0.number) }
    }

    var body: some View {
        Card {
            CardBody {
                Text(text)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(lines, id: \.self) { line in
                RowSep()
                hotline(line.name, number: line.number)
            }
        }
    }

    /// 一整列點了就撥號（tel: 連結），列高 52，號碼照原本的字
    private func hotline(_ name: String, number: String) -> some View {
        Button {
            if let url = UnfitSheet.telURL(number) { openURL(url) }
        } label: {
            HStack(spacing: Sp.s3) {
                Text(name).domyType(Ty.body).foregroundStyle(Theme.fg)
                Spacer(minLength: 0)
                Text(number)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.strong)
                    .monospacedDigit()
                    .fixedSize()
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyRowPressStyle())
        .accessibilityLabel("\(name)，\(number)")
        .accessibilityHint("點兩下撥號")
        .accessibilityAddTraits(.isLink)
    }
}

/// AI 給的一段話（摘要、建議），放在白卡裡
struct AIText: View {
    var text: String

    var body: some View {
        Card {
            CardBody {
                Text(text)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 一條建議，按「放進…」直接寫進設定頁那一格
struct SuggestionCard: View {
    @Environment(Store.self) private var store
    var text: String
    var field: HabitField
    var caption: String? = nil
    @State private var applied = false

    var body: some View {
        Card {
            CardBody(spacing: Sp.s3) {
                Eyebrow(caption ?? field.label)
                Text(text)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    DomyButton(applied ? "放好了" : "放進「\(field.label)」",
                               variant: applied ? .secondary : .primary, size: .compact, disabled: applied) {
                        guard !applied else { return }
                        let value = String(text.prefix(60))
                        store.updateHabit(via: .ai) { field.apply(value, to: &$0) }
                        applied = true
                        store.show("改好了。")
                    }
                }
            }
        }
    }
}

/// 多行輸入框，Domy 輸入框樣式
struct AIInput: View {
    var placeholder: String
    @Binding var text: String
    var limit: Int = 200
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .lineLimit(2...6)
            .focused($focused)
            .onChange(of: text) { _, v in
                if v.count > limit { text = String(v.prefix(limit)) }
            }
            .domyField(focused: focused)
    }
}

/// 一題：粗一點的題目＋輸入
struct AIQuestion<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            Text(title)
                .domyType(Ty.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Sp.s1)
            content
        }
    }
}

private func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

// MARK: 任務 1 種下去助手（首次設定第 1 步）

struct PlantHelper: View {
    @Environment(Store.self) private var store
    var goal: String
    @Binding var floor: String
    @Binding var aiTriggers: [String]
    @Binding var blocked: Bool
    @State private var call = AICall<PlantOutput>()

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            if !call.isLoading {
                DomyButton(call.output == nil ? "幫我拆小一點" : "再想一次",
                           variant: call.output == nil ? .plain : .quiet, size: .compact,
                           disabled: goal.isEmpty) {
                    call.run(.plant, PlantInput(goal: goal, queue: Array(store.state.queue.prefix(10))))
                }
            }
            AIStatus(call: call)
            if let o = call.output {
                if o.type == "ok" {
                    Card {
                        CardBody(spacing: Sp.s3) {
                            Eyebrow("最小一步，挑一個")
                            ChipFlow(items: o.floors, accent: true, selected: trimmed(floor)) { floor = $0 }
                            if !o.note.isEmpty {
                                Text(o.note).domyType(Ty.footnote).foregroundStyle(Theme.fg2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    Foot("時機的候選放在下一步。")
                } else if let m = o.message, !m.isEmpty {
                    WarnBox { Text(m) }
                }
            }
        }
        .aiConsent(call)
        .onDisappear { call.cancel() }
        .onChange(of: call.output?.triggers ?? []) { _, t in
            if !t.isEmpty { aiTriggers = t }
        }
        .onChange(of: call.isUnfit) { _, unfit in
            if unfit {
                blocked = true
                aiTriggers = []
            }
        }
    }
}

// MARK: 任務 2 障礙版與旅行版

struct ObstacleSheet: View {
    @Environment(Store.self) private var store
    /// 從回來卡過來：剛說的理由。有的話一打開就想，不用再打字
    private let given: Bool
    @State private var interruptions: String
    @State private var travels = false
    @State private var asked = false
    @State private var call = AICall<ObstacleOutput>()

    init(interruption: String = "") {
        given = !interruption.isEmpty
        _interruptions = State(initialValue: interruption)
    }

    var body: some View {
        SheetFrame(full: true, close: true) {
            if call.needsConsent {
                AIConsentPage(agree: { call.consented() }, decline: { call.declined() })
            } else {
                SheetTitle(given ? "下次遇到「\(interruptions)」" : "不順的時候")
                if !given { form }
                if !call.isLoading, !given || asked {
                    DomyButton(call.output == nil ? "幫我想" : "再想一次",
                               variant: call.output == nil ? .primary : .secondary) { run() }
                }
                AIStatus(call: call)
                if let o = call.output { results(o) }
            }
        }
        .onDisappear { call.cancel() }
        .onAppear {
            guard given, !asked else { return }
            asked = true
            run()
        }
    }

    @ViewBuilder
    private var form: some View {
        SheetNote("過去兩週，這件事最常怎麼被打斷？挑最常見的一兩個寫就好。沒被打斷過也可以空著。")
        AIInput(placeholder: "早上有時候要趕出門，週末常常睡到中午", text: $interruptions, limit: 300)
        Card {
            DomyToggleRow(label: "最近會出遠門", isOn: $travels)
        }
    }

    private func run() {
        guard let h = store.state.habit else { return }
        call.run(.obstacle, ObstacleInput(trigger: h.trigger, floor: h.floor, interruptions: trimmed(interruptions), travels: travels))
    }

    @ViewBuilder
    private func results(_ o: ObstacleOutput) -> some View {
        ForEach(Array(o.obstacles.enumerated()), id: \.offset) { _, p in
            SuggestionCard(text: "如果\(p.if)，就\(p.then)。", field: .backup, caption: "被「\(p.if)」擋住的時候")
        }
        if let b = o.backup, !b.isEmpty {
            SuggestionCard(text: b, field: .backup, caption: "時機沒出現的那天")
        }
        if let t = o.travel {
            if t.portable, !t.floor.isEmpty {
                SuggestionCard(text: t.floor, field: .travelFloor, caption: "出遠門的時候")
            }
            if !t.alt.isEmpty {
                Foot(t.alt)
            }
        }
        if !o.note.isEmpty { Foot(o.note) }
    }
}

// MARK: 任務 3 對手偵測（放在「讓開始更容易」裡）

struct RivalHelper: View {
    @Environment(Store.self) private var store
    @State private var rival = ""
    @State private var feel = ""
    @State private var call = AICall<RivalOutput>()
    private static let feels = ["有想要的感覺", "回過神已經在做", "焦慮、無聊或累", "跟某個人或場合有關"]

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s4) {
            SectionTitle("那一刻的對手")
            AIQuestion(title: "時機到的那一刻，你通常手上拿著什麼、或正在做什麼？") {
                AIInput(placeholder: "手機，會先看一下訊息，常常就滑掉半小時", text: $rival)
            }
            AIQuestion(title: "那時候比較像") {
                ChipFlow(items: Self.feels, accent: false, selected: feel) { feel = $0 }
            }
            if !call.isLoading {
                DomyButton("幫我看看", disabled: trimmed(rival).isEmpty) {
                    guard let h = store.state.habit else { return }
                    call.run(.rival, RivalInput(trigger: h.trigger, floor: h.floor, rival: trimmed(rival), feel: feel))
                }
            }
            AIStatus(call: call)
            if let o = call.output {
                Card {
                    RowLabel(text: o.rivalLabel)
                    RowSep()
                    labeled("擋對手", o.block)
                    RowSep()
                    labeled("拆自己的路", o.clear)
                }
                if !o.note.isEmpty { Foot(o.note) }
            }
        }
        .aiConsent(call)
        .onDisappear { call.cancel() }
    }

    private func labeled(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            Eyebrow(title)
            Text(text)
                .domyType(Ty.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s3)
    }
}

// MARK: 任務 4 三問診斷（停了兩週以上回來）

struct DiagnoseSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var q1 = ""
    @State private var q2 = ""
    @State private var q3 = ""
    @State private var call = AICall<DiagnoseOutput>()

    var body: some View {
        SheetFrame(full: true, close: true) {
            if call.needsConsent {
                AIConsentPage(agree: { call.consented() }, decline: { call.declined() })
            } else {
                SheetTitle("回答三題")
                SheetNote("照實寫就好，一兩句。答完會給你一個要改的地方。")
                question("時機有出現嗎？", chips: ["有，每天都有", "有時候沒有", "很少出現"], text: $q1)
                question("最小一步太大嗎？", chips: ["不會", "累的日子做不到", "太大了"], text: $q2)
                question("旁邊有更近的東西搶走了嗎？", chips: ["沒有", "手機", "想睡、很累"], text: $q3)
                if !call.isLoading && call.output == nil {
                    DomyButton("幫我看哪裡要改", disabled: filled == 0) { run() }
                }
                AIStatus(call: call)
                if let o = call.output { answer(o) }
            }
        }
        .onDisappear { call.cancel() }
    }

    @ViewBuilder
    private func answer(_ o: DiagnoseOutput) -> some View {
        if o.layer == 0 || o.field == nil {
            AIText(text: o.suggestion)
        } else if let f = o.field {
            SuggestionCard(text: o.suggestion, field: f)
            if !o.why.isEmpty { Foot(o.why) }
        }
        Text(o.closing)
            .domyType(Ty.body)
            .foregroundStyle(Theme.fg)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s1)
        DomyButton("好") { dismiss() }
    }

    private var filled: Int { [q1, q2, q3].filter { !trimmed($0).isEmpty }.count }

    private func run() {
        guard let input = store.state.diagnoseInput(today: store.today, q1: trimmed(q1), q2: trimmed(q2), q3: trimmed(q3)) else { return }
        call.run(.diagnose, input)
    }

    private func question(_ title: String, chips: [String], text: Binding<String>) -> some View {
        AIQuestion(title: title) {
            ChipFlow(items: chips, accent: false, selected: trimmed(text.wrappedValue)) { text.wrappedValue = $0 }
            AIInput(placeholder: "自己寫也可以", text: text)
        }
    }
}

// 任務 5「這週看什麼」拿掉了：週回顧改由程式照字串表寫「這週的田」（.analytics/00 閘門 0）。

// MARK: 任務 6 季稽核（完整版）

struct AuditSheet: View {
    @Environment(Store.self) private var store
    @State private var satisfied = ""
    @State private var change = ""
    @State private var call = AICall<AuditOutput>()

    var body: some View {
        SheetFrame(full: true, close: true) {
            if call.needsConsent {
                AIConsentPage(agree: { call.consented() }, decline: { call.declined() })
            } else {
                form
                AIStatus(call: call)
                if let o = call.output { answer(o) }
            }
        }
        .onDisappear { call.cancel() }
    }

    @ViewBuilder
    private var form: some View {
        SheetTitle("季稽核")
        SheetNote("一季看一次。只選一條路：維持、加量、換情境或退場。")
        if let why = store.state.habit?.why, !why.isEmpty {
            Card { RowLabel(text: "你說這是為了", mini: why) }
        }
        AIQuestion(title: "這一季它帶來了什麼？滿意嗎？") {
            AIInput(placeholder: "寫了很多，但大多是零散筆記，沒有一篇發出去", text: $satisfied, limit: 300)
        }
        AIQuestion(title: "下一季時機、地點、作息會變嗎？") {
            AIInput(placeholder: "下一季會去外地住兩個月", text: $change, limit: 300)
        }
        if !call.isLoading {
            DomyButton(call.output == nil ? "做稽核" : "再做一次",
                       variant: call.output == nil ? .primary : .secondary,
                       disabled: trimmed(satisfied).isEmpty) {
                guard let input = store.state.auditInput(today: store.today, satisfied: trimmed(satisfied), contextChange: trimmed(change)) else { return }
                call.run(.audit, input)
            }
        }
    }

    @ViewBuilder
    private func answer(_ o: AuditOutput) -> some View {
        Card {
            RowLabel(text: "這一季走", value: o.pathLabel)
            RowSep()
            Text(o.change)
                .domyType(Ty.body)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Sp.s4)
                .padding(.vertical, Sp.s3)
        }
        Foot(o.why)
        if !o.warn.isEmpty { WarnBox { Text(o.warn) } }
    }
}

// MARK: 完整版

struct PaywallSheet: View {
    private let purchases = Purchases.shared

    var body: some View {
        SheetFrame(full: true) {
            VStack(spacing: Sp.s3) {
                PotatoView(width: 96) // domy-ignore: 插畫尺寸
                SheetTitle("薯記完整版")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Sp.s4)
            .background(Theme.tint, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
            SheetNote("一次買斷，不訂閱。按住餵一顆、這週的週報這些一直免費。AI 幫忙想用點數，跟完整版分開。")
            Card {
                feature("square.grid.2x2", "更多習慣格", "同時養到 \(Store.fullHabits) 個習慣（免費 \(Store.freeHabits) 個）")
                RowSep()
                feature("leaf", "季稽核", "一季一次，選維持、加量、換情境或退場")
                RowSep()
                feature("rectangle.on.rectangle", "小工具", "桌面和鎖定畫面看得到你的習慣、今天餵了沒")
            }
            if purchases.isFull {
                DomyInfoStrip(text: "這台裝置已經是完整版了。")
            } else {
                VStack(spacing: Sp.s2) {
                    DomyButton(buyTitle, disabled: purchases.busy) {
                        Task { await purchases.buy() }
                    }
                    DomyButton("恢復購買", variant: .quiet, size: .compact) {
                        Task { await purchases.restore() }
                    }
                }
            }
            if let m = purchases.message { Foot(m) }
        }
        .task { await purchases.loadProduct() }
    }

    private func feature(_ icon: String, _ title: String, _ mini: String) -> some View {
        HStack(alignment: .top, spacing: Sp.s3) {
            Image(systemName: icon)
                .font(Ty.callout.font)
                .foregroundStyle(Theme.strong)
                .frame(width: Sp.s8, height: Sp.s8)
                .background(Theme.soft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                Text(title).domyType(Ty.body).foregroundStyle(Theme.fg)
                Text(mini)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s3)
        .accessibilityElement(children: .combine)
    }

    private var buyTitle: String {
        if purchases.busy { return "處理中⋯" }
        if let p = purchases.product { return "買完整版 \(p.displayPrice)" }
        return "買完整版"
    }
}

// MARK: AI 點數

/// 點數用完時，失敗那句下面這一顆
struct BuyCreditsButton: View {
    @State private var shopping = false

    var body: some View {
        DomyButton("買點數", variant: .secondary) { shopping = true }
            .sheet(isPresented: $shopping) { CreditsSheet() }
    }
}

/// 買點數。點數記在伺服器，換手機也在；連電腦的 Claude 不用點數
struct CreditsSheet: View {
    private let credits = Credits.shared

    var body: some View {
        SheetFrame {
            SheetTitle("AI 點數")
            Card {
                RowLabel(text: "現在", value: credits.balanceText ?? "⋯")
                    .accessibilityElement(children: .combine)
            }
            SheetNote("規劃一個習慣 3 點，找對手與犒賞 2 點，季稽核 5 點，其他每次 1 點。點數不會過期，連電腦的 Claude 不用點數。")
            VStack(spacing: Sp.s2) {
                if credits.products.isEmpty {
                    DomyButton("連不到 App Store", disabled: true) {}
                } else {
                    ForEach(credits.products, id: \.id) { p in
                        DomyButton(title(p), disabled: credits.busy) {
                            Task { await credits.buy(p) }
                        }
                    }
                }
            }
            if let m = credits.message { Foot(m) }
        }
        .task {
            credits.message = nil
            await credits.loadProducts()
            await credits.refresh()
        }
    }

    private func title(_ p: Product) -> String {
        if credits.busy { return "處理中⋯" }
        return "\(Credits.packs[p.id] ?? 0) 點 \(p.displayPrice)"
    }
}
