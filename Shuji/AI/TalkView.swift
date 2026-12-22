import SwiftUI

// 跟蛋對答（任務 8；2026-12-22 說話的從地瓜換成一顆蛋）：首次設定、重新規劃、加一個、想下一個要養什麼都用這一頁。
// 一頁一題，AI 直接給答案，人只要點；都不是才自己填。
// 樣子照改版研究 2026-11-28 第 2、6 項與畫布 Talk-1、Talk-Wait：
// 頂列左右兩顆白圓、中間一點一步；第 2 到 6 步選項接在卡下由上往下排，出口釘在底部；等 AI 時選項位置放三個空框。

struct TalkView: View {
    @Environment(Store.self) private var store
    @Environment(\.domyInSheet) private var inSheet
    @Bindable var model: TalkModel
    /// 只挑最小一步放進排隊，不種、不碰現在的習慣
    var queueOnly = false
    /// 首次設定：第 1 步左上空著，小字自我介紹
    var firstTime = false
    /// 按「不種了」之後。關掉整頁；首次設定沒地方回，就回第 1 步重來（PlantFlow 決定）
    var onCancel: () -> Void = {}
    /// 改成自己填那兩格。排隊不用（它只要一句，在這頁打）
    var onManual: (() -> Void)? = nil
    /// 有給才在第 1 步右上放「⋯」（連電腦的 Claude、從備份還原）
    var onRestore: (() -> Void)? = nil
    /// 種好了（排隊：排好了）
    var onDone: () -> Void

    @State private var connecting = false
    /// 連電腦那頁一打開就開相機（電腦重開過、要重新掃描）
    @State private var rescan = false
    /// 這次開連電腦那頁時換了連線：關掉後接著再問一次
    @State private var relinked = false
    @State private var quitting = false
    @FocusState private var writing: Bool
    @AccessibilityFocusState private var reading: Bool
    private let ai = AIClient.shared

    private static let inputID = "input"
    private static let potato: CGFloat = 150 // domy-ignore: 插畫尺寸
    /// 最後一頁蛋說的那一句：答完進今天頁，蛋在中間，餵第一顆牠才孵出來
    static let hatchLine = "做完第一次，餵我一顆地瓜，我就孵出來。"
    private static let optionHeight = Sz.button + Sp.s2
    private static let inputHeight = Sz.button + Sp.s1

