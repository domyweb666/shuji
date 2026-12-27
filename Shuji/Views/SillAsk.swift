import SwiftUI

// 牠在窗台開口問（docs/房間三面牆-規格.md 第七節 E 包）。原本是一張系統 sheet（WeekView.swift 的 AskSheet），
// 現在題目是牠頭上的泡泡，答案在木櫃上。題目、冷卻、每次打開最多一張都沒動（Store.takeAsk），這裡只換呈現。
// 零件的長相在 SillAskCards.swift。對外介面兩個，RootView 在用，不准動：
//
// 1. `SillAskLayer(ask: Binding<AutoAsk?>)`
//    RootView 疊在第 1 頁（窗台）上面，跟那一頁一樣大。ask 是這次打開要問的那一張
//    （RootView.presentAsk 從 store.takeAsk() 拿來塞進去）；問完、晚點再說都把它設回 nil。
//    Store 從環境拿，版面用 GeometryReader 加 `\.domyBottomInset` 算 RoomLayout，答案畫在 `RoomLayout.holdRow`。
// 2. `SillAskLayer.asking(_ ask: AutoAsk?) -> Bool`
//    這一張是不是由牠在窗台上問（要佔掉長按排）。RootView 拿它設環境值 `\.sillAsking`，
//    為真時 TodayView／TodayStage 不畫長按排與泡泡。現在八種都在窗台問，所以有 ask 就是真。
//    「放手兩週到了」不是 AutoAsk（看 store.showLetGoEnd），這個函式拿不到 Store，
//    所以 RootView 設 sillAsking 的時候另外補上 `|| store.showLetGoEnd`。
//
// 每一種怎麼問（按了做什麼都照 AskSheet 原本的）：
//   .dig        泡泡「養成了嗎？」            木櫃：養成了｜還沒
//   .letgo      泡泡「試試看，…不用記」        木櫃：試兩週｜先不要
//   .remindOff  泡泡「你已經不需要我提醒了」    木櫃：好｜繼續提醒
//   .remindOn   泡泡「要不要再提醒你一陣子？」  木櫃：好｜不用
//   .pressure   泡泡是那一句                   紙卡：兩顆長按鈕，右上「晚點再說」
//   .review     泡泡是四問的題目               紙卡：七格與四段進度，右上「晚點再說」；答完開週報（照 WeekSheet.submitted）
//   .back       泡泡「昨天有做嗎？／那幾天是？」 木櫃一顆「回答」→ 原本的 BackSheet
//   .basket     泡泡「「…」最近還在嗎？」       木櫃一顆「回答」→ 原本的 ResidentAskCard；
//               對不到史萊姆的舊紀錄：泡泡「「…」現在還會做嗎？」木櫃：會｜有點掉了
//   放手兩週到了 泡泡是那一題                   紙卡：DayCountPicker 與「記下來」

/// 現在畫的是哪一種問法
enum SillAskScene: String, Equatable {
    case dig, letgo, remindOff, remindOn
    case basketPlain, basketResident, back
    case pressure, review, letGoEnd

    /// 答案是蓋在木櫃上的紙卡（其他的是木櫃上那一排按鈕）
    var isCard: Bool { self == .pressure || self == .review || self == .letGoEnd }
}

/// 這一層開的系統 sheet：回來卡、每月問一句的卡、四問答完的週報
enum SillAskSheet: String, Identifiable {
    case back, resident, report
    var id: String { rawValue }
}

/// 疊在窗台那一頁上面、牠開口問的那一層
struct SillAskLayer: View {
    @Binding var ask: AutoAsk?
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 開著的系統 sheet
    @State private var sheet: SillAskSheet? = nil
    /// 這一張已經開過 sheet 了：sheet 收起來到 ask 清掉之間，泡泡不要再閃出來
    @State private var opened: Bool = false
    /// 每月問一句問的是哪一顆。答完 basketAsk 會換人，所以打開那一刻的留著
    @State private var potato: Potato? = nil
    /// 四問答完要看的週報
    @State private var report: WeekReport? = nil
    /// 四問問到第幾題（0 起算），泡泡跟著換
    @State private var reviewStep: Int = 0
    @AccessibilityFocusState private var bubbleFocused: Bool

