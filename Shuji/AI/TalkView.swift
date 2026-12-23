import SwiftUI

// 跟蛋對答（任務 8；2026-12-22 說話的從地瓜換成一顆蛋）：首次設定、重新規劃、加一個、想下一個要養什麼都用這一頁。
// 一頁一題，AI 直接給答案，人只要點；都不是才自己填。
// 樣子照介面重新規劃 2026-12-23（docs/介面重新規劃-規格.md 三、9，畫板 Onboarding）：
// 頂列在牆上（左右兩顆紙色圓、中間一點一步）；下面是窗台，蛋坐在墊布上，牠說的那句是頭上的泡泡；
// 問的那句大字、選項（紙色、高 52）放在木櫃上；出口釘在底部；等 AI 時選項位置放三個空框。
// 同意頁沒有窗台，照舊是牆底紙卡。

struct TalkView: View {
    @Environment(Store.self) private var store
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
    /// 蛋的位子多寬（TalkEgg 的 width；蛋本身是它的四成寬，照畫板是 72）
    private static let egg: CGFloat = 180 // domy-ignore: 插畫尺寸
    /// 窗台那條線（蛋坐的地方）離捲動內容的頂多高。寫死，不跟畫面高走：鍵盤升起來窗戶才不會跟著縮
    private static let sky: CGFloat = 208 // domy-ignore: 插畫位置
    /// 蛋的底在窗台線下面多少（跟今天頁一樣，坐在墊布中間）
    private static let foot: CGFloat = 10 // domy-ignore: 插畫位置
    /// 木櫃面的上緣離捲動內容的頂多高（HomeScene 的木櫃從這裡開始畫）
    private static var counterTop: CGFloat { sky - HomeScene.sillRise + HomeScene.sillHeight - 1 }
    /// 牆往上多鋪多少：往下拉的時候不會露出後面的木櫃
    private static let overscroll: CGFloat = 600 // domy-ignore: 只是把牆鋪出畫面外
    /// 最後一頁蛋說的那一句：答完進今天頁是一顆蛋，做第一次牠才孵出來
    static let hatchLine = "做第一次，我就孵出來。"
    /// 木櫃上的選項多高（畫板 52）
    private static let optionHeight = Sz.row
    private static let inputHeight = Sz.button + Sp.s1

    var body: some View {
        VStack(spacing: 0) {
            // 頂列在牆上（整頁的底是木櫃，這一條自己鋪牆，連狀態列那一段）
            topBar
                .frame(maxWidth: .infinity)
                .background(Theme.wall.ignoresSafeArea(edges: .top))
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
                                .padding(.horizontal, Sz.screenMargin)
                                .padding(.bottom, Sp.s6)
                                .frame(maxWidth: Theme.contentMaxWidth)
                            } else {
                                talk(width: geo.size.width)
                            }
                        }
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
        .background { pageFill }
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