    var body: some View {
        VStack(spacing: 0) {
            topBar
            GeometryReader { geo in
                ScrollViewReader { reader in
                    ScrollView {
                        Group {
                            if model.needsConsent {
                                // 同意頁在這一頁原地換上來，不另外疊一張卡
                                AIConsentPage(agree: { model.agree() }, decline: {
                                    model.decline()
                                    manual()
                                })
                                .padding(.top, Sp.s6)
                            } else {
                                talk
                            }
                        }
                        .padding(.horizontal, Sz.screenMargin)
                        .padding(.bottom, Sp.s6)
                        .frame(maxWidth: Theme.contentMaxWidth)
                        .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
                        .contentShape(Rectangle())
                        .onTapGesture { writing = false }
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                    // 鍵盤升起來之後，輸入框整條露出來
                    .onChange(of: geo.size.height) { _, _ in
                        guard writing else { return }
                        withAnimation(Feel.transition) { reader.scrollTo(TalkView.inputID, anchor: UnitPoint(x: 0.5, y: 0.96)) }
                    }
                }
            }
            if showsLinks { links }
        }
        .background(pageFill.ignoresSafeArea())
        .animation(Feel.transition, value: screen)
        .onChange(of: screen) { _, _ in moveReading() }
        // 連上電腦（或重新掃描換了一條）就把連電腦那頁收起來
        .onChange(of: ai.bridge) { old, new in
            guard connecting, new != nil, new != old else { return }
            relinked = true
            connecting = false
        }
        .sheet(isPresented: $connecting, onDismiss: { connectClosed() }) { connectSheet }
        .quitConfirm($quitting) { quit() }
        // 關掉這頁（排隊那張滑掉、整頁關掉、改成自己填）時，還在等的那一句不等了。
        // 這頁不推子頁；開的都是 sheet（不會觸發 onDisappear），cancel 沒在等就不動
        .onDisappear { model.cancel() }
    }

    private var cardFill: Color { inSheet ? Theme.sheetInner : Theme.surface }
    private var pageFill: Color { inSheet ? Theme.sheetBackground : Theme.canvas }

    // MARK: 上面那一排

    /// 第 1 步：首次設定左上空著，其他左上「取消」，右上「⋯」。第 2 步以後左上「上一步」、右上「取消」
    private var topBar: some View {
        FlowTopBar(current: current, total: total) {
            if atFirst {
                if !firstTime { RoundIconButton("xmark", label: "取消") { cancel() } }
            } else {
                RoundIconButton("chevron.left", label: "上一步") {
                    writing = false
                    model.back()
                }
            }
        } right: {
            if atFirst {
                moreMenu
            } else {
                RoundIconButton("xmark", label: "取消") { cancel() }
            }
        }
    }

    private var atFirst: Bool { model.step == .goal }

    /// 一點一步，照實際會問的步數（第 6 項改法 4）
    private var current: Int { queueOnly ? min(model.step.rawValue, 2) : model.position }
    private var total: Int { queueOnly ? 2 : model.total }

    /// 第 1 步右上：連電腦的 Claude、從備份還原（多米 2026-12-09 定）
    @ViewBuilder
    private var moreMenu: some View {
        if let onRestore {
            Menu {
                Button("連電腦的 Claude") { openConnect(scan: false) }
                Button("從備份還原") { onRestore() }
            } label: {
                Image(systemName: "ellipsis")
                    .font(Ty.headline.font)
                    .foregroundStyle(Theme.fg)
                    .frame(width: Sz.iconButton, height: Sz.iconButton)
                    .background(cardFill, in: Circle())
                    .contentShape(Circle())
            }
            .accessibilityLabel("更多")
        }
    }

    // MARK: 對答

    private var talk: some View {
        VStack(spacing: Sp.s3) {
            if let said = model.bubble { AnswerBubble(text: said) }
            TalkEgg(kind: eggKind, width: TalkView.potato, thinking: isWaiting, label: isWaiting ? waitingText : nil)
            card
            if listsOptions {
                pickArea
                    .padding(.top, Sp.s6 - Sp.s3)
            } else {
                Spacer(minLength: Sp.s2)
                controls
            }
        }
        .padding(.top, Sp.s3)
    }

    private var isWaiting: Bool { model.phase == .waiting }

    /// 照現在答的字，開始養的時候會派到哪一隻：蛋先用牠的顏色，進今天頁就是同一顆
    private var eggKind: SlimeKind {
        store.state.slimeKindPreview(name: model.goal, floor: model.floor, today: store.today)
    }

    /// 第 2 到 6 步（挑一個）照常或在等：選項接在卡下面由上往下排，出口在底部那一列
    private var listsOptions: Bool {
        guard model.step.picks else { return false }
        switch model.phase {
        case .ready, .waiting: return true
        case .failed, .unfit: return false
        }
    }

    @ViewBuilder
    private var card: some View {
        switch model.phase {
        case .unfit(let referral):
            ReferralCard(text: referral)
                .accessibilityFocused($reading)
        case .failed(let message):
            let parts = TalkView.split(message)
            cardBox {
                big(parts.first, style: Ty.title1)
                if !parts.rest.isEmpty { small(parts.rest) }
            }
        case .ready, .waiting:
            cardBox {
                if !words.lead.isEmpty { small(words.lead) }
                // 在算天數的時候先不寫天數
                if !(isWaiting && model.step == .plan) {
                    big(words.big, style: Ty.title1)
                    if model.step == .plan { planExtras }
                    if !words.foot.isEmpty { small(words.foot) }
                    if model.step == .plan { small(TalkView.hatchLine) }
                }
            }
        }
    }

    /// 最後那頁：擋住什麼、做完給自己什麼。跳過的不寫
    @ViewBuilder
    private var planExtras: some View {
        if !model.block.isEmpty { small("擋住：\(model.block)") }
        if !model.reward.isEmpty { small("做完：\(model.reward)") }
    }

    /// 第一句放大，其他的是怎麼辦
    private static func split(_ message: String) -> (first: String, rest: String) {
        guard let dot = message.firstIndex(of: "。") else { return (message, "") }
        return (String(message[..<dot]), String(message[message.index(after: dot)...]))
    }

    private func cardBox<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1) { content() }
            .padding(Sp.s6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardFill, in: RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous))
    }

    private func small(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.body)
            .foregroundStyle(Theme.fg2)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func big(_ text: String, style: DomyTypeStyle) -> some View {
        Text(text)
            .domyType(style)
            .foregroundStyle(Theme.fg)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($reading)
    }

    private struct Words {
        var lead: String
        var big: String
        var foot: String
    }

    private static let offTopicLead = "這個我不會，我只懂養習慣。"

    private var words: Words {
        var w = baseWords
        // 偏題退回這一步：先講一句只懂養習慣
        if model.offTopic != nil { w.lead = TalkView.offTopicLead }
        return w
    }

    private var baseWords: Words {
        switch model.step {
        case .goal:
            // 首次以外不再自我介紹（第 6 項改法 5）
            return Words(lead: firstTime ? "我是一顆蛋，還沒孵出來。" : "", big: "你想養成什麼？", foot: "")
        case .floor:
            return Words(lead: model.floorOffer.lead.isEmpty ? "最累那天也做得到的是？" : model.floorOffer.lead,
                         big: model.showsInput ? "打一個最小的" : "挑一個最小的", foot: "")
        case .trigger:
            return Words(lead: model.triggerOffer.lead.isEmpty ? "每天一定會做的是？" : model.triggerOffer.lead,
                         big: "接在它後面", foot: "")
        case .rival:
            return Words(lead: model.offer.lead.isEmpty ? "那個時候，最常把你拉走的是？" : model.offer.lead,
                         big: "誰會跟它搶？", foot: "")
        case .block:
            return Words(lead: model.offer.lead.isEmpty ? "前一晚做好，那一刻就不用忍" : model.offer.lead,
                         big: "先把它擋開", foot: "")
        case .reward:
            return Words(lead: model.offer.lead.isEmpty ? "做完馬上就有的" : model.offer.lead,
                         big: "做完給自己什麼？", foot: "")
        case .plan:
            let n = model.days ?? HabitDifficulty.medium.days
            return Words(lead: "\(model.trigger)，就\(model.floor)。", big: "預估 \(n) 天",
                         foot: TalkModel.dueLine(today: store.today, days: n))
        }
    }

    // MARK: 卡下面那一區（第 1 步、種下去、出錯）

    private var controls: some View {
        VStack(spacing: Sp.s3) {
            switch model.phase {
            case .unfit:
                DomyButton("換一件事", variant: .secondary) { model.restart() }
            case .failed(let message):
                if message == AIClient.rescanMessage {
                    // 電腦重開過：直接重新掃描（1-15）
                    DomyButton("重新掃描") { openConnect(scan: true) }
                } else {
                    if model.outOfCredits { BuyCreditsButton() }
                    DomyButton("再試一次") { model.retry() }
                }
                DomyButton("自己填", variant: .plain) { manual() }
            case .ready, .waiting:
                stepControls
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var stepControls: some View {
        switch model.step {
        case .goal:
            goalControls
        case .floor, .trigger, .rival, .block, .reward:
            // 這幾步在卡下面的選項區（pickArea）
            EmptyView()
        case .plan:
            if isWaiting { placeholder } else { option("開始養", primary: true) { plant() } }
        }
    }

    /// 第 1 步：輸入框不動，正上方 8 一顆「自己填」，打字、鍵盤升起都留著（第 2 項改法 1）
    @ViewBuilder
    private var goalControls: some View {
        if model.showsInput {
            VStack(spacing: Sp.s2) {
                DomyButton("自己填", variant: .plain) { manual() }
                inputRow
            }
        } else {
            ForEach(TalkModel.presets, id: \.self) { p in
                option(p) { send(p) }
            }
            DomyButton("自己填", variant: .plain) { manual() }
        }
    }

    // MARK: 第 2 到 6 步的選項區

    private var pickArea: some View {
        VStack(spacing: Sp.s3) {
            if isWaiting {
                // 等 AI：選項的位置先放三個淡色空框，只是裝飾（第 6 項改法 1）
                ForEach(0..<3, id: \.self) { _ in placeholder }
            } else if model.showsInput {
                if model.draftNegative {
                    WarnBox { Text(Wording.negativeWarning) }
                }
                inputRow
            } else {
                ForEach(model.offer.options, id: \.self) { o in
                    option(o) { pick(o) }
                }
            }
        }
    }

    private var placeholder: some View {
        RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous)
            .fill(Theme.surfaceMuted)
            .frame(maxWidth: .infinity)
            .frame(height: TalkView.optionHeight)
            .accessibilityHidden(true)
    }

    // MARK: 底部那一列（第 2 到 6 步）

    /// 釘在畫面底部、安全區上方 12，不跟著選項數量跑；等 AI 的時候也按得到（第 6 項改法 2）
    private var showsLinks: Bool {
        guard !model.needsConsent, listsOptions else { return false }
        return !model.showsInput || model.step.skippable
    }

    private var links: some View {
        // 字寬進位會少不到 1 點就折成兩行：鎖一行，差那一點用縮字補
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Sp.s6) { linkButtons }
            VStack(spacing: 0) { linkButtons }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.9)
        .padding(.horizontal, Sz.screenMargin)
        .padding(.bottom, Sp.s3)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var linkButtons: some View {
        if model.phase == .ready, !model.showsInput {
            DomyButton("換一批", variant: .plain) { model.more() }
        }
        if !model.showsInput {
            DomyButton("都不是，自己填", variant: .plain) { typeOwn() }
        }
        if model.step.skippable {
            DomyButton("先不用", variant: .plain) {
                writing = false
                model.skip()
            }
        }
    }

    private func option(_ title: String, primary: Bool = false, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous)
        return Button {
            Haptic.select()
            action()
        } label: {
            Text(title)
                .domyType(Ty.headline)
                .foregroundStyle(primary ? Theme.onAccent : Theme.fg)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Sp.s5)
                .padding(.vertical, Sp.s3)
                .frame(maxWidth: .infinity, minHeight: TalkView.optionHeight)
                .background(primary ? Theme.accent : cardFill, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
    }

    private var inputRow: some View {
        HStack(spacing: Sp.s2) {
            TextField("寫在這裡", text: $model.draft)
                .focused($writing)
                .submitLabel(.send)
                .autocorrectionDisabled()
                .onSubmit { sendDraft() }
                .onChange(of: model.draft) { _, v in
                    if v.count > model.draftLimit { model.draft = String(v.prefix(model.draftLimit)) }
                }
                .domyType(Ty.body)
                .foregroundStyle(Theme.fg)
                .tint(Theme.accent)
                .padding(.horizontal, Sp.s5)
                .frame(minHeight: TalkView.inputHeight)
                .background(cardFill, in: Capsule())
                .accessibilityLabel(words.big)
            Button { sendDraft() } label: {
                Image(systemName: "arrow.up")
                    .font(Ty.title3.font)
                    .foregroundStyle(model.canSend ? Theme.onAccent : Theme.disabled)
                    .frame(width: TalkView.inputHeight, height: TalkView.inputHeight)
                    .background(model.canSend ? Theme.accent : Theme.surfaceMuted, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(DomyPressStyle())
            .disabled(!model.canSend)
            .accessibilityLabel("送出")
        }
        .id(TalkView.inputID)
    }

    /// 等 AI 時念給讀屏聽（畫面上不寫，靠蛋上面三個點和空框表示在等）
    private var waitingText: String {
        switch model.step {
        case .goal, .floor: return "在想最小的一步"
        case .trigger: return "在想接在哪裡"
        case .rival: return "在想誰會跟它搶"
        case .block: return "在想怎麼擋開"
        case .reward: return "在想做完給你什麼"
        case .plan: return "在算要多久"
        }
    }

    // MARK: 連電腦

    private var connectSheet: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                RoundIconButton("xmark", label: "關掉") { connecting = false }
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, Sp.s4)
            AIHubView(scanFirst: rescan)
        }
        .environment(\.domyBottomInset, Sp.s8)
        .fullSheet()
        .tint(Theme.accent)
    }

    private func openConnect(scan: Bool) {
        writing = false
        rescan = scan
        relinked = false
        connecting = true
    }

    private func connectClosed() {
        rescan = false
        guard relinked else { return }
        relinked = false
        // 重新掃描接上了：剛剛那一題接著再問一次
        if case .failed = model.phase { model.retry() }
    }

    // MARK: 動作

    private func sendDraft() {
        guard model.canSend else { return }
        writing = false
        switch model.step {
        case .goal: send(model.draftValue)
        case .floor, .trigger, .rival, .block, .reward: pick(model.draftValue)
        case .plan: break
        }
    }

    private func send(_ goal: String) {
        writing = false
        guard ai.isAvailable else {
            // 沒有 AI：直接進自己填，剛打的那句帶過去（第 2 項改法 2）
            model.draft = goal
            manual()
            return
        }
        model.submitGoal(goal)
    }

    private func pick(_ text: String) {
        if model.step != .floor {
            model.pick(text)
        } else if queueOnly {
            store.addQueue(TalkModel.clip(text, PlanInput.floorLimit))
            store.show("排進去了。")
            onDone()
        } else {
            model.pickFloor(text)
        }
    }

    private func typeOwn() {
        model.typeOwn()
        focusSoon()
    }

    /// 自己填：排隊留在這頁打最小一步；其他換成自己填那兩格，答過的、第 1 步打的字都帶過去
    private func manual() {
        writing = false
        if queueOnly {
            model.ownFloor()
            focusSoon()
        } else {
            model.leave()
            onManual?()
        }
    }

    /// 答過任何一題才問一次；還沒答就直接關
    private func cancel() {
        writing = false
        if model.hasAnswers { quitting = true } else { quit() }
    }

    private func quit() {
        model.cancel()
        onCancel()
    }

    /// 等輸入框畫好再給焦點
    private func focusSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { writing = true }
    }

    private func plant() {
        guard let days = model.days, !model.floor.isEmpty, !model.trigger.isEmpty else { return }
        Haptic.bloom()
        // 先拿掉排隊那一句，再種（種下去畫面就換掉了）
        store.removeQueue(model.goal)
        store.plant(floor: model.floor, trigger: model.trigger, estimatedDays: days,
                    rival: model.rival, block: model.block, reward: model.reward, name: model.goal)
        onDone()
    }

    // MARK: 旁白

    /// 換了一頁就變，旁白移到新的大字
    private var screen: String {
        let kind: String
        switch model.phase {
        case .ready: kind = "ready"
        case .waiting: kind = "waiting"
        case .failed: kind = "failed"
        case .unfit: kind = "unfit"
        }
        return "\(model.step.rawValue)|\(kind)|\(model.offTopicCount)|\(model.needsConsent)|\(model.offer.options.first ?? "")"
    }

    private func moveReading() {
        reading = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { reading = true }
    }
}

