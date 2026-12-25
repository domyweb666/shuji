import SwiftUI

// 跟蛋對答（2026-12-22 說話的從地瓜換成一顆蛋）：首次設定、重新規劃、加一個、想下一個要養什麼都用這一頁。
// 2026-12-25 拿掉 AI（docs/完整版買斷-規格.md「AI 拿掉」）：版面留著，題目與選項寫死在 app 裡，完全不連網。
// 五步：選類別 → 選範本 → 確認時間 → 確認備案 → 開始養（字在 docs/完整版-文字草稿.md 第四節）。
// 一頁一題，人只要點；都不是才自己填。免費的人每一類可以用前 2 個範本，其餘的只看得到標題，點了開付費頁。
// 樣子照介面重新規劃 2026-12-23（docs/介面重新規劃-規格.md 三、9，畫板 Onboarding）：
// 頂列在牆上（左右兩顆紙色圓、中間一點一步）；下面是窗台，蛋坐在墊布上，牠說的那句是頭上的泡泡；
// 問的那句大字、選項（紙色、高 52）放在木櫃上；出口釘在底部。

struct TalkView: View {
    @Environment(Store.self) private var store
    @Bindable var model: TalkModel
    /// 只挑最小一步放進排隊，不養、不碰現在的習慣
    var queueOnly = false
    /// 首次設定：第 1 步左上空著，蛋先自我介紹
    var firstTime = false
    /// 買了完整版沒（範本全部能用）。不給就問 Purchases；截圖測試直接給
    var full: Bool? = nil
    /// 按「不養了」之後。關掉整頁；首次設定沒地方回，就回第 1 步重來（PlantFlow 決定）
    var onCancel: () -> Void = {}
    /// 改成自己填那兩格。排隊不用（它只要一句，在這頁打）
    var onManual: (() -> Void)? = nil
    /// 有給才在第 1 步右上放「⋯」（從備份還原）
    var onRestore: (() -> Void)? = nil
    /// 開始養了（排隊：排好了）
    var onDone: () -> Void

