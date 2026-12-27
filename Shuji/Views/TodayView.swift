import SwiftUI

/// 窗台那面牆（中間那一頁；2026-12-25 房間三面牆，docs/房間三面牆-規格.md 第二節「窗台」）。
/// 狀態：畢業了（DugView）→ 沒有在養的（TodayEmpty）→ 平常（窗、牠、木櫃，TodayStage）。
/// 版面：窗從安全區下 20 長到窗台；習慣那句話寫在窗框左上的便條上，點便條開大卡（改這個習慣、今天跳過／復原今天、卡住了）；
/// 木櫃上是長按排、抽屜、櫃門貼紙，最底下一條地板。原本的日期列、大標、右上的跳過、切換選單都拿掉了。
/// 放手兩週到了那一整頁也拿掉：由牠在窗台問（SillAsk.swift），LetGoEndView 這個型別先留著。
struct TodayView: View {
    @Environment(Store.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.domyBottomInset) private var bottomInset
    @State private var sheet: TodaySheet? = nil
    @State private var adding = false
    @State private var paywall = false
    /// 下半那塊做完還在演（取名字的卡、學會動作的卡）：自動問的卡等它演完（TodayStage.busy）
    @State private var stageBusy: Bool = false
    /// 該問的時候它還在演，演完補問
    @State private var askWaiting: Bool = false
    /// 窗戶打開了（TodayStage.opened）：窗框上的便條先收掉，才看得到要瞄哪裡
    @State private var windowOpen: Bool = false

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
        // 取名字、學會的卡收了，才輪到自動問的卡
        .onChange(of: stageBusy) { _, busy in
            guard !busy, askWaiting else { return }
            askWaiting = false
            store.readyToAsk()
        }
        // 聲音引擎先在背景開好，第一次按住就不會頓（效能審查 2026-11-26 第 1 列）
        .onAppear { warmSound() }
        .onChange(of: store.page) { _, page in
            if page == 1 {
                warmSound()
            } else {
                // 滑到別面牆：便條大卡跟著收
                RoomState.shared.noteOpen = false
            }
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

    /// 畢業頁的「加一個習慣」（舊呼叫留著）：還有位子開整頁對答，滿了又沒買開付費單
    private func addHabit() {
        if store.canAddHabit { adding = true } else if !Purchases.shared.isFull { paywall = true }
    }

    private func takePlantRequest() {
        guard store.plantRequested else { return }
        store.plantRequested = false
        adding = true
    }

    // MARK: 空狀態（收起最後一個之後，03 第 1 項改法 3）

    /// 2026-12-25：空的時候也是牠的家（TodayEmpty），不再是一面空牆
    private var emptyState: some View {
        TodayEmpty(onAdd: { adding = true })
    }

    // MARK: 平常

    /// 整頁的寬高算一次版面（RoomLayout），窗、牠、木櫃照它排；便條疊在窗框左上，大卡蓋在整頁上
    private var content: some View {
        GeometryReader { geo in
            // 這一頁在上安全區裡面，所以 top 給 0：原點就是安全區的下緣
            let room = RoomLayout(size: geo.size, top: 0, bottomInset: bottomInset)
            ScrollView {
                ZStack(alignment: .topLeading) {
                    TodayStage(room: room, watched: slimeWatched, busy: $stageBusy, opened: $windowOpen) { recordNode() }
                    if !windowOpen { noteOnFrame(room) }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                .animation(Feel.transition, value: windowOpen)
            }
            .scrollIndicators(.hidden)
            // 捏著牠的時候不捲
            .modifier(SlimeHoldLock())
            .overlay { noteLayer(room) }
        }
        .background(Theme.homeWall(scheme))
    }

    /// 選單上的名字（舊呼叫留著）：規劃時打的那句；自己填、舊的習慣用最小一步
    static func title(_ h: Habit) -> String { h.title }

    // MARK: 便條

    /// 窗框左上那張便條：習慣那句話加一行小字，點了開大卡
    @ViewBuilder
    private func noteOnFrame(_ room: RoomLayout) -> some View {
        if let h: Habit = store.state.habit {
            SillNoteButton(trigger: h.trigger, floor: store.state.activeFloor,
                           sub: SillNoteWords.sub(store.state, today: t)) { openNote() }
                .frame(width: room.noteWidth)
                .padding(.leading, room.noteOrigin.x)
                .padding(.top, room.noteOrigin.y)
                .transition(.opacity)
        }
    }

    /// 便條大卡（開著的時候 RootView 把分頁膠囊藏起來）
    @ViewBuilder
    private func noteLayer(_ room: RoomLayout) -> some View {
        if RoomState.shared.noteOpen, let h: Habit = store.state.habit {
            SillNoteSheet(trigger: h.trigger, floor: store.state.activeFloor,
                          sub: SillNoteWords.sub(store.state, today: t), why: noteWhy(h), rows: noteRows(),
                          top: room.windowTop + SillSize.bigDrop, onClose: { closeNote() })
                .transition(.opacity)
        }
    }

    private func openNote() {
        Haptic.select()
        withAnimation(Feel.transition) { RoomState.shared.noteOpen = true }
    }

    private func closeNote() {
        withAnimation(Feel.transition) { RoomState.shared.noteOpen = false }
    }

    /// 停了很久回來：大卡上多一行當初寫的為了什麼
    private func noteWhy(_ h: Habit) -> String? {
        guard store.state.longAbsence(today: t), !h.why.isEmpty else { return nil }
        return h.why
    }

    /// 大卡上的幾列：改這個習慣；今天跳過（已經記了是復原今天）；卡住了。放手中沒有跳過，第三列換成先想下一個
    private func noteRows() -> [SillNoteRow] {
        var rows: [SillNoteRow] = []
        rows.append(SillNoteRow(id: "edit", title: "改這個習慣", action: { editHabit() }))
        if store.state.letgo == nil {
            if store.state.log(on: t) == nil {
                let lit: Bool = store.state.candle(today: t, full: Purchases.shared.can(.streak)).isLit
                rows.append(SillNoteRow(id: "skip", title: "今天跳過", note: lit ? RoomRule.skipNote : nil,
                                        action: { openSheet(.skip) }))
            } else {
                rows.append(SillNoteRow(id: "undo", title: "復原今天", action: { undoToday() }))
            }
            rows.append(SillNoteRow(id: "stuck", title: "卡住了", action: { openSheet(.stuck) }))
        } else if store.state.queue.isEmpty {
            // 這兩週沒事做，快長好了：先想下一個
            rows.append(SillNoteRow(id: "next", title: "先想下一個要養什麼", action: { openSheet(.next) }))
        }
        return rows
    }

    private func editHabit() {
        RoomState.shared.noteOpen = false
        store.settingsTarget = nil
        store.route = [.sentence]
    }

    private func openSheet(_ which: TodaySheet) {
        RoomState.shared.noteOpen = false
        sheet = which
    }

    private func undoToday() {
        closeNote()
        Haptic.remove()
        store.undoToday()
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

    /// 看著窗台牠才動（別面牆、上面有表單或大卡、抽屜開著、推進子頁都停）
    private var slimeWatched: Bool {
        store.page == 1 && store.route.isEmpty && sheet == nil && !adding && !paywall && !RoomState.shared.coversTabs
    }

    /// 聲音跟手機側邊的靜音鍵走，app 裡不再有開關
    private func recordNode() {
        let isReturn = store.logToday()
        Haptic.holdBeat(FeelMath.holdBeats)
        SoundPlayer.shared.pop()
        if isReturn {
            // 花開始開的那一刻響一聲輕鈴；不再震，一個動作只震一回
            DispatchQueue.main.asyncAfter(deadline: .now() + FeelMath.bloomDelay) {
                SoundPlayer.shared.ping()
            }
        }
        // 地瓜飛過去、炸開、回來開花都播完，才讓 RootView 跳自動問的卡（03 第 3 項）
        let s = store
        DispatchQueue.main.asyncAfter(deadline: .now() + max(isReturn ? TodayView.returnAskDelay : TodayView.askDelay, HoldFX.burstDuration)) {
            // 下半那塊還在演（取名字、學會的卡）就先等，演完再問
            if stageBusy { askWaiting = true } else { s.readyToAsk() }
        }
    }

    /// 記好之後等多久才問：地瓜飛到牠嘴邊、牠彈一下閉眼（不到 0.8 秒），再讓人看一下
    private static let askDelay: TimeInterval = 1.6
    /// 回來那一節：等花慢慢開完再多看一下
    private static let returnAskDelay: TimeInterval = FeelMath.bloomDelay + FeelMath.bloomSeconds + 0.8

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

/// 沒有在養的時候（收起最後一個之後）：照平常的窗台畫同一個家，牆、窗、窗台、木櫃、地板都在（2026-12-25 改用 RoomLayout）。
/// 窗台上放一顆還沒孵的蛋（顏色跟按「養一個」之後對答裡那顆同一隻）；那句字和按鈕放在木櫃上平常放長按鈕的那一排。
/// 沒有便條；抽屜、櫃門貼紙照樣在；罐子是空的、蠟燭不亮
struct TodayEmpty: View {
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    @Environment(\.colorScheme) private var scheme
    var onAdd: () -> Void

    private static let eggWidth: CGFloat = 144 // domy-ignore: 插畫尺寸
    /// 蛋底在窗台線下面多少（跟 TodayStage 同一個數字）
    private static let foot: CGFloat = 10 // domy-ignore: 插畫位置

    var body: some View {
        GeometryReader { geo in
            // 這一頁在上安全區裡面，所以 top 給 0
            let room = RoomLayout(size: geo.size, top: 0, bottomInset: bottomInset)
            ScrollView {
                stage(room)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
            }
            .scrollIndicators(.hidden)
        }
        .background(Theme.homeWall(scheme))
    }

    /// 看著窗台風鈴和蛋才動
    private var watched: Bool { store.page == 1 && store.route.isEmpty }

    /// 一塊從窗框頂排到這一頁的底：窗與窗台（木櫃畫到地板線）、地板、蠟燭與罐子、蛋、木櫃上那一排、抽屜與櫃門
    private func stage(_ room: RoomLayout) -> some View {
        let top: CGFloat = room.windowTop
        let sky: CGFloat = room.sceneSky
        let width: CGFloat = room.size.width
        let ground: CGFloat = max(0, room.floorY - top)
        let row: CGRect = room.holdRow
        return ZStack(alignment: .top) {
            HomeScene(view: store.homeView, sky: sky, width: width, moving: watched)
                .frame(height: ground, alignment: .top)
            RoomFloor(height: room.floorHeight)
                .padding(.top, ground)
            SillProps(sky: sky, width: width)
            egg(sky: sky, width: width)
            counter
                .frame(width: max(0, row.width), height: row.height)
                .padding(.top, max(0, row.minY - top))
            SillCabinetBase(room: room, top: top)
        }
        .frame(width: width, height: max(0, room.size.height - top), alignment: .top)
        .padding(.top, top)
    }

    /// 還沒孵的蛋坐在墊布上。純裝飾，讀屏不唸
    private func egg(sky: CGFloat, width: CGFloat) -> some View {
        let kind: SlimeKind = store.state.slimeKindPreview(name: "", floor: "", today: store.today)
        let look: SlimeLook = SlimeLook(kind: kind, stage: SlimeStage.egg, ease: 0, traits: [])
        let shape: SlimeShape = SlimeShape.of(kind)
        let tall: CGFloat = max(Sz.touch, sky + TodayEmpty.foot - Sp.s2)
        let wide: CGFloat = max(Sz.touch, min(TodayEmpty.eggWidth, width - Sz.screenMargin * 2))
        let w: CGFloat = SlimeView.fitted(kind, width: wide, height: tall)
        let h: CGFloat = SlimeView.height(kind, width: w)
        return SlimeView(look: look, width: w, moving: watched)
            .accessibilityHidden(true)
            .padding(.top, max(0, sky + TodayEmpty.foot - h * CGFloat(shape.bottom)))
    }

    /// 木櫃上那一排：左邊那一句（cream 字）、右邊紙色按鈕
    private var counter: some View {
        HStack(spacing: Sp.s3) {
            Text("現在沒有在養的")
                .domyType(Ty.headline)
                .foregroundStyle(Theme.cream)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            PaperButton("養一個") { onAdd() }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// 畢業那頁（原本叫「挖出來了」；docs/介面重新規劃-規格.md 三、7）：牠戴草帽坐在窗台場景裡，上面大標題「〇〇長大了」；
/// 木櫃上一張紙卡三個數字、一句話、「孵下一顆蛋」，木櫃下面露出地板（2026-12-25 房間三面牆：地板高照 RoomLayout）。
/// 這一頁不畫抽屜、貼紙、便條；切換選單也拿掉了（要換一隻到架子牆點牠）。留下的基因照舊，放在標題下面
struct DugView: View {
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    /// 舊呼叫留著：原本給切換選單的「加一個習慣」用，現在這一頁沒有地方按
    var onAdd: () -> Void = {}

    private static let slimeWidth: CGFloat = 160 // domy-ignore: 插畫尺寸
    /// 窗台線以上最少、最多留多高；腳底在窗台線下面多少；窗台線到櫃面多高（跟 TodayStage 同一組數字）
    private static let skyMin: CGFloat = 160 // domy-ignore: 插畫畫布高度
    private static let skyMax: CGFloat = 400 // domy-ignore: 插畫畫布高度
    private static let foot: CGFloat = 10 // domy-ignore: 插畫位置

    var body: some View {
        GeometryReader { geo in
            let room = RoomLayout(size: geo.size, top: 0, bottomInset: bottomInset)
            ScrollView {
                VStack(spacing: 0) {
                    top
                    Spacer(minLength: Sp.s6)
                    scene
                    counter
                    // 木櫃站在地板上：內容不超高時地板線跟另外兩面牆同一條
                    RoomFloor(height: room.floorHeight)
                }
                .frame(minHeight: geo.size.height)
            }
            .scrollIndicators(.hidden)
            // 捏著牠的時候不捲
            .modifier(SlimeHoldLock())
        }
        .background(Theme.wall)
    }

    /// 看著今天頁牠才動
    private var watched: Bool { store.page == 1 && store.route.isEmpty }

    /// 牆上：大標題、留下的基因
    private var top: some View {
        let slime: SlimeProfile? = store.state.justDug.flatMap { graduate($0) }
        return VStack(alignment: .leading, spacing: Sp.s2) {
            DomyHeader(title: heading, sub: store.today.long)
            if let slime, !slime.own.isEmpty { genes(slime) }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, Theme.pageTop)
        .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
    }

    /// 窗、窗台和牠。這一塊的底正好是櫃面的上緣，下面接 counter 自己鋪的木櫃圖
    private var scene: some View {
        GeometryReader { geo in
            let sky: CGFloat = max(0, geo.size.height - RoomSize.strip)
            ZStack(alignment: .top) {
                HomeScene(view: store.homeView, sky: sky, width: geo.size.width, moving: watched)
                // 舊紀錄對不到是哪一隻就不畫，只留窗台（跟 Sheets.swift 的 PotatoSheet 同一個做法）
                if let p = store.state.justDug, let slime = graduate(p) {
                    figure(slime, sky: sky, width: geo.size.width)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        .frame(minHeight: DugView.skyMin + RoomSize.strip, maxHeight: DugView.skyMax + RoomSize.strip)
        .layoutPriority(1)
    }

    /// 牠坐在窗台上，可以捏。草帽高出位子，連帽子一起要放得進窗台線以上
    private func figure(_ slime: SlimeProfile, sky: CGFloat, width: CGFloat) -> some View {
        let kind = slime.look.kind
        let shape: SlimeShape = SlimeShape.of(kind)
        let ratio = CGFloat(shape.ratio)
        let tall: CGFloat = max(Sz.touch, (sky + DugView.foot - Sp.s2) / (1 + SlimeView.headroom / ratio))
        let wide: CGFloat = max(Sz.touch, min(DugView.slimeWidth, width - Sz.screenMargin * 2))
        let w: CGFloat = SlimeView.fitted(kind, width: wide, height: tall)
        let h: CGFloat = SlimeView.height(kind, width: w)
        let feet = UnitPoint(x: 0.5, y: CGFloat(shape.bottom))
        return SlimeView(look: slime.look, width: w, moving: watched)
            .modifier(SlimeSqueeze(width: w, anchor: feet))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(slime.name)，\(slime.look.stage.label)")
            .padding(.top, max(0, sky + DugView.foot - h * CGFloat(shape.bottom)))
    }

    /// 木櫃上：三個數字一張紙卡、一句話、孵下一顆蛋
    private var counter: some View {
        VStack(alignment: .leading, spacing: Sp.s6) {
            if let p = store.state.justDug {
                DomyStatGrid(items: [
                    DomyStat(value: "\(p.nodes)", unit: "天", label: "做了"),
                    DomyStat(value: "\(p.ret)", unit: "次", label: "回來"),
                    DomyStat(value: "\(p.days)", unit: "天", label: "養了"),
                ], columns: 3)
            }
            Text("時機、東西擺的位置都留著，只是不用再記了。")
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.cream)
                .fixedSize(horizontal: false, vertical: true)
            // 第一次有史萊姆畢業：拿到畢業那一件穿戴（Core/WearRule.swift）
            if let crown: OutfitItem = store.state.newGraduateWear {
                Text(WearRule.cardTitle(crown) + "。")
                    .domyType(Ty.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.cream)
                    .fixedSize(horizontal: false, vertical: true)
            }
            PaperButton("孵下一顆蛋" + (store.state.queue.first.map { "：\($0)" } ?? ""), fullWidth: true) {
                store.plantNext()
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, Sp.s6)
        .padding(.bottom, Sp.s5)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity)
        .background {
            Image("Home-Front")
                .resizable()
                .accessibilityHidden(true)
        }
    }

    /// 大標「（名字）長大了」，沒取過名字就是角色名。舊紀錄對不到是哪一隻才寫「牠長大了」
    private var heading: String {
        guard let p: Potato = store.state.justDug, let slime: SlimeProfile = graduate(p) else { return "牠長大了" }
        return "\(slime.name)長大了"
    }

    /// 畢業的那隻，永遠畫牠。舊紀錄對不到習慣才是 nil
    private func graduate(_ p: Potato) -> SlimeProfile? {
        store.state.slimeProfile(p.habit ?? "", today: store.today)
    }

    /// 留下的基因：排得下就一排，排不下才換行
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

/// 整頁換掉今天頁的那一頁（放手兩週到了；畢業頁 2026-12-23 起自己排窗台場景）：兩個以上習慣時頂上留切換列（1-06）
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
/// 每列兩行：名稱＋「今天做了／今天還沒做」，現在看的那個打勾；分隔後「加一個習慣」，最後一段紅字「收起這個習慣」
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
                        Text(store.state.didLog(h.id, on: t) ? "今天做了" : "今天還沒做")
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
        .accessibilityLabel(waiting > 0 ? "切換習慣，還有 \(waiting) 個今天沒做" : "切換習慣")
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