// MARK: 對答與自己填共用的零件

/// 頂列：左一顆、中間進度點、右一顆。沒有的那邊留一顆圓鈕的空位，進度點才會置中
struct FlowTopBar<Left: View, Right: View>: View {
    var current: Int
    var total: Int
    @ViewBuilder var left: Left
    @ViewBuilder var right: Right

    var body: some View {
        HStack(spacing: Sp.s2) {
            left.frame(width: Sz.iconButton, height: Sz.iconButton)
            Spacer(minLength: 0)
            StepDots(current: current, total: total)
            Spacer(minLength: 0)
            right.frame(width: Sz.iconButton, height: Sz.iconButton)
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.vertical, Sp.s2)
        .frame(maxWidth: Theme.contentMaxWidth)
    }
}

/// 進度一點一步：做完的實心點、現在這步實心膠囊、還沒到的空心圈。用介面梅紫，不用葉綠（第 6 項改法 4）
struct StepDots: View {
    var current: Int
    var total: Int

    private static let dot: CGFloat = 6 // domy-ignore: 進度點 6×6（改版研究畫面共用規則）

    var body: some View {
        HStack(spacing: Sp.s2) {
            ForEach(1...max(total, 1), id: \.self) { i in
                if i < current {
                    Circle()
                        .fill(Theme.accent)
                        .frame(width: StepDots.dot, height: StepDots.dot)
                } else if i == current {
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: Sp.s5, height: StepDots.dot)
                } else {
                    Circle()
                        .strokeBorder(Theme.fg2, lineWidth: Sz.hairline * 1.5)
                        .frame(width: StepDots.dot, height: StepDots.dot)
                }
            }
        }
        .animation(Feel.change, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("第 \(current) 步，共 \(total) 步")
    }
}

