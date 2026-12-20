import SwiftUI

/// 主畫面「今天」。狀態照原型 renderMain 的順序：
/// 挖出來了 → 放手測試 → 停了超過兩週 → 今天做了 → 今天跳過 → 還沒做（按住）。
/// 版面（Claude Design 方向 C，QC-0004 多米選的）：日期一行（右邊跳過／復原）→ 習慣那句當大標題 → 土面的藤 → 土裡那顆地瓜。
/// 地瓜就是核心大鈕，記好、跳過、放手時同一個位置換樣子。要讀的字都在土面上，土裡只有地瓜上的字。
struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    @Environment(\.scenePhase) private var scenePhase
    @State private var sheet: TodaySheet? = nil
    @State private var adding = false
    @State private var paywall = false
    @Environment(\.colorScheme) private var scheme

    /// 土面以上：一片葉子加捲鬚的高度
    private static let vineAbove: CGFloat = 60 // domy-ignore: 插畫畫布高度
    /// 土面到地瓜那一塊：留給根。字多、畫面矮的時候先縮這裡，地瓜的位置不動
    private static let rootGap: CGFloat = 76 // domy-ignore: 插畫畫布高度
    private static let rootGapMin: CGFloat = 36 // domy-ignore: 插畫畫布高度

    enum TodaySheet: String, Identifiable {
        case skip
        case tips
        case diagnose
        case stuck
        case next
        var id: String { rawValue }
    }

    var body: some View {
        Group {
            if store.state.justDug != nil {
                DugView(onAdd: addHabit)
            } else if store.state.habit == nil {
                emptyState
            } else if store.showLetGoEnd {
                LetGoEndView(onAdd: addHabit)
            } else {
                content
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .skip: SkipSheet()
            case .tips: TipsSheet()
            case .diagnose: DiagnoseSheet()
            case .stuck: StuckSheet { stuck($0) }
            case .next: NextHabitSheet()
            }
        }
        .fullScreenCover(isPresented: $adding) { AddHabitView() }
        .sheet(isPresented: $paywall) { PaywallSheet() }
        // 挖出來之後沒有別的在養：直接打開種一個（取消就停在空狀態）
        .onAppear { takePlantRequest() }
        .onChange(of: store.plantRequested) { _, _ in takePlantRequest() }
        // 聲音引擎先在背景開好，第一次按住就不會頓（效能審查 2026-11-26 第 1 列）
        .onAppear { warmSound() }
        .onChange(of: store.page) { _, page in
            if page == 1 { warmSound() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && store.page == 1 { warmSound() }
        }
    }

    /// 今天還沒記才需要；引擎沒人用 3 秒後會自己暫停
    private func warmSound() {
        guard store.state.habit != nil, store.state.log(on: t) == nil else { return }
        SoundPlayer.shared.warmUp()
    }

    private var t: DayKey { store.today }

    /// 切換選單、設定的「加一個習慣」：還有位子開整頁對答，滿了又沒買開付費單
    private func addHabit() {
        if store.canAddHabit { adding = true } else if !Purchases.shared.isFull { paywall = true }
    }

    private func takePlantRequest() {
        guard store.plantRequested else { return }
        store.plantRequested = false
        adding = true
    }

    // MARK: 空狀態（收起最後一個之後，03 第 1 項改法 3）

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            Text("現在沒有在種的")
                .domyType(Ty.title2)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            DomyButton("種一個") { adding = true }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, Theme.pageTop)
        .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.canvas)
    }

    private var content: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: Sp.s6) {
                        VStack(alignment: .leading, spacing: Sp.s2) {
                            // 兩個以上才出切換列（5 改法 1）
                            if store.state.growing.count > 1 { HabitSwitcher(onAdd: addHabit) }
                            header
                        }
                        words
                    }
                    .animation(Feel.transition, value: store.state.log(on: t)?.t)
                    .padding(.horizontal, Sz.screenMargin)
                    .padding(.top, Theme.pageTop)
                    .frame(maxWidth: Theme.contentMaxWidth)
                    .fixedSize(horizontal: false, vertical: true)
                    // 史萊姆的頭會高出藤那一塊一點，字多的時候多讓一些
                    Spacer(minLength: store.state.settings.slimeOn ? Sp.s8 : Sp.s2)
                    soil
                }
                .frame(minHeight: geo.size.height)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.canvas)
    }

    private var header: some View {
        let st = store.state.stats(today: t)
        return HStack(spacing: Sp.s2) {
            Text(GlanceCopy.todaySub(date: t.long, nodes: st.nodes))
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg2)
                .contentTransition(.numericText())
                .animation(Feel.change, value: st.nodes)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if store.state.habit != nil && store.state.letgo == nil { corner }
        }
        .frame(minHeight: Sz.iconButton)
    }

    /// 選單上的名字（舊呼叫留著）：規劃時打的那句；自己填、舊的習慣用最小一步
    static func title(_ h: Habit) -> String { h.title }

    /// 還沒記是「跳過」，記了或跳過了是「復原」
    @ViewBuilder
    private var corner: some View {
        if store.state.log(on: t) == nil {
            HeaderPill(title: "跳過") { sheet = .skip }
        } else {
            HeaderPill(title: "復原") {
                Haptic.remove()
                store.undoToday()
            }
        }
    }

    // MARK: 土面上的字

    @ViewBuilder
    private var words: some View {
        if let h = store.state.habit {
            let floor = store.state.activeFloor
            if store.state.letgoDaysLeft(today: t) != nil {
                Sentence(trigger: h.trigger, floor: floor)
                // 拆兩行：重點字不折到第二行（2-17）
                VStack(alignment: .leading, spacing: Sp.s1) {
                    note("放手測試中，照常做就好，不用記。")
                    if let end = store.state.letgoEndText {
                        Text(end)
                            .domyType(Ty.subheadline)
                            .foregroundStyle(Theme.fg2)
                    }
                }
                // 這兩週沒事做，快長好了：先想下一個
                if store.state.queue.isEmpty, AIClient.shared.isAvailable {
                    textLink("先想下一個要種什麼") { sheet = .next }
                }
            } else if store.state.longAbsence(today: t) {
                absence(h)
            } else if let log = store.state.log(on: t) {
                // 記好、跳過之後只留這句，今天的樣子交給地瓜
                Sentence(trigger: h.trigger, floor: floor)
                // 規劃時選了犒賞：記好了就提醒去拿（多米 2026-11-26）
                if log.t == .done, !h.reward.isEmpty { note("給自己：\(h.reward)") }
                if store.state.returnedFromLong(today: t) { textLink("上次卡在哪？") { sheet = .stuck } }
            } else {
                Sentence(trigger: h.trigger, floor: floor)
                if store.state.consecutiveMissed(today: t) >= 2 {
                    if AIClient.shared.isAvailable {
                        textLink("連著沒做，找找看哪裡卡住") { sheet = .diagnose }
                    } else {
                        textLink("卡住的話，看看時機對不對，或最小一步太大") { goSentence(nil) }
                    }
                    if !h.backup.isEmpty { note("不順的時候：\(h.backup)") }
                }
            }
        }
    }

    @ViewBuilder
    private func absence(_ h: Habit) -> some View {
        // 先歡迎，卡在哪等接上了再問
        VStack(alignment: .leading, spacing: Sp.s2) {
            Text("你回來了")
                .domyType(Ty.title1)
                .foregroundStyle(Theme.fg)
            Text("藤還在，根都還在。")
                .domyType(Ty.title3)
                .foregroundStyle(Theme.fg)
            if !h.why.isEmpty {
                Text("你說這是為了：\(h.why)")
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        Text("如果\(h.trigger)，我就\(store.state.activeFloor)。")
            .domyType(Ty.headline)
            .foregroundStyle(Theme.fg)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stuck(_ c: StuckSheet.Choice) {
        switch c {
        case .tips: sheet = .tips
        case .diagnose: sheet = .diagnose
        case .trigger, .floor:
            sheet = nil
            goSentence(c == .trigger ? .trigger : .floor)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.body)
            .foregroundStyle(Theme.fg)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// 靠左的文字連結，可以換行
    private func textLink(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .domyType(Ty.callout)
                .foregroundStyle(Theme.strong)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: Sz.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        // 44 點的點擊高度上下各多出一截，扣掉才跟別的段落一樣遠
        .padding(.vertical, -Sp.s3)
    }

    // MARK: 土

    /// 藤、土和地瓜。地瓜底下讓出分頁列，離畫面底的距離固定
    private var soil: some View {
        let fixed = TodayView.vineAbove + PotatoBody<EmptyView>.frameSize.height + Sp.s2 + bottomInset
        return GeometryReader { geo in
            let top = TodayView.vineAbove + geo.size.height - fixed
            let center = top + PotatoBody<EmptyView>.frameSize.height / 2
            VineView(soilTop: TodayView.vineAbove, potatoCenter: center,
                     sink: doneToday ? FeelMath.sink : 0, covered: sheet != nil)
                .modifier(SlimeSpot(slime: slime, soilTop: TodayView.vineAbove, done: doneToday,
                                    back: doneToday && store.state.isReturn(t), moving: slimeWatched) {
                    store.route = [.nursery]
                })
                .overlay(alignment: .top) {
                    potato(node: nextNode(width: geo.size.width, center: center))
                        .background {
                            if looseSoil {
                                LooseSoil(color: Theme.garden(scheme).looseSoil)
                                    .transition(.opacity)
                            }
                        }
                        .padding(.top, top)
                        .animation(Feel.transition, value: store.state.log(on: t)?.t)
                }
        }
        .frame(minHeight: fixed + TodayView.rootGapMin, maxHeight: fixed + TodayView.rootGap)
        .layoutPriority(1)
    }

    /// 現在看的這個習慣的史萊姆；設定關掉就是 nil，什麼都不畫
    private var slime: SlimeProfile? {
        guard store.state.settings.slimeOn, let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: t)
    }

    /// 看著今天頁才動：跟藤同一套條件（別頁、上面有表單、推進子頁都停）
    private var slimeWatched: Bool {
        store.page == 1 && store.route.isEmpty && sheet == nil && !adding && !paywall
    }

    /// 鬆土只在能按的時候畫（10 第 1 項 A 版）：記好、跳過、放手中不畫；深色不畫
    private var looseSoil: Bool {
        scheme == .light && store.state.letgoDaysLeft(today: t) == nil && store.state.log(on: t) == nil
    }

    private var doneToday: Bool { store.state.log(on: t)?.t == .done }

    /// 藤上這一節（還沒記是下一節、記好了是剛長的那節）離地瓜中心多遠，指尖的藤往那裡長
    private func nextNode(width: CGFloat, center: CGFloat) -> CGPoint {
        let n = store.state.doneKeys.count
        let p = VineModel.nextNode(index: doneToday ? max(0, n - 1) : n, width: Double(width), soilTop: Double(TodayView.vineAbove))
        return CGPoint(x: p.x - width / 2, y: p.y - center)
    }

    @ViewBuilder
    private func potato(node: CGPoint) -> some View {
        let log = store.state.log(on: t)
        if store.state.letgoDaysLeft(today: t) != nil {
            PotatoSeal(icon: "hourglass", title: "放手中")
        } else if let log, log.t == .leave {
            PotatoSkip(reason: log.reason ?? "")
        } else {
            HoldButton(hint: store.state.longAbsence(today: t) ? "從這一節接上" : "做完最小一步，按住一下",
                       done: log?.t == .done,
                       back: log?.t == .done && store.state.isReturn(t), node: node) { recordNode() }
        }
    }

    /// 聲音跟手機側邊的靜音鍵走，app 裡不再有開關
    private func recordNode() {
        let isReturn = store.logToday()
        Haptic.holdBeat(FeelMath.holdBeats)
        SoundPlayer.shared.pop()
        if isReturn {
            // 花開始開的那一刻響一聲輕鈴；不再震，一個動作只震一回
            DispatchQueue.main.asyncAfter(deadline: .now() + VineModel.bloomDelay) {
                SoundPlayer.shared.ping()
            }
        }
        // 剝開、炸開、回來開花都播完，才讓 RootView 跳自動問的卡（03 第 3 項）
        let s = store
        DispatchQueue.main.asyncAfter(deadline: .now() + max(isReturn ? TodayView.returnAskDelay : TodayView.askDelay, HoldFX.burstDuration)) {
            s.readyToAsk()
        }
    }

    /// 記好之後等多久才問：剝開（bouncy 約 0.5 秒）、藤長好
    private static let askDelay: TimeInterval = 1.6
    /// 回來那一節：等花慢慢開完再多看一下
    private static let returnAskDelay: TimeInterval = VineModel.bloomDelay + FeelMath.bloomSeconds + 0.8

    private func goSentence(_ target: SettingsTarget?) {
        withAnimation(Feel.transition) { store.openSentence(target) }
    }
}

/// 標題右邊的文字膠囊
struct HeaderPill: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .domyType(Ty.callout)
                .foregroundStyle(Theme.strong)
                .padding(.horizontal, Sp.s4)
                .frame(height: Sz.touch)
                .background(Theme.surface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
    }
}

/// 開關句當大標題：如果〔開關〕，／我就〔最小一步〕。句子越長字越小
struct Sentence: View {
    var trigger: String
    var floor: String

    var body: some View {
        let count = trigger.count + floor.count
        let style = count > 48 ? Ty.headline : count > 24 ? Ty.title3 : Ty.title1
        (soft("如果") + strong(trigger) + strong("，\n") + soft("我就") + strong(floor) + strong("。"))
            .font(.system(style.textStyle))
            .lineSpacing(Sp.s1)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func soft(_ t: String) -> Text { Text(t).foregroundStyle(Theme.fg2) }
    private func strong(_ t: String) -> Text { Text(t).bold().foregroundStyle(Theme.fg) }
}

/// 挖出來了
struct DugView: View {
    @Environment(Store.self) private var store
    var onAdd: () -> Void = {}

    var body: some View {
        SwitcherScreen(title: "挖出來了", sub: store.today.long, canShelve: false, onAdd: onAdd) {
            if let p = store.state.justDug {
                let slime = graduate(p)
                VStack(spacing: Sp.s3) {
                    if let slime {
                        // 草帽高出位子，上面多留一截
                        SlimeView(look: slime.look, width: DugView.slimeWidth,
                                  moving: store.page == 1 && store.route.isEmpty)
                            .padding(.top, DugView.slimeWidth * SlimeView.headroom)
                            .padding(.bottom, Sp.s3)
                    } else {
                        PotatoView(width: 140) // domy-ignore: 插畫尺寸
                            .padding(.vertical, Sp.s4)
                    }
                    Text(p.floor)
                        .domyType(Ty.title2)
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.center)
                    if let slime, !slime.own.isEmpty { genes(slime) }
                }
                .frame(maxWidth: .infinity)
                DomyStatGrid(items: [
                    DomyStat(value: "\(p.nodes)", unit: "條", label: "根"),
                    DomyStat(value: "\(p.ret)", unit: "次", label: "回來"),
                    DomyStat(value: "\(p.days)", unit: "天", label: "種了"),
                ])
            }
            DomyInfoStrip(text: "時機、東西擺的位置都留著，只是不用再記了。")
            DomyButton("種下一個" + (store.state.queue.first.map { "：\($0)" } ?? "")) {
                store.plantNext()
            }
        }
    }

    private static let slimeWidth: CGFloat = 160 // domy-ignore: 插畫尺寸

    /// 畢業的那隻。開關關著、舊地瓜對不到習慣：nil，照舊畫地瓜
    private func graduate(_ p: Potato) -> SlimeProfile? {
        guard store.state.settings.slimeOn else { return nil }
        return store.state.slimeProfile(p.habit ?? "", today: store.today)
    }

    /// 留下的基因：排得下就一排置中，排不下才換行
    private func genes(_ slime: SlimeProfile) -> some View {
        let spoken = "留下的基因：" + slime.own.map { "\($0.label)，\($0.why(days: slime.days))" }.joined(separator: "、")
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Sp.s2) {
                ForEach(Array(slime.own.enumerated()), id: \.offset) { _, trait in
                    Chip(trait.label).fixedSize()
                }
            }
            SlimeTraitChips(traits: slime.own, spoken: spoken)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

/// 放手兩週到了，憑感覺回想做了幾天。沒有預設天數（原本停在 12，幾乎一定過關，審查 P0-4）
struct LetGoEndView: View {
    @Environment(Store.self) private var store
    var onAdd: () -> Void = {}
    /// nil 還沒選；-1 是「記不清楚」
    @State private var days: Int? = nil

    var body: some View {
        SwitcherScreen(title: "放手兩週到了", sub: "不用翻紀錄，憑感覺回想就好。", onAdd: onAdd) {
            Card {
                CardBody(spacing: Sp.s3) {
                    Text(Copy.t(.p3, ["floor": store.state.habit?.floor ?? ""]))
                        .domyType(Ty.body)
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                    DayCountPicker(selection: $days, unsure: Copy.t(.p3unsure))
                }
            }
            DomyButton(days == nil ? Copy.t(.p3disabled) : Copy.t(.p3button), disabled: days == nil) {
                guard let d = days else { return }
                store.finishLetGo(days: d < 0 ? nil : d)
            }
        }
    }
}

/// 整頁換掉今天頁的那兩頁（挖出來了、放手兩週到了）：兩個以上習慣時頂上留切換列（1-06）
struct SwitcherScreen<Content: View>: View {
    @Environment(Store.self) private var store
    var title: String
    var sub: String?
    var canShelve = true
    var onAdd: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        if store.state.growing.count > 1 {
            DomyScreen {
                VStack(alignment: .leading, spacing: Sp.s2) {
                    HabitSwitcher(canShelve: canShelve, onAdd: onAdd)
                    DomyHeader(title: title, sub: sub) { EmptyView() }
                }
                // 沒給 DomyScreen 標題時它頂上只留 8，補到跟分頁頁一樣的 40
                .padding(.top, Theme.pageTop - Sp.s2)
                content
            }
        } else {
            DomyScreen(title: title, sub: sub) { content }
        }
    }
}

// MARK: 切換選單

/// 習慣名稱加一個向下箭頭（多米 2026-11-26；5 改法 1–3）。兩個以上習慣才出。
/// 每列兩行：名稱＋「今天記好了／今天還沒記」，現在看的那個打勾；分隔後「加一個習慣」，最後一段紅字「收起這個習慣」
struct HabitSwitcher: View {
    @Environment(Store.self) private var store
    /// 剛挖出來那頁不給收起（挖出來的那個已經在竹籃）
    var canShelve = true
    var onAdd: () -> Void

    var body: some View {
        let all = store.state.growing
        let current = store.state.habit?.id
        let t = store.today
        let waiting = store.state.loggable(today: t).count
        Menu {
            Section {
                ForEach(all, id: \.id) { h in
                    // iOS 17–26：兩個 Text，第二個是副標
                    Toggle(isOn: Binding(get: { h.id == current }, set: { on in
                        guard on, h.id != current else { return }
                        Haptic.select()
                        store.switchHabit(to: h.id)
                    })) {
                        Text(h.title)
                        Text(store.state.didLog(h.id, on: t) ? "今天記好了" : "今天還沒記")
                    }
                }
            }
            Section {
                Button(action: onAdd) {
                    Text(HabitSwitcher.addTitle(canAdd: store.canAddHabit, full: Purchases.shared.isFull))
                    if let sub = HabitSwitcher.addSub(canAdd: store.canAddHabit, full: Purchases.shared.isFull) {
                        Text(sub)
                    }
                }
                .disabled(!store.canAddHabit && Purchases.shared.isFull)
            }
            if canShelve {
                Section {
                    Button(role: .destructive) { store.shelveHabit() } label: {
                        Text("收起這個習慣")
                    }
                }
            }
        } label: {
            HStack(spacing: Sp.s1) {
                Text(store.state.habit?.title ?? "")
                    .domyType(Ty.headline)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(Ty.caption.font)
                    .fontWeight(.semibold)
            }
            .foregroundStyle(Theme.strong)
            .frame(minHeight: Sz.touch)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(waiting > 0 ? "切換習慣，還有 \(waiting) 個今天沒記" : "切換習慣")
        .accessibilityValue(store.state.habit?.title ?? "")
    }

    /// 「加一個習慣」的字：滿了又買了完整版是「最多同時養 5 個」（不能按）
    static func addTitle(canAdd: Bool, full: Bool) -> String {
        !canAdd && full ? "最多同時養 \(Store.fullHabits) 個" : "加一個習慣"
    }

    /// 灰色副字：免費滿了才有（字句照舊，只改排法；付費相關閘門 4 前不動）
    static func addSub(canAdd: Bool, full: Bool) -> String? {
        !canAdd && !full ? "完整版可以養到 \(Store.fullHabits) 個" : nil
    }
}

/// 地瓜位子後面一塊鬆土（10 第 1 項 A 版）：約 300×170 的橢圓，邊緣 24 羽化回原土色
struct LooseSoil: View {
    var color: Color

    var body: some View {
        Ellipse()
            .fill(EllipticalGradient(stops: [.init(color: color, location: 0.8),
                                             .init(color: color.opacity(0), location: 1)]))
            .frame(width: 324, height: 194) // domy-ignore: 插畫尺寸（300×170 再加一圈羽化）
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