    @State private var quitting = false
    /// 點了鎖著的範本
    @State private var paywall = false
    /// 最後一頁選的「讓健康 App 幫我記」；沒選是 nil。開始養之後才寫進習慣
    @State private var health: HealthLink? = nil
    @FocusState private var writing: Bool
    @AccessibilityFocusState private var reading: Bool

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
    /// 鎖著的範本右邊的小字
    static let lockedTag = "完整版"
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
                        talk(width: geo.size.width)
                            .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
                            .contentShape(Rectangle())
                            .onTapGesture { writing = false }
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                    .mask { scrollFade }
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
        .sheet(isPresented: $paywall) { PaywallSheet(from: .templates) }
        .quitConfirm($quitting) { quit() }
    }

    /// 整頁的底是木櫃（上半的牆、窗、窗台跟著內容捲，在 stage 裡）。
    /// 鋪到安全區外、鍵盤後面，手勢條那一段也是木櫃
    private var pageFill: some View {
        Image("Home-Front")
            .resizable()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }

    /// 捲動區的遮罩：下面有那一列出口的時候，最底 24 淡出，選項捲到邊上是慢慢淡掉，不是被切一半。
    /// 內容底下本來就留了同樣高的空（talk 的 padding bottom），捲到底最後一個選項整個看得到。
    /// 沒有那一列（最後一頁、打字中）就整片不遮，連底部安全區
    private var scrollFade: some View {
        VStack(spacing: 0) {
            Color.black
            if showsLinks {
                LinearGradient(colors: [Color.black, Color.black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: Sp.s6)
            }
        }
        .ignoresSafeArea(edges: showsLinks ? [] : .bottom)
    }

    /// 範本全部能用了沒
    private var isFull: Bool { full ?? Purchases.shared.can(.templates) }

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

    private var atFirst: Bool { model.step == .kind }

    /// 一點一步。排隊只有兩步（選類別、挑一個最小的）
    private var current: Int { queueOnly ? min(model.position, 2) : model.position }
    private var total: Int { queueOnly ? 2 : model.total }

    /// 第 1 步右上：從備份還原（連電腦的 Claude 2026-12-25 拿掉）
    @ViewBuilder
    private var moreMenu: some View {
        if let onRestore {
            Menu {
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
            TalkEgg(kind: kind, width: TalkView.egg)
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

    /// 蛋頭上泡泡裡那一句。第 1 步只有第一次打開才自我介紹，之後這一步蛋不說話
    private var eggLine: String? {
        switch model.step {
        case .kind: return firstTime ? "我是一顆蛋，還沒孵出來。" : nil
        case .floor: return "最累那天也做得到的是？"
        case .trigger: return "每天一定會做的是？"
        case .backup: return "哪天很亂，就改做這個。"
        case .plan: return TalkView.hatchLine
        }
    }

    /// 木櫃上的大字：這一步問的那句
    private var bigLine: String {
        switch model.step {
        case .kind: return "你想養成什麼？"
        case .floor: return model.showsInput ? "打一個最小的" : "挑一個最小的"
        case .trigger: return "接在它後面"
        case .backup: return "不順的時候"
        case .plan: return "預估 \(model.days) 天"
        }
    }

    /// 照現在答的字，開始養的時候會派到哪一隻：蛋先用牠的顏色，進今天頁就是同一顆
    private var eggKind: SlimeKind {
        store.state.slimeKindPreview(name: model.name, floor: model.floor, today: store.today)
    }

    /// 第 1 到 4 步：選項接在大字下面由上往下排，出口在底部那一列。最後一頁是一顆按鈕
    private var listsOptions: Bool { model.step != .plan }

    @ViewBuilder
    private var card: some View {
        big(bigLine)
        if model.step == .plan {
            planNote
            // 讓健康 App 幫我記（完整版第 6 項，HealthLinkRow.swift）：這裡只記著選了什麼，開始養才存。
            // 第一次打開 app 不放（新手先不看要付費的東西），之後再加習慣才有
            if !firstTime {
                Card {
                    HealthLinkRow(link: health) { link in health = link }
                }
            }
        }
    }

    /// 最後那頁的紙卡：開關句、不順的時候、大約哪天養成
    private var planNote: some View {
        note {
            Text("\(model.trigger)，就\(model.floor)。")
                .domyType(Ty.headline)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            // 按了「先不用」就不寫這一行
            if !model.backup.isEmpty { small("不順的時候：\(model.backup)") }
            small(TalkModel.dueLine(today: store.today, days: model.days))
        }
    }

    /// 木櫃上的紙卡：要讀的那幾行放這裡，不直接寫在木頭上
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

    // MARK: 最後一頁的按鈕

    /// 木櫃上的主要動作用紙色按鈕（梅紫壓在木頭上看不清楚）
    private var controls: some View {
        PaperButton("開始養", fullWidth: true) { plant() }
            .frame(maxWidth: .infinity)
    }

    // MARK: 第 1 到 4 步的選項區

    private var pickArea: some View {
        VStack(spacing: Sp.s3) {
            switch model.step {
            case .kind:
                ForEach(TemplateCategory.allCases) { c in
                    option(c.title) { model.pickCategory(c) }
                }
            case .floor:
                if model.showsInput {
                    if model.draftNegative {
                        WarnBox { Text(Wording.negativeWarning) }
                    }
                    inputRow
                } else {
                    ForEach(model.templateOptions) { t in templateOption(t) }
                }
            case .trigger, .backup:
                if model.showsInput {
                    inputRow
                } else {
                    ForEach(model.options, id: \.self) { o in
                        option(o) { pick(o) }
                    }
                }
            case .plan:
                EmptyView()
            }
        }
    }

    /// 一個範本：能用的寫「習慣那一句：最小的一步」，點了整份帶進來；
    /// 鎖著的只寫習慣那一句，右邊小字「完整版」，點了開付費頁
    @ViewBuilder
    private func templateOption(_ t: HabitTemplate) -> some View {
        if model.isLocked(t, full: isFull) {
            option(t.name, tag: TalkView.lockedTag) {
                writing = false
                paywall = true
            }
        } else {
            option(t.optionTitle) { pickTemplate(t) }
        }
    }

    // MARK: 底部那一列（第 1 到 4 步）

    /// 釘在畫面底部、安全區上方 12，不跟著選項數量跑
    private var showsLinks: Bool {
        guard listsOptions else { return false }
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
        if model.step == .kind {
            woodLink("自己填") { manual() }
        } else if !model.showsInput {
            woodLink("都不是，自己填") { typeOwn() }
        }
        if model.step.skippable {
            woodLink("先不用") {
                writing = false
                model.skip()
            }
        }
    }

    /// 木櫃上的選項：紙色、高至少 52、字靠左（畫板 Onboarding）。字多就往下長。
    /// tag 是右邊的小籤（鎖著的範本寫「完整版」），有 tag 的那一列字淡一階
    private func option(_ title: String, tag: String? = nil, action: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        return Button {
            Haptic.select()
            action()
        } label: {
            HStack(spacing: Sp.s3) {
                Text(title)
                    .domyType(Ty.body)
                    .foregroundStyle(tag == nil ? Theme.ink : Theme.sub)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // 跟別處標「完整版」同一張小籤（Components 的 Chip）
                if let tag { Chip(tag).fixedSize() }
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(maxWidth: .infinity, minHeight: TalkView.optionHeight, alignment: .leading)
            .background(Theme.paper, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(tag.map { "\(title)，\($0)" } ?? title)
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

    /// 輸入框在上、紙色「好」在下（2026-12-25：不放箭頭圓鈕，那樣像聊天的輸入框）
    private var inputRow: some View {
        VStack(spacing: Sp.s3) {
            TextField("寫在這裡", text: $model.draft)
                .focused($writing)
                .submitLabel(.done)
                .autocorrectionDisabled()
                .onSubmit { sendDraft() }
                .onChange(of: model.draft) { _, v in
                    if v.count > model.draftLimit { model.draft = String(v.prefix(model.draftLimit)) }
                }
                .domyType(Ty.body)
                .foregroundStyle(Theme.fg)
                .tint(Theme.accent)
                .padding(.horizontal, Sp.s5)
                .frame(maxWidth: .infinity, minHeight: TalkView.inputHeight)
                .background(Theme.paper, in: Capsule())
                .accessibilityLabel(bigLine)
            // 跟最後一頁的「開始養」同一種紙色按鈕（在木櫃上）；還不能送整顆變淡
            PaperButton("好", fullWidth: true) { sendDraft() }
                .frame(maxWidth: .infinity)
                .opacity(model.canSend ? 1 : DomyTokens.Motion.pressedOpacity)
                .disabled(!model.canSend)
        }
        .id(TalkView.inputID)
    }

    // MARK: 動作

    private func sendDraft() {
        guard model.canSend else { return }
        writing = false
        pick(model.draftValue)
    }

    /// 挑了或打了一句。排隊：最小一步放進排隊就好了，不往下問
    private func pick(_ text: String) {
        if model.step == .floor, queueOnly {
            queue(text)
        } else {
            model.pick(text)
        }
    }

    private func pickTemplate(_ t: HabitTemplate) {
        if queueOnly {
            queue(t.floor)
        } else {
            model.pickTemplate(t)
        }
    }

    private func queue(_ floor: String) {
        let v: String = TalkModel.clip(floor, HabitTemplates.floorLimit)
        guard !v.isEmpty, !Wording.isNegative(v) else { return }
        store.addQueue(v)
        store.show("排進去了。")
        onDone()
    }

    private func typeOwn() {
        model.typeOwn()
        focusSoon()
    }

    /// 自己填：排隊留在這頁打最小一步；其他換成自己填那兩格，答過的帶過去
    private func manual() {
        writing = false
        if queueOnly {
            model.ownFloor()
            focusSoon()
        } else {
            onManual?()
        }
    }

    /// 答過任何一題才問一次；還沒答就直接關
    private func cancel() {
        writing = false
        if model.hasAnswers { quitting = true } else { quit() }
    }

    private func quit() {
        onCancel()
    }

    /// 等輸入框畫好再給焦點
    private func focusSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { writing = true }
    }

    private func plant() {
        guard !model.floor.isEmpty, !model.trigger.isEmpty else { return }
        Haptic.bloom()
        // 排隊裡同一句會在 Store.plant 拿掉。對手、擋開、犒賞、為了什麼（還有沒填的備案）由 HabitPresets 補上
        store.plant(floor: model.floor, trigger: model.trigger, estimatedDays: model.days,
                    name: model.name, backup: model.backup)
        linkHealth()
        onDone()
    }

    /// 最後一頁選了健康 App：寫進剛開始養的那一個（Store.plant 之後 state.habit 就是它），今天已經達標就馬上記
    private func linkHealth() {
        guard let link = health else { return }
        store.updateHabit { $0.health = link }
        let live: Store = store
        Task { @MainActor in
            await HealthReader.shared.sync(live)
        }
    }

    // MARK: 旁白

    /// 換了一頁就變，旁白移到新的大字
    private var screen: String {
        "\(model.step.rawValue)|\(model.typing)|\(model.category?.rawValue ?? "")"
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