    /// 整頁的底：對答是木櫃（上半的牆、窗、窗台跟著內容捲，在 stage 裡）；同意頁是牆。
    /// 鋪到安全區外、鍵盤後面，手勢條那一段也是木櫃
    @ViewBuilder
    private var pageFill: some View {
        if model.needsConsent {
            Theme.wall.ignoresSafeArea()
        } else {
            Image("Home-Front")
                .resizable()
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
    }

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
                    .background(Theme.paper, in: Circle())
                    .contentShape(Circle())
            }
            .accessibilityLabel("更多")
        }
    }

    // MARK: 對答

    /// 上面是窗台那一景，下面木櫃上由上往下排：剛答的那句、問的大字、選項或按鈕。
    /// 問的大字到第一個選項隔 24（畫板），其他隔 12
    private func talk(width: CGFloat) -> some View {
        ZStack(alignment: .top) {
            stage(width: width)
            VStack(spacing: Sp.s3) {
                if let said = model.bubble { AnswerBubble(text: said) }
                card
                Group {
                    if listsOptions { pickArea } else { controls }
                }
                .padding(.top, Sp.s3)
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, TalkView.counterTop + Sp.s6)
            .padding(.bottom, Sp.s6)
            .frame(maxWidth: Theme.contentMaxWidth)
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var isWaiting: Bool { model.phase == .waiting }

    // MARK: 窗台

    /// 窗台那一景：牆、窗、窗台（HomeScene，跟今天頁同一個），蛋坐在墊布上，牠說的那句在頭上。
    /// 木櫃是整頁的底（pageFill），這裡只畫到櫃面上緣
    private func stage(width: CGFloat) -> some View {
        let kind: SlimeKind = eggKind
        // 蛋的位子頂端：蛋的底踩在窗台線下面 foot
        let top: CGFloat = TalkView.sky + TalkView.foot - TalkEgg.foot(kind, width: TalkView.egg)
        let head: CGFloat = top + TalkEgg.head(kind, width: TalkView.egg)
        return ZStack(alignment: .top) {
            Color.clear
                .frame(height: TalkView.counterTop)
                .background(alignment: .bottom) {
                    Theme.wall.frame(height: TalkView.counterTop + TalkView.overscroll)
                }
            HomeScene(view: store.homeView, sky: TalkView.sky, width: width, moving: true)
                .frame(width: width, height: TalkView.counterTop + Sz.hairline, alignment: .top)
            TalkEgg(kind: kind, width: TalkView.egg, thinking: isWaiting, label: isWaiting ? waitingText : nil)
                .padding(.top, max(0, top))
            if let line = eggLine {
                // 泡泡的尖角落在蛋頭上 8；字多就往上長
                SlimeBubble(text: line, name: "蛋")
                    .padding(.horizontal, Sz.screenMargin)
                    .frame(maxWidth: Theme.contentMaxWidth)
                    .frame(height: max(SlimeBubble.height + SlimeBubble.tail, head - Sp.s2), alignment: .bottom)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: TalkView.counterTop, alignment: .top)
    }

    /// 蛋頭上泡泡裡那一句：這一步的開場白；最後一頁是孵出來那一句。在等（頭上是三個點）、出錯、轉介的時候不說話
    private var eggLine: String? {
        guard model.phase == .ready else { return nil }
        if model.step == .plan { return TalkView.hatchLine }
        return words.lead.isEmpty ? nil : words.lead
    }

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
            big(parts.first)
            if !parts.rest.isEmpty { note { small(parts.rest) } }
        case .ready, .waiting:
            // 在算天數的時候先不寫天數
            if !(isWaiting && model.step == .plan) { big(words.big) }
            if model.step == .plan { planNote }
        }
    }

    /// 最後那頁的紙卡：開關句、擋住什麼、做完給自己什麼、大約哪天養成。在算天數的時候只有開關句
    private var planNote: some View {
        note {
            Text(words.lead)
                .domyType(Ty.headline)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if !isWaiting {
                planExtras
                if !words.foot.isEmpty { small(words.foot) }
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

    /// 木櫃上的紙卡：要讀的那幾行（計畫、出錯之後怎麼辦）放這裡，不直接寫在木頭上
    private func note<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1) { content() }
            .paperCard()
    }

    /// 紙卡裡的次字
    private func small(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.body)
            .foregroundStyle(Theme.sub)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 木櫃上的大字（這一步問的那句）：cream，靠左
    private func big(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.title2)
            .fontWeight(.bold)
            .foregroundStyle(Theme.cream)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                // 木櫃上的主要動作用紙色按鈕（梅紫壓在木頭上看不清楚）
                if message == AIClient.rescanMessage {
                    // 電腦重開過：直接重新掃描（1-15）
                    PaperButton("重新掃描", fullWidth: true) { openConnect(scan: true) }
                } else {
                    if model.needsFull { FullVersionButton() }
                    PaperButton("再試一次", fullWidth: true) { model.retry() }
                }
                woodLink("自己填") { manual() }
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
            if isWaiting {
                placeholder(height: Theme.mainButton, radius: Theme.mainButton / 2)
            } else {
                PaperButton("開始養", fullWidth: true) { plant() }
            }
        }
    }

    /// 第 1 步：輸入框不動，正上方 8 一顆「自己填」，打字、鍵盤升起都留著（第 2 項改法 1）
    @ViewBuilder
    private var goalControls: some View {
        if model.showsInput {
            VStack(spacing: Sp.s2) {
                woodLink("自己填") { manual() }
                inputRow
            }
        } else {
            ForEach(TalkModel.presets, id: \.self) { p in
                option(p) { send(p) }
            }
            woodLink("自己填") { manual() }
        }
    }

    // MARK: 第 2 到 6 步的選項區

    private var pickArea: some View {
        VStack(spacing: Sp.s3) {
            if isWaiting {
                // 等 AI：選項的位置先放三個空框，只是裝飾（第 6 項改法 1）
                ForEach(0..<3, id: \.self) { _ in placeholder() }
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

    /// 等 AI 的空框：cream 細框（跟木櫃上不能按的狀態膠囊 DonePill 同一種線）
    private func placeholder(height: CGFloat = TalkView.optionHeight, radius: CGFloat = Rd.lg) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(Theme.cream.opacity(0.6), lineWidth: Sz.hairline * 1.5)
            .frame(maxWidth: .infinity)
            .frame(height: height)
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
            woodLink("換一批") { model.more() }
        }
        if !model.showsInput {
            woodLink("都不是，自己填") { typeOwn() }
        }
        if model.step.skippable {
            woodLink("先不用") {
                writing = false
                model.skip()
            }
        }
    }

    /// 木櫃上的選項：紙色、高至少 52、字靠左（畫板 Onboarding）。字多就往下長
    private func option(_ title: String, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        return Button {
            Haptic.select()
            action()
        } label: {
            Text(title)
                .domyType(Ty.body)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Sp.s4)
                .padding(.vertical, Sp.s3)
                .frame(maxWidth: .infinity, minHeight: TalkView.optionHeight, alignment: .leading)
                .background(Theme.paper, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
    }

    /// 木櫃上的文字鈕：cream 字（深梅紫壓在木頭上讀不清楚），可點至少 44。樣子照 DomyButton 的 plain
    private func woodLink(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .domyType(Ty.callout)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.cream)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Sp.s2)
                .frame(minHeight: Sz.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(title)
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
                .background(Theme.paper, in: Capsule())
                .accessibilityLabel(words.big)
            // 送出鈕也是紙色（在木櫃上）：能送是深梅紫箭頭，還不能送整顆變淡
            Button { sendDraft() } label: {
                Image(systemName: "arrow.up")
                    .font(Ty.title3.font)
                    .foregroundStyle(model.canSend ? Theme.strong : Theme.disabled)
                    .frame(width: TalkView.inputHeight, height: TalkView.inputHeight)
                    .background(Theme.paper, in: Circle())
                    .opacity(model.canSend ? 1 : DomyTokens.Motion.pressedOpacity)
                    .contentShape(Circle())
            }
            .buttonStyle(DomyPressStyle())
            .disabled(!model.canSend)
            .accessibilityLabel("送出")
        }
        .id(TalkView.inputID)
    }

    /// 等 AI 時念給讀屏聽（畫面上不寫，靠蛋頭上三個點和空框表示在等）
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