/// 上一步答的那句，靠右的小泡泡
struct AnswerBubble: View {
    var text: String

    var body: some View {
        Text(text)
            .domyType(Ty.body)
            .foregroundStyle(Theme.strong)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .background(Theme.soft, in: RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous))
            .padding(.leading, Sp.s12)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityLabel("你說：\(text)")
    }
}

extension View {
    /// 答過題才按取消：動作表單「不養了」「繼續回答」
    func quitConfirm(_ shown: Binding<Bool>, quit: @escaping () -> Void) -> some View {
        confirmationDialog("不養了", isPresented: shown, titleVisibility: .hidden) {
            Button("不養了", role: .destructive) { quit() }
            Button("繼續回答", role: .cancel) {}
        }
    }
}

/// 對答裡說話的那顆蛋（2026-12-22 取代 TalkPotato）：跟今天頁還沒餵時那顆同一個畫法（SlimeView 的蛋）。
/// thinking：蛋上面三個點輪流亮，開了「減少動態」就停著不動。
/// 位子跟原本地瓜一樣是 寬 × 130/180，蛋靠底站；哪一隻的蛋都佔一樣大，換顏色版面不跳
struct TalkEgg: View {
    var kind: SlimeKind
    var width: CGFloat
    var thinking: Bool = false
    /// 給讀屏念的一句（等 AI 時念在想什麼）；nil 就整個藏起來
    var label: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let beat: Double = 0.4
    /// 蛋那張圖的寬佔位子多寬（蛋本身是圖寬的一半、高是圖寬的 0.62）
    private static let eggScale: CGFloat = 0.8