    init(ask: Binding<AutoAsk?>) {
        self._ask = ask
    }

    /// 這一張是不是畫在窗台上（佔掉長按排）：八種都是
    static func asking(_ ask: AutoAsk?) -> Bool {
        ask != nil
    }

    /// 這一層的版面。不管那一頁有沒有鋪到狀態列後面都算得對：鋪上去了 top 是上安全區，沒有就是 0
    static func layout(_ geo: GeometryProxy, bottomInset: CGFloat) -> RoomLayout {
        let frame: CGRect = geo.frame(in: .global)
        let top: CGFloat = max(0, geo.safeAreaInsets.top - frame.minY)
        return RoomLayout(size: geo.size, top: top, bottomInset: bottomInset)
    }

    var body: some View {
        let now: SillAskScene? = current
        GeometryReader { geo in
            let room: RoomLayout = SillAskLayer.layout(geo, bottomInset: bottomInset)
            ZStack(alignment: .topLeading) {
                if let now {
                    blocker
                    dialog(now, room: room)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .allowsHitTesting(now != nil)
        .animation(reduceMotion ? Feel.transition : Feel.open, value: now)
        .sheet(item: $sheet, onDismiss: sheetClosed) { which in
            sheetBody(which)
        }
        .onChange(of: ask, initial: true) { _, v in prepare(v) }
        .onChange(of: now, initial: true) { _, v in moveFocus(v) }
    }

    // MARK: 現在問哪一種

    private var current: SillAskScene? {
        if opened { return nil }
        if let ask { return sceneOf(ask) }
        // 放手兩週到了：不是自動問的那幾張，到了就一直問到回答為止（原本是整頁的 LetGoEndView）
        if store.state.habit != nil, store.state.justDug == nil, store.showLetGoEnd { return .letGoEnd }
        return nil
    }

    private func sceneOf(_ ask: AutoAsk) -> SillAskScene {
        switch ask {
        case .back: return .back
        case .review: return .review
        case .dig: return .dig
        case .pressure: return .pressure
        case .letgo: return .letgo
        case .remindOff: return .remindOff
        case .remindOn: return .remindOn
        case .basket: return resident == nil ? .basketPlain : .basketResident
        }
    }

    /// 每月問一句問的那一顆：打開那一刻記下來的；還沒記到就先現算
    private var asked: Potato? {
        if let potato { return potato }
        return ask == .basket ? store.state.basketAsk(today: store.today) : nil
    }

    /// 那一顆在架子上的那一隻；對不到（舊紀錄）是 nil
    private var resident: SlimeResident? {
        guard let p: Potato = asked else { return nil }
        let list: [SlimeResident] = store.state.slimeResidents(today: store.today)
        return list.first { $0.potato.key == p.key }
    }

    private var floor: String { store.state.habit?.floor ?? "" }

    /// 現在養的那一隻叫什麼（讀屏念「〇〇說：…」）
    private var slimeName: String? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)?.name
    }

    private var questions: [String] { Phrases.reviewQuestions(floor: floor) }

    /// 泡泡裡那一句
    private func question(_ scene: SillAskScene) -> String {
        switch scene {
        case .dig: return "養成了嗎？"
        case .letgo: return "試試看，接下來兩週照常做，不用記"
        case .remindOff: return "你已經不需要我提醒了"
        case .remindOn: return "要不要再提醒你一陣子？"
        case .pressure: return "最近有特別忙或累的一週嗎？那週也照做了嗎？"
        case .basketPlain: return "「\(asked?.floor ?? "")」\n現在還會做嗎？"
        case .basketResident: return "「\(asked?.floor ?? "")」\n最近還在嗎？"
        case .back:
            let gap: PendingGap? = store.state.pendingGap(today: store.today)
            return (gap?.onlyYesterday ?? true) ? "昨天有做嗎？" : "那幾天是？"
        case .review:
            let all: [String] = questions
            return all.indices.contains(reviewStep) ? all[reviewStep] : ""
        case .letGoEnd:
            return Copy.t(.p3, ["floor": floor])
        }
    }

    // MARK: 畫面

    /// 擋住後面的房間：問的時候點不到窗戶、牠、抽屜
    private var blocker: some View {
        Color.clear
            .contentShape(Rectangle())
            .onTapGesture {}
            .accessibilityHidden(true)
    }

    /// 泡泡加答案，讀屏當成一個對話框
    private func dialog(_ scene: SillAskScene, room: RoomLayout) -> some View {
        ZStack(alignment: .topLeading) {
            bubble(scene, room: room)
            if scene.isCard {
                card(scene, room: room)
            } else {
                answerRow(scene, room: room)
            }
        }
        .frame(width: room.size.width, height: room.size.height, alignment: .topLeading)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { escape(scene) }
    }

    /// 泡泡：一行的時候頂在牠站的線上面 228；字多往上長，不高過窗頂＋8
    private func bubble(_ scene: SillAskScene, room: RoomLayout) -> some View {
        let side: CGFloat = Sz.screenMargin
        let width: CGFloat = max(0, room.contentWidth - side * 2)
        let top: CGFloat = room.windowTop + Sp.s2
        let bottom: CGFloat = room.sky - SillAskSize.bubbleLift + SillAskBubble.height + SillAskBubble.tail
        let height: CGFloat = max(SillAskBubble.height + SillAskBubble.tail, bottom - top)
        let pop: AnyTransition = reduceMotion
            ? AnyTransition.opacity
            : AnyTransition.scale(scale: SillAskSize.bubblePop, anchor: .bottom).combined(with: .opacity)
        return SillAskBubble(text: question(scene), name: slimeName)
            .accessibilityFocused($bubbleFocused)
            .frame(width: width, height: height, alignment: .bottom)
            .offset(x: room.contentLeft + side, y: bottom - height)
            .transition(pop)
    }

    /// 木櫃上那一排：放在長按排的位子
    private func answerRow(_ scene: SillAskScene, room: RoomLayout) -> some View {
        let row: CGRect = room.holdRow
        return SillAskAnswerRow(yes: yesTitle(scene), no: noTitle(scene),
                                onYes: { yes(scene) }, onNo: { no(scene) })
            .frame(width: row.width, height: row.height)
            .offset(x: row.minX, y: row.minY)
            .transition(.opacity)
    }

    /// 紙卡：底邊貼地板線，至少 RoomSize.askPaper 高（木櫃縮成一條之後比木櫃高，會蓋到窗台）；內容比較高就往上長
    private func card(_ scene: SillAskScene, room: RoomLayout) -> some View {
        let side: CGFloat = SillAskSize.cardSide
        let width: CGFloat = max(0, room.contentWidth - side * 2)
        let most: CGFloat = room.floorY - (room.windowTop + Sp.s2)
        return SillAskPaper(least: RoomSize.askPaper, most: most) {
            cardBody(scene)
        }
        .frame(width: width)
        .frame(height: max(0, room.floorY), alignment: .bottom)
        .offset(x: room.contentLeft + side)
        .transition(.opacity)
    }

    @ViewBuilder
    private func cardBody(_ scene: SillAskScene) -> some View {
        switch scene {
        case .review:
            SillAskReviewCard(questions: questions, step: $reviewStep, onSubmit: reviewed, later: later)
        case .letGoEnd:
            SillAskLetGoCard(onDone: { days in store.finishLetGo(days: days) })
        default:
            SillAskChoiceCard(yes: yesTitle(scene), no: noTitle(scene) ?? "",
                              onYes: { yes(scene) }, onNo: { no(scene) }, later: later)
        }
    }

    // MARK: 答案

    private func yesTitle(_ scene: SillAskScene) -> String {
        switch scene {
        case .dig: return "養成了"
        case .letgo: return "試兩週"
        case .remindOff, .remindOn: return "好"
        case .pressure: return "有，照做了"
        case .basketPlain: return "會"
        case .back, .basketResident: return "回答"
        case .review, .letGoEnd: return ""
        }
    }

    /// nil 是只有一顆鈕
    private func noTitle(_ scene: SillAskScene) -> String? {
        switch scene {
        case .dig: return "還沒"
        case .letgo: return "先不要"
        case .remindOff: return "繼續提醒"
        case .remindOn: return "不用"
        case .pressure: return "還沒遇到，或那週掉了"
        case .basketPlain: return "有點掉了"
        case .back, .basketResident, .review, .letGoEnd: return nil
        }
    }

    private func yes(_ scene: SillAskScene) {
        switch scene {
        case .dig:
            // 震動用拔出來那一下的（照 AskSheet）
            Haptic.pull()
            ask = nil
            store.route = []
            store.dig()
        case .letgo:
            store.startLetGo()
            ask = nil
        case .remindOff:
            store.stopReminder()
            ask = nil
        case .remindOn:
            let s: Store = store
            Task {
                if await CheckNotification.requestAuthorization() { s.setReminder(true) }
            }
            ask = nil
        case .pressure:
            store.setPressure(true)
            ask = nil
        case .basketPlain:
            answerBasket(true)
        case .back:
            open(.back)
        case .basketResident:
            open(.resident)
        case .review, .letGoEnd:
            break
        }
    }

    private func no(_ scene: SillAskScene) {
        switch scene {
        case .pressure:
            store.setPressure(false)
            ask = nil
        case .basketPlain:
            answerBasket(false)
        case .dig, .letgo, .remindOff, .remindOn:
            ask = nil
        case .back, .basketResident, .review, .letGoEnd:
            break
        }
    }

    /// 晚點再說：什麼都不記，這次打開不再問（照原本把 sheet 滑掉）
    private func later() {
        ask = nil
    }

    /// 讀屏的「退出」手勢：有「晚點再說」或「不要」的那幾種才有得退
    private func escape(_ scene: SillAskScene) {
        switch scene {
        case .pressure, .review, .dig, .letgo, .remindOff, .remindOn:
            ask = nil
        case .back, .basketPlain, .basketResident, .letGoEnd:
            break
        }
    }

    private func answerBasket(_ still: Bool) {
        if let p: Potato = asked { store.answerBasket(p, still: still) }
        ask = nil
    }

    /// 四問答完（照 WeekSheet.submitted）：記下來，週報開著就接著看，沒開就說一聲
    private func reviewed(_ scores: [Double]) {
        store.recordReview(scores: scores)
        if store.state.settings.weekCard, let r: WeekReport = store.openReport(from: "review") {
            report = r
            open(.report)
        } else {
            store.show(Copy.t(.done))
            ask = nil
        }
    }

    // MARK: 系統 sheet

    private func open(_ which: SillAskSheet) {
        opened = true
        sheet = which
    }

    @ViewBuilder
    private func sheetBody(_ which: SillAskSheet) -> some View {
        switch which {
        case .back:
            BackSheet(gap: store.state.pendingGap(today: store.today) ?? PendingGap(from: store.today, to: store.today))
        case .resident:
            if let resident {
                ResidentAskCard(resident: resident, onDone: { sheet = nil })
            }
        case .report:
            if let report {
                WeekPotatoesView(report: report, close: { sheet = nil })
                    .fullSheet()
            }
        }
    }

    /// sheet 收起來（答了、滑掉都一樣）：這一張問完了
    private func sheetClosed() {
        report = nil
        ask = nil
    }

    // MARK: 換一張、讀屏

    /// ask 換了：四問從第 1 題開始；每月問一句記下問的是哪一顆
    private func prepare(_ next: AutoAsk?) {
        reviewStep = 0
        potato = next == .basket ? store.state.basketAsk(today: store.today) : nil
        if next == nil { opened = false }
    }

    /// 問題出現：讀屏的焦點移到泡泡上
    private func moveFocus(_ next: SillAskScene?) {
        guard next != nil else { return }
        Task {
            try? await Task.sleep(for: .seconds(0.5))
            bubbleFocused = true
        }
    }
}