/// 上一步答的那句，靠右的紙色小泡泡（對答在木櫃上、自己填在牆上，都是紙）
struct AnswerBubble: View {
    var text: String

    var body: some View {
        Text(text)
            .domyType(Ty.body)
            .foregroundStyle(Theme.strong)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous))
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

/// 對答裡說話的那顆蛋（2026-12-22 取代 TalkPotato）：跟今天頁還沒孵時那顆同一個畫法（SlimeView 的蛋）。
/// thinking：蛋頭上一顆紙色小膠囊，裡面三個點輪流亮，開了「減少動態」就停著不動。
/// 位子是 寬 × 130/180，蛋靠底站；哪一隻的蛋都佔一樣大，換顏色版面不跳。
/// 擺到窗台上用 foot／head 算位置（TalkView.stage）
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
    private static let eggTall: CGFloat = 0.62

    /// 位子多高
    static func slotHeight(_ width: CGFloat) -> CGFloat { width * 130 / 180 }

    /// 蛋的底離位子的頂多高
    static func foot(_ kind: SlimeKind, width: CGFloat) -> CGFloat {
        let tall: CGFloat = SlimeView.height(kind, width: width * eggScale)
        return slotHeight(width) - tall * (1 - CGFloat(SlimeShape.of(kind).bottom))
    }

    /// 蛋的頭頂離位子的頂多高（泡泡擺在這上面）
    static func head(_ kind: SlimeKind, width: CGFloat) -> CGFloat {
        foot(kind, width: width) - width * eggScale * eggTall
    }

    var body: some View {
        let slot: CGSize = CGSize(width: width, height: TalkEgg.slotHeight(width))
        // 還沒做過：顏色跟今天頁那顆一樣淡（ease 0），沒有基因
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

    /// 三個點放在紙色小膠囊裡：後面是窗景，直接畫會看不清楚
    private func dotRow(lit: Int?) -> some View {
        HStack(spacing: Sp.s2) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(Theme.sub)
                    .opacity(dotOpacity(i, lit: lit))
                    .frame(width: Sp.s2, height: Sp.s2)
            }
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s2)
        .background(Theme.paper, in: Capsule())
        .domyShadow(DomyTokens.Elevation.level1)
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