    var body: some View {
        let slot: CGSize = CGSize(width: width, height: width * 130 / 180)
        // 還沒餵過：顏色跟今天頁那顆一樣淡（ease 0），沒有基因
        let look: SlimeLook = SlimeLook(kind: kind, stage: SlimeStage.egg, ease: 0, traits: [])
        ZStack(alignment: .top) {
            Color.clear
            SlimeView(look: look, width: width * TalkEgg.eggScale)
                .frame(width: slot.width, height: slot.height, alignment: .bottom)
            if thinking { dots }
        }
        .frame(width: slot.width, height: slot.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? "")
        .accessibilityHidden(label == nil)
    }

    @ViewBuilder
    private var dots: some View {
        if reduceMotion {
            dotRow(lit: nil)
        } else {
            TimelineView(.periodic(from: .now, by: TalkEgg.beat)) { context in
                dotRow(lit: Int(context.date.timeIntervalSinceReferenceDate / TalkEgg.beat) % 3)
            }
        }
    }

    private func dotOpacity(_ i: Int, lit: Int?) -> Double {
        if let lit { return lit == i ? 1 : 0.4 }
        return [1.0, 0.7, 0.4][i]
    }

    private func dotRow(lit: Int?) -> some View {
        HStack(spacing: Sp.s2) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Theme.fg2)
                    .opacity(dotOpacity(i, lit: lit))
                    .frame(width: Sp.s2, height: Sp.s2)
            }
        }
    }
}

/// 有眼睛的地瓜（回來卡 BackSheet 還在用；對答 2026-12-22 改用 TalkEgg）。thinking：眼睛變三個點輪流亮，開了「減少動態」就停著不動
struct TalkPotato: View {
    var width: CGFloat
    var thinking = false
    /// 給讀屏念的一句（等 AI 時念在想什麼）；nil 就整個藏起來
    var label: String? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let beat = 0.4

    var body: some View {
        Group {
            if thinking && !reduceMotion {
                TimelineView(.periodic(from: .now, by: TalkPotato.beat)) { context in
                    drawing(lit: Int(context.date.timeIntervalSinceReferenceDate / TalkPotato.beat) % 3)
                }
            } else {
                drawing(lit: nil)
            }
        }
        .frame(width: width, height: width * 130 / 180)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label ?? "")
        .accessibilityHidden(label == nil)
    }

    private func dotOpacity(_ i: Int, lit: Int?) -> Double {
        if let lit { return lit == i ? 1 : 0.4 }
        return [1.0, 0.7, 0.4][i]
    }

    /// 地瓜是 D（跟土裡那顆同一個），位子維持原本的 寬 × 130/180，換造型版面不跳
    private func drawing(lit: Int?) -> some View {
        PotatoFace(dots: thinking ? (0..<3).map { dotOpacity($0, lit: lit) } : nil)
    }
}
