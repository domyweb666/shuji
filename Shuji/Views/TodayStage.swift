import SwiftUI
import UIKit

/// 窗台那面牆的主體（2026-12-25 房間三面牆，docs/房間三面牆-規格.md 第二節「窗台」）。
/// 整頁的版面由 TodayView 算好給進來（RoomLayout）：窗從安全區下 20 長到窗台，牠坐在墊布上，
/// 窗台下面是站在地板上的木櫃（2026-12-27 排法 A：縮成一條，只有成長條與長按排；抽屜與貼紙搬到架子牆），最底下一條地板。
/// 原本上半的日期列、大標、切換選單、那排長大的圓點都拿掉了；習慣那句話在窗框的便條上（TodayView 疊在這一塊上面）。
/// 「出去玩／先不要」兩顆按鈕換成點窗戶：今天做了窗才開得了，開著的時候往下拉牠才是彈弓，再點一下窗就關上。
/// 蠟燭、地瓜罐都收起來了（RoomRule.sillCandle、sillJar）；木櫃上長按排的上面多一行成長條（SillGrow.swift，
/// 2026-12-27 餵大牠）：寫再幾天會怎樣，按滿餵下去那一刻往前長一格。沒做的日子牠照樣站著，畫面上沒有任何催促。
///
/// 2026-12-22「不無聊五樣」（docs/史萊姆-不無聊五樣-規格.md）：牠頭上會多三樣東西，一次只出一樣——
/// 還沒餵時「你不在的時候」那一行和窗台上的小東西；餵到學會動作的那一顆出一張卡；餵完牠講一句的泡泡。
/// 餵完的順序：吃 → 取名字的卡（第一顆）→ 學會的卡 → 泡泡。頭上放不下就先縮牠。
struct TodayStage: View {
    /// 這一頁的版面：地板線、木櫃、牠站的線、窗（TodayView 用整頁的寬高算）
    var room: RoomLayout
    /// 看著今天頁牠才動（別頁、上面蓋著表單、推進子頁都停）
    var watched: Bool
    /// 做完還在演（取名字的卡、學會的卡）：外面自動問的卡先等（TodayView）
    @Binding var busy: Bool
    /// 窗戶打開了（瞄準中，或牠在外面玩）：窗框上的便條先收掉，才看得到要瞄哪裡（TodayView）
    @Binding var opened: Bool
    /// 按滿：記一節（TodayView.recordNode，震動和聲音都在那裡）
    var onRecord: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 截圖用：固定畫某一種痕跡，或停在剛學會那一刻
    @Environment(\.slimeFunPreview) private var preview
    @Environment(\.scenePhase) private var scenePhase
    /// 牠正在窗台開口問（SillAskLayer 在畫）：長按排與泡泡讓給牠
    @Environment(\.sillAsking) private var asking
    @Environment(\.dynamicTypeSize) private var typeSize

    /// 按滿之後飛向牠的那顆地瓜在不在、飛到哪（0 在長按鈕上、1 在嘴邊）
    @State private var feeding = false
    @State private var bite: CGFloat = 0
    /// 長按鈕上的地瓜在螢幕的哪裡（.global，HoldButton 回報）
    @State private var dropFrame: CGRect? = nil
    /// 按滿那一刻：炸開從這裡算時間，收完清掉（清掉畫面才停下來不再重畫）
    @State private var burstAt: Date? = nil
    @State private var burstTask: Task<Void, Never>? = nil
    /// 點了窗戶：窗戶打開，這時往下拉牠才是彈弓；再點一下窗回一般狀態
    @State private var aiming: Bool = false
    /// 今天還沒做就點了窗：把手晃一下，晃了幾次
    @State private var latchShakes: Int = 0
    /// 牠在窗外玩夠了該回窗台：時間不會自己通知畫面，到點就加一，讓畫面重看一次
    @State private var homeTick: Int = 0
    /// 地瓜還在飛：牠先醒著等，吃到了才閉眼
    @State private var chewing = false
    /// 吃到那一下身體壓扁
    @State private var squashed = false
    @State private var feedTask: Task<Void, Never>? = nil
    /// 點牠彈出來的那張卡開著沒
    @State private var showCard: Bool = false
    /// 剛餵完、後面那幾樣還沒演完：泡泡先不出來
    @State private var staging: Bool = false
    /// 取名字的卡開著沒（SlimeNameSheet）
    @State private var naming: Bool = false
    /// 學會的卡開著：是哪個動作
    @State private var learned: SlimeMove? = nil
    /// 身上長出東西的卡開著：長了什麼
    @State private var sprout: SlimeTrait? = nil
    /// 拿到穿戴的卡開著：拿到哪一件（Core/WearRule.swift）
    @State private var wearGift: OutfitItem? = nil
    /// 地瓜還在飛的時候身上先照吃之前畫，吃到那一刻才長出來
    @State private var oldTraits: [SlimeTrait]? = nil
    /// 牠正在做的那個動作、做了幾次（SlimeMoveFX 看到次數變了就做一次）
    @State private var actMove: SlimeMove? = nil
    @State private var actPlays: Int = 0
    /// 取名字的卡收了之後要接著出的那張學會的卡
    @State private var waitingMove: SlimeMove? = nil
    @State private var showTask: Task<Void, Never>? = nil
    /// 彈出窗外：手指拉到哪、正在飛的那一趟、風鈴哪一刻被撞、帶回來的明信片開著沒
    @State private var pull: FlingPull? = nil
    @State private var flight: SlimeFlight? = nil
    @State private var flightTask: Task<Void, Never>? = nil
    @State private var bellHit: Date? = nil
    @State private var postcard: Postcard? = nil
    /// 出遠門：氣球選了去哪、選地方那張開著沒、牠要上氣球（還在飛過去）、正坐著氣球離開、遠門寄回來的明信片
    @State private var destination: HomeView? = nil
    @State private var choosing: Bool = false
    @State private var boarding: Bool = false
    @State private var ride: SlimeRide? = nil
    @State private var farCard: FarCard? = nil

    /// 史萊姆最寬多少（照畫布）。畫面矮的時候先縮牠
    private static let slimeWidth: CGFloat = 240 // domy-ignore: 插畫尺寸
    /// 腳底在窗台線下面多少（坐在墊布中間）
    private static let foot: CGFloat = 10 // domy-ignore: 插畫位置
    /// 木櫃上那一排（狀態膠囊加按鈕）最寬多少
    private static let rowWidth: CGFloat = 318 // domy-ignore: 畫板木櫃上那一排的寬，套件沒有這個代號
    /// 地瓜飛多久、牠壓扁多久才彈回來。飛慢一點才看得出是地瓜（2026-12-26，原本 0.3），整段約 1.1 秒
    private static let flySeconds: Double = 0.6
    private static let squashSeconds: Double = 0.14
    /// 彈回來之後停一下，才出後面的卡或泡泡
    private static let restSeconds: Double = 0.35
    /// 學會的卡開幾秒自己收
    private static let learnSeconds: Double = 3
    /// 取名字的卡收下去要一點時間，等它收完才接後面的
    private static let sheetSeconds: Double = 0.45
    /// 頭上的葉子多寬（身體寬的倍數）、彈高那張卡多留多高、回來那朵花高出頭頂多少（身體寬的倍數）
    private static let leafWide: CGFloat = 0.34
    private static let flowerRise: CGFloat = 0.12
    /// 身上的兩塊泥：在位子的哪裡（寬高的比例）、多大（位子寬的倍數），照畫板 Fun-Away
    private static let mud: [(at: CGPoint, size: CGSize)] = [
        (at: CGPoint(x: 0.21, y: 0.62), size: CGSize(width: 0.067, height: 0.042)),
        (at: CGPoint(x: 0.76, y: 0.69), size: CGSize(width: 0.05, height: 0.033)),
    ]

    private var t: DayKey { store.today }
    private var log: DayLog? { store.state.log(on: t) }
    private var doneToday: Bool { log?.t == .done }
    private var onLetGo: Bool { store.state.letgoDaysLeft(today: t) != nil }

    /// 現在看的這個習慣的史萊姆。對不到就不畫牠，格子和按鈕照樣在
    private var slime: SlimeProfile? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: t)
    }

    /// 窗框上那張便條的底大概在哪（離窗框頂多遠）。字級大的時候便條會長高一點（便條的字封頂在 xxLarge）
    private var noteBottom: CGFloat {
        var scale: CGFloat = 1
        if typeSize >= DynamicTypeSize.xxLarge {
            scale = 1.3
        } else if typeSize >= DynamicTypeSize.xLarge {
            scale = 1.15
        }
        return room.noteDrop + SillSize.noteTall * scale
    }

    /// 牠和牠頭上的東西最高能到哪（離窗框頂多遠）：便條下面還要留窗把手的位子。
    /// 窗開著的時候便條與把手都收起來了，就到窗框頂。矮窗的把手在右邊窗框上，不用留
    private func ceiling(_ place: HomeWindow?) -> CGFloat {
        guard place != nil, !opened else { return 0 }
        if room.short { return noteBottom + Sp.s1 }
        return noteBottom + Sp.s1 + RoomSize.latch + Sp.s1
    }

    /// 窗把手的中心離窗框頂多高：平常在窗框正中間；不壓到便條，也盡量讓開牠頭上的東西（泡泡、卡）
    /// 矮窗：在右邊窗框上，風鈴下面、地瓜罐上面
    private func latchY(_ slime: SlimeProfile?, size: CGSize?, sky: CGFloat, crown: CGFloat, headroom: CGFloat,
                        place: HomeWindow?, indoors: Bool) -> CGFloat {
        let half: CGFloat = RoomSize.latch / 2
        if room.short {
            let bell: CGFloat = place?.bell?.height ?? 0
            return HomeScene.bar + bell + Sp.s1 + half
        }
        let highest: CGFloat = noteBottom + Sp.s1 + half
        var y: CGFloat = room.windowHeight / 2
        if let slime, let size, indoors {
            let clear: CGFloat = headTop(slime.look, size: size, sky: sky, crown: crown) - headroom
            y = min(y, clear - Sp.s1 - half)
        }
        return max(highest, y)
    }

    /// 牠現在在窗外哪裡玩；玩夠了（FlingRule.playSeconds）回窗台就是 nil。還在飛的時候也先不算
    private var away: HomeSpot? {
        _ = homeTick
        guard flight == nil, let slime else { return nil }
        return store.state.playingSpot(slime.id, today: t, now: store.now())
    }

    /// 今天彈出去過了（回來了也算）
    private var went: Bool {
        guard let slime else { return false }
        return store.state.wentOut(slime.id, today: t)
    }

    /// 牠在出遠門的那一趟。還在飛、還在坐上氣球的時候先不算
    private var trip: Trip? {
        guard flight == nil, ride == nil, let slime, let trip = store.state.currentTrip(today: t),
              trip.habit == slime.id else { return nil }
        return trip
    }

    /// 今天的便當還沒挑（從小工具餵的，打開也會補問）
    private var picking: Bool {
        guard let slime else { return false }
        return store.state.lunchWaiting(slime.id, today: t)
    }

    /// 窗外還沒撿的。牠飛過去的路上，要撿的那樣先留著，落地才不見
    private var things: [HomeThing] {
        var before: AppState = store.state
        // today 會讀 store，不在改資料的閉包裡叫，先存起來
        let day: DayKey = t
        if flight != nil, let id = slime?.id {
            before.outings.removeAll { $0.habit == id && $0.day == day }
        }
        return HomeThing.left(store.homeView, in: before)
    }

    /// 氣球選好去哪了
    private var going: HomeView? {
        guard let destination, store.tripPlaces.contains(destination) else { return nil }
        return destination
    }

    /// 窗可以開（把手旁邊有「開窗」）：做過、演完了、今天還沒出去
    private var ready: Bool {
        guard let slime, !staging, !chewing, !naming, learned == nil, sprout == nil, wearGift == nil, !cardShot else { return false }
        return slime.look.stage != .egg && store.state.canFling(slime.id, today: t)
    }

    /// 瞄準中：點了窗、窗開著，這時往下拉牠才是彈弓。截圖可以固定在這個樣子
    private var aimingNow: Bool {
        guard ready else { return false }
        if aiming || preview == .aim { return true }
        if case .pull(_, _)? = preview { return true }
        return false
    }

    /// 窗戶要不要打開：瞄準中、在飛、牠在外面玩
    private var wantsOpen: Bool { aimingNow || flight != nil || ride != nil || away != nil }

    /// 窗、牠、木櫃上的東西：一塊從窗框頂排到這一頁的底（裡面的座標原點在窗框頂）。
    /// 從 body 拆出來：body 後面那串 onChange／task／sheet 才不會太長編不動
    @ViewBuilder
    private var scene: some View {
        let slime: SlimeProfile? = self.slime
        // 牠頭上的四樣，一次只有一樣：學會的卡、長出東西的卡、泡泡、你不在的時候那一行
        let card: SlimeMove? = slime.flatMap { shownCard($0) }
        let bud: SlimeTrait? = card == nil ? slime.flatMap { shownSprout($0) } : nil
        // 瞄準的時候泡泡先收掉，才看得到要瞄哪裡；牠在窗台開口問的時候，泡泡讓給牠要問的那一句
        let quiet: Bool = card != nil || bud != nil || wearGift != nil || aimingNow || asking
        let line: String? = quiet ? nil : slime.flatMap { shownLine($0) ?? homeLine($0) }
        let trace: SlimeTrace? = line == nil ? slime.flatMap { shownTrace($0) } : nil
        let headroom: CGFloat = bud != nil || wearGift != nil ? SlimeLearnCard.height + Sp.s3
            : headRoom(card: card, line: line, trace: trace)
        let top: CGFloat = room.windowTop
        GeometryReader { geo in
            block(slime, card: card, line: line, trace: trace, headroom: headroom,
                  origin: geo.frame(in: .global).origin)
        }
        .frame(width: room.size.width, height: max(0, room.size.height - top))
        .padding(.top, top)
    }

    /// 那一塊裡由後到前：場景（窗、窗台、木櫃、地板、蠟燭與罐子、窗戶那顆按鈕）、牠、木櫃上的東西、牠頭上的東西
    private func block(_ slime: SlimeProfile?, card: SlimeMove?, line: String?, trace: SlimeTrace?,
                       headroom: CGFloat, origin: CGPoint) -> some View {
        let width: CGFloat = room.size.width
        // 牠站的線離這一塊的頂多高
        let sky: CGFloat = room.sceneSky
        let over: CGFloat = slime.map { self.crown($0.look, leaf: trace == .leaf) } ?? 0
        let place: HomeWindow? = HomeWindow.of(sky: sky, width: width, open: opened)
        let limit: CGFloat = ceiling(place)
        let size: CGSize? = slime.map {
            slimeSize($0.look, sky: sky, width: width, headroom: headroom, crown: over, place: place, ceiling: limit)
        }
        let away: HomeSpot? = self.away
        let trip: Trip? = self.trip
        let indoors: Bool = flight == nil && ride == nil && away == nil && trip == nil
        let parked: Bool = ride == nil && (boarding || !store.tripPlaces.isEmpty)
        let latch: CGFloat = latchY(slime, size: size, sky: sky, crown: over, headroom: headroom,
                                    place: place, indoors: indoors)
        let cloth: CGFloat = clothScale(slime?.look, sky: sky, width: width, place: place, ceiling: limit)
        return ZStack(alignment: .top) {
            backdrop(slime, away: away, place: place, parked: parked, latch: latch, sky: sky, width: width,
                     cloth: cloth)
            if let slime, let size, let trace {
                groundTrace(trace, look: slime.look, size: size, sky: sky, width: width)
                    .transition(.opacity)
            }
            if let slime, let size, indoors {
                figure(slime, size: size, sky: sky, span: width, card: card, place: place)
            }
            if let slime, let away, let place {
                awayDoor(slime, away, place: place)
            }
            tripLayer(slime, trip, size: size, sky: sky, width: width, place: place, parked: parked)
            if let slime, let size, let trace {
                bodyTrace(trace, look: slime.look, size: size, sky: sky, width: width)
                    .transition(.opacity)
            }
            cabinet(slime)
            if let slime, let size {
                overhead(slime, size: size, card: card, line: line, trace: trace, crown: over, place: place,
                         indoors: indoors, sky: sky, width: width, origin: origin)
            }
        }
        .frame(width: width, height: max(0, room.size.height - room.windowTop), alignment: .top)
        // 記下去那一刻痕跡和那一行一起淡掉；頭上換東西時牠的大小、窗把手的位置也跟著順順地變
        .animation(Feel.transition, value: trace)
        .animation(Feel.transition, value: headroom)
        .animation(Feel.transition, value: asking)
    }

    /// 最後面那一層：窗與窗台（HomeScene，木櫃畫到地板線為止）、地板、蠟燭與罐子、窗戶那顆按鈕與把手
    @ViewBuilder
    private func backdrop(_ slime: SlimeProfile?, away: HomeSpot?, place: HomeWindow?, parked: Bool, latch: CGFloat,
                          sky: CGFloat, width: CGFloat, cloth: CGFloat) -> some View {
        let ground: CGFloat = max(0, room.floorY - room.windowTop)
        HomeScene(view: store.homeView, sky: sky, width: width, moving: watched && !showCard && !naming, open: opened,
                  guests: guests(slime, away), bellHit: bellHit,
                  things: things, balloon: parked, clothScale: cloth)
            .frame(height: ground, alignment: .top)
        RoomFloor(height: room.floorHeight)
            .padding(.top, ground)
        SillProps(sky: sky, width: width)
        if let place {
            let roomy: Bool = place.roomy
            let knobX: CGFloat = room.short ? place.frame.maxX - HomeScene.bar / 2 : width / 2
            let knob: CGPoint? = opened ? nil : CGPoint(x: knobX, y: latch)
            SillWindowDoor(frame: place.frame, latch: knob, latchAside: room.short, ready: ready && roomy, open: opened,
                           aiming: aimingNow, shakes: latchShakes) {
                tapWindow(slime, roomy: roomy)
            }
        }
    }

    /// 成長條現在畫成什麼樣。地瓜還在飛的那一下先照吃之前畫，吃到那一刻才往前長
    private func growStatus(_ p: SlimeProfile) -> GrowStatus {
        let flying: Bool = doneToday && chewing
        let nodes: Int = flying ? max(0, p.nodes - 1) : p.nodes
        let hat: Int = RoomRule.hatSteps(store.state.signals(today: t))
        return GrowRule.status(nodes: nodes, hat: hat, fedToday: doneToday && !chewing)
    }

    /// 成長條出不出來：放手中不用記，先收起來；瞄準的時候畫面留給彈弓；牠在窗台開口問的時候木櫃讓給牠
    private var showsGrow: Bool { !asking && !onLetGo && !aimingNow }

    /// 木櫃上：成長條、長按排（牠在窗台開口問的時候讓給牠的答案）
    @ViewBuilder
    private func cabinet(_ slime: SlimeProfile?) -> some View {
        let top: CGFloat = room.windowTop
        let row: CGRect = room.holdRow
        if let slime, showsGrow {
            let line: CGRect = room.growRow
            SillGrowLine(status: growStatus(slime))
                .frame(maxWidth: TodayStage.rowWidth)
                .frame(width: max(0, line.width), height: line.height)
                .padding(.top, max(0, line.minY - top))
                .transition(.opacity)
        }
        if !asking {
            counter(slime)
                .frame(maxWidth: TodayStage.rowWidth)
                .frame(width: max(0, row.width), height: row.height)
                .padding(.top, max(0, row.minY - top))
                .animation(Feel.transition, value: log?.t)
        }
    }

    /// 最前面那一層：飛向牠的地瓜、你不在的時候那一行、泡泡、學會的卡、彈弓的虛線、正在飛的牠
    @ViewBuilder
    private func overhead(_ slime: SlimeProfile, size: CGSize, card: SlimeMove?, line: String?, trace: SlimeTrace?,
                          crown: CGFloat, place: HomeWindow?, indoors: Bool, sky: CGFloat, width: CGFloat,
                          origin: CGPoint) -> some View {
        feast(slime, size: size, sky: sky, width: width, origin: origin)
        let top: CGFloat = headTop(slime.look, size: size, sky: sky, crown: crown)
        if let trace {
            above(top - Sp.s3, own: SlimeTraceLine.height) { SlimeTraceLine(trace: trace) }
                .transition(.opacity)
        }
        if let line, indoors, pull == nil {
            above(top - Sp.s2, own: SlimeBubble.height + SlimeBubble.tail) {
                SlimeBubble(text: line, name: slime.name)
            }
            .transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
        }
        if let card {
            above(top - Sp.s3 - cardExtra(card), own: SlimeLearnCard.height) {
                SlimeLearnCard(name: slime.name, move: card, nodes: slime.nodes) { closeLearn() }
            }
            .transition(.scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
        }
        if card == nil, let bud = shownSprout(slime) {
            above(top - Sp.s3, own: SlimeLearnCard.height) {
                SlimeSproutCard(name: slime.name, trait: bud, nodes: slime.nodes) { closeSprout() }
            }
            .transition(.scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
        }
        // 拿到穿戴的卡：排在學會、長出東西的卡後面，一次一張
        if card == nil, shownSprout(slime) == nil, let item = wearGift {
            above(top - Sp.s3, own: SlimeLearnCard.height) {
                SlimeWearCard(item: item, nodes: slime.nodes) { closeWear() }
            }
            .transition(.scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
        }
        if let aim = previewPull ?? pull, aim.armed, indoors, let place {
            FlingDots(pull: aim, from: footLine(sky, place), place: place,
                      lift: size.width * SlimeView.bodyScale(slime.look.stage) * 0.35)
        }
        if let flight, let place {
            SlimeFlightView(flight: flight, look: slime.look, size: size, place: place)
        }
    }

    /// 點窗戶（或把手）。開著：關上。今天做了、彈得出去：打開。今天還沒做：把手晃一下，講一句。
    /// 牠在外面、出遠門、蛋、今天跳過、放手中：點了沒事
    private func tapWindow(_ slime: SlimeProfile?, roomy: Bool) {
        if aimingNow {
            stopAiming()
            return
        }
        guard let slime, flight == nil, ride == nil, away == nil, trip == nil else { return }
        if ready && roomy {
            startAiming(slime)
            return
        }
        guard log == nil, !onLetGo, slime.look.stage != .egg else { return }
        Haptic.select()
        latchShakes += 1
        store.show("今天做了，窗戶就能開")
    }

    var body: some View {
        let slime: SlimeProfile? = self.slime
        scene
        // 換習慣就是換一隻：飛到一半的收掉
        .onChange(of: slime?.id) { _, _ in settle() }
        .onChange(of: wantsOpen, initial: true) { _, open in
            withAnimation(Feel.transition) { opened = open }
        }
        // 出門帶回來的明信片：打開今天頁就給看
        .task(id: PostcardMoment(habit: slime?.id, day: t, watched: watched)) { await showPostcard() }
        // 牠在窗外玩：等到該回來的那一刻再看一次；回前景、換日、換習慣都重新等
        .task(id: PlayWatch(habit: slime?.id, day: t, went: went, flying: flight != nil, active: scenePhase == .active)) {
            await waitHome()
        }
        .sheet(item: $postcard, onDismiss: { postcardClosed() }) { card in
            PostcardSheet(card: card, gift: Keepsake.at(card.spot.id), onKeep: { postcard = nil })
        }
        .modifier(TripSheets(farCard: $farCard, choosing: $choosing, chosen: going,
                             onPick: { choose($0) }, onClosed: { postcardClosed() },
                             onChosen: { busy = picking }))
        // 便當還沒挑：自動問的卡先等
        .onChange(of: picking, initial: true) { _, waiting in
            if waiting {
                busy = true
            } else if !staging, flight == nil, ride == nil {
                busy = false
            }
        }
        // 復原今天那一顆：卡、泡泡都收掉
        .onChange(of: doneToday) { _, done in
            if !done { settle() }
        }
        // 取名字（第一顆餵完、孵出來之後）：卡收了才接後面的
        .sheet(isPresented: $naming, onDismiss: { named() }) {
            if let slime {
                SlimeNameSheet(habitID: slime.id, onDone: { naming = false })
            }
        }
        // 點牠（或蛋）彈一張卡：兩條進度、看家譜（SlimeCard.swift）
        .sheet(isPresented: $showCard) {
            if let slime {
                SlimeCardSheet(slime: slime, onFamily: { openFamily() })
            }
        }
    }

    // MARK: 史萊姆

    /// 記好了就打盹；地瓜還在飛的那一下、學會的卡開著的時候先醒著
    /// 瞄準中、等著被彈出去的時候也醒著
    private var asleep: Bool {
        doneToday && !chewing && learned == nil && sprout == nil && wearGift == nil && !cardShot && !aimingNow
    }

    /// 截圖固定開著一張卡（學會、長出東西）
    private var cardShot: Bool { preview == .learned || preview == .sprouted }

    /// 今天是回來的那一節：頭上開一朵花
    private var back: Bool { doneToday && !chewing && store.state.isReturn(t) }

    /// 頭上有沒有東西高出去：成體的配件（小芽、旗子、鉛筆），或戴著帽子、頭上的小東西（完整版的穿戴）
    private func hasTop(_ look: SlimeLook) -> Bool {
        if look.topped(full: Purchases.shared.can(.outfit)) { return true }
        return look.stage == .adult && look.traits.contains(where: { $0.gene == .place })
    }

    /// 牠頭頂上還有東西高出去多少（位子寬的倍數）：配件、頂著的葉子、回來那朵花
    private func crown(_ look: SlimeLook, leaf: Bool) -> CGFloat {
        if hasTop(look) { return SlimeView.headroom }
        let scale: CGFloat = SlimeView.bodyScale(look.stage)
        // 還沒到成體就長出來（或繼承來）的配件，跟著身體小一號
        if look.stage != .egg, look.traits.contains(where: { $0.gene == .place }) { return SlimeView.headroom * scale }
        if leaf { return TodayStage.leafWide * SlimeTraceMark.leafRatio * 0.8 * scale }
        if back { return TodayStage.flowerRise * scale }
        return 0
    }

    /// 牠頭上現在要留多高：學會的卡、泡泡、你不在的時候那一行，都沒有就只留一點
    private func headRoom(card: SlimeMove?, line: String?, trace: SlimeTrace?) -> CGFloat {
        if let card { return SlimeLearnCard.height + Sp.s3 + cardExtra(card) }
        if line != nil { return SlimeBubble.height + SlimeBubble.tail + Sp.s2 }
        if trace != nil { return SlimeTraceLine.height + Sp.s3 }
        return Sp.s2
    }

    /// 學的是彈高：卡離牠遠一點，跳起來才不會撞到
    private func cardExtra(_ move: SlimeMove) -> CGFloat { move == .hop ? Sp.s8 : 0 }

    /// 牠畫多大：最寬 slimeWidth，窗台線以上放不下就照高縮。成體頭上有配件的多留一截給配件。
    /// headroom 是頭上要留給泡泡、卡的高度：放不下就縮牠，最多縮到一半（再小就讓卡蓋到牠）。
    /// ceiling 是牠和頭上的東西最高能到哪（離這一塊的頂多遠）：上面是便條與窗把手
    private func slimeSize(_ look: SlimeLook, sky: CGFloat, width: CGFloat, headroom: CGFloat, crown: CGFloat,
                           place: HomeWindow?, ceiling: CGFloat) -> CGSize {
        let kind = look.kind
        let shape: SlimeShape = SlimeShape.of(kind)
        let ratio = CGFloat(shape.ratio)
        let head: CGFloat = hasTop(look) ? 1 + SlimeView.headroom / ratio : 1
        // 窗台線以上能用的高
        let span: CGFloat = max(0, sky - ceiling)
        // 整個位子放得進去
        let whole: CGFloat = (span + TodayStage.foot - Sp.s2) / head
        // 牠實際只畫位子的 scale 倍高：頭頂往上要有 headroom
        let drawn: CGFloat = CGFloat(shape.bottom) * SlimeView.bodyScale(look.stage) + crown / ratio
        let under: CGFloat = (span + TodayStage.foot - headroom) / drawn
        // 多米 2026-12-27：矮窗（SE）牠太小。頭上沒有泡泡、卡的時候，讓牠往上躲進便條下緣後面一點
        // （便條畫在牠前面，字不會被蓋到）。頭上有東西、窗開著、大手機都照原本的算
        let bare: Bool = headroom <= Sp.s2
        let tuck: CGFloat = room.short && bare && place != nil && !opened ? RoomSize.noteTuck : 0
        let roomy: CGFloat = whole + tuck / head
        let fits: CGFloat = under + tuck / drawn
        var tall: CGFloat = max(Sz.touch, min(roomy, max(whole / 2, fits)))
        // 牠在窗台開口問：泡泡固定在牠站的線上面（SillAskSize.bubbleLift），窗變高之後牠長大了，頭不要頂進泡泡裡
        if asking {
            let gap: CGFloat = SillAskSize.bubbleLift - SillAskBubble.height
            tall = min(tall, max(Sz.touch, (gap + TodayStage.foot) / drawn))
        }
        var wide: CGFloat = max(Sz.touch, min(TodayStage.slimeWidth, width - Sz.screenMargin * 2))
        // 窗戶打開：牠縮到窗景的四成多寬，才看得到要瞄哪裡
        if opened, let place {
            wide = max(Sz.touch, min(wide, place.picture.width * 0.44 / SlimeView.bodyScale(look.stage)))
        }
        let w = SlimeView.fitted(kind, width: wide, height: tall)
        return CGSize(width: w, height: SlimeView.height(kind, width: w))
    }

    /// 墊布畫成原本的幾倍：矮窗（SE）牠小，墊布跟著縮，牠才不會比墊布小很多。
    /// 照牠頭上沒東西時的大小算，泡泡出來墊布不會跟著跳。大手機、窗開著、沒有牠都是 1
    private func clothScale(_ look: SlimeLook?, sky: CGFloat, width: CGFloat, place: HomeWindow?,
                            ceiling: CGFloat) -> CGFloat {
        guard room.short, !opened, let look else { return 1 }
        let over: CGFloat = crown(look, leaf: false)
        let rest: CGSize = slimeSize(look, sky: sky, width: width, headroom: Sp.s2, crown: over, place: place,
                                     ceiling: ceiling)
        return min(1, max(RoomSize.clothSmallest, rest.width / RoomSize.clothFits))
    }

    /// 牠的位子頂端離這一塊的頂多高：身體下緣踩進土面 foot
    private func figureTop(_ kind: SlimeKind, size: CGSize, sky: CGFloat) -> CGFloat {
        sky + TodayStage.foot - size.height * CGFloat(SlimeShape.of(kind).bottom)
    }

    /// 牠看得到的頭頂（含頭上的配件、葉子、花）離這一塊的頂多高。泡泡、卡擺在這上面
    private func headTop(_ look: SlimeLook, size: CGSize, sky: CGFloat, crown: CGFloat) -> CGFloat {
        let drawn: CGFloat = size.height * CGFloat(SlimeShape.of(look.kind).bottom) * SlimeView.bodyScale(look.stage)
        return sky + TodayStage.foot - drawn - size.width * crown
    }

    /// 把一樣東西擺在牠頭上：底邊在 y，左右留邊。放不下（y 比它自己還矮）就貼著這一塊的頂，不往上蓋到開關句
    private func above<V: View>(_ y: CGFloat, own: CGFloat, @ViewBuilder _ content: () -> V) -> some View {
        content()
            .padding(.horizontal, Sz.screenMargin)
            .frame(maxWidth: Theme.contentMaxWidth)
            .frame(maxWidth: .infinity)
            .frame(height: max(own, y), alignment: .bottom)
    }

    /// 點一下彈一張卡；一碰就捏，放開牠做一個會的動作（SlimeSqueeze 分得開這兩個）。
    /// 沒做、做過、蛋都一樣能捏；只有瞄準中（點了窗、窗開著）往下拉才是彈弓。
    /// 2026-12-25：蛋以外的還能拎起來，放開掉回墊子。span 是這一塊多寬
    private func figure(_ p: SlimeProfile, size: CGSize, sky: CGFloat, span: CGFloat, card: SlimeMove?,
                        place: HomeWindow?) -> some View {
        let kind = p.look.kind
        let feet = UnitPoint(x: 0.5, y: CGFloat(SlimeShape.of(kind).bottom))
        // 能拎到哪：頭頂到這一塊的頂、身體的邊到這一塊的左右邊，各留一小段
        let grown: CGFloat = SlimeView.bodyScale(p.look.stage)
        let reachUp: CGFloat = max(0, sky + TodayStage.foot - size.height * feet.y * grown - Sp.s2)
        let reachSide: CGFloat = max(0, (span - size.width * grown) / 2 - Sp.s2)
        let reach: SlimeSoft.Bounds? = p.look.stage == .egg
            ? nil
            : SlimeSoft.Bounds(left: Double(reachSide), right: Double(reachSide), up: Double(reachUp))
        // 截圖：停在剛學會的那個動作做到一半
        let frozen: Bool = preview == .learned && card != nil
        let canPull: Bool = aimingNow && opened && (place?.roomy ?? false)
        var look: SlimeLook = p.look
        if chewing, let oldTraits { look.traits = oldTraits }
        // 接物理的時候要把牠拍成圖：照現在畫的這一隻，不動、表情另外給
        let shown: SlimeLook = look
        let dozing: Bool = asleep
        let flowered: Bool = back
        let wide: CGFloat = size.width
        // 卡開著的時候牠先不動
        return SlimeView(look: look, width: size.width, asleep: asleep,
                         moving: watched && !showCard && !naming, bloom: back)
            // 吃到了瞇眼笑，後面的卡演完才打盹。捏著的時候外面會給別的表情，不蓋掉
            .transformEnvironment(\.slimeMood) { mood in
                if mood == nil, staging, !chewing { mood = .happy }
            }
            // 剛學會的那一個先做一次
            .modifier(SlimeMoveFX(look: p.look, width: size.width, move: frozen ? card : actMove,
                                  play: actPlays, frozen: frozen))
            .scaleEffect(x: squashed ? 1.1 : 1, y: squashed ? 0.8 : 1, anchor: feet)
            .modifier(SlimeSqueeze(width: size.width, anchor: feet, onTap: { openCard() },
                                   look: p.look, moves: p.moves,
                                   onPull: canPull ? { pulled($0) } : nil,
                                   onFling: canPull ? { fling($0, p, size: size, sky: sky, place: place) } : nil,
                                   lift: reach,
                                   portrait: { mood in
                                       AnyView(SlimeView(look: shown, width: wide, asleep: dozing && mood == nil,
                                                         moving: false, bloom: flowered)
                                           .environment(\.slimeMood, mood))
                                   },
                                   portraitKey: "\(shown.traits.count)-\(dozing)-\(flowered)"))
            // 換習慣就是換一隻，不要從上一隻變過去
            .id(p.id)
            .transition(.identity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(p.name)，\(p.look.stage.label)")
            .accessibilityHint("點兩下看牠長到哪了")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { openCard() }
            .accessibilityActions {
                if canPull { Button("讓牠出去玩") { sendQuietly(p) } }
            }
            .padding(.top, max(0, figureTop(kind, size: size, sky: sky)))
    }

    private func openCard() {
        showCard = true
    }

    /// 卡上的「看家譜」：先收卡，再推進家譜
    private func openFamily() {
        showCard = false
        store.route = [.slimeFamily]
    }

    /// 嘴在這一塊的哪裡
    private func mouth(_ look: SlimeLook, size: CGSize, sky: CGFloat, width: CGFloat) -> CGPoint {
        let m = SlimeView.mouth(look, width: size.width)
        return CGPoint(x: (width - size.width) / 2 + m.x,
                       y: max(0, figureTop(look.kind, size: size, sky: sky)) + m.y)
    }

    // MARK: 牠講的話、學會的卡、你不在的時候

    /// 現在要不要出泡泡、寫哪一句：今天餵了、後面那幾樣都演完了才出。蛋、畢業的那隻沒有
    private func shownLine(_ p: SlimeProfile) -> String? {
        guard trip == nil, doneToday, !staging, !chewing, !naming, !cardShot else { return nil }
        guard p.look.stage != .egg, p.look.stage != .graduate else { return nil }
        return store.state.slimeLine(p.id, today: t)
    }

    /// 昨天又去了同一個地方：還沒餵之前先講這一句
    private func homeLine(_ p: SlimeProfile) -> String? {
        guard preview == nil, trip == nil, log == nil, !onLetGo, p.look.stage != .graduate else { return nil }
        if store.state.rodeHome(p.id, today: t) { return "氣球剛好順路。" }
        if store.state.balloonCame(today: t, outside: store.homeView) { return "氣球來了。" }
        return store.state.homecomingLine(p.id, today: t)
    }

    /// 學會的卡開著的話是哪個動作。截圖可以固定開著
    private func shownCard(_ p: SlimeProfile) -> SlimeMove? {
        if preview == .learned, doneToday { return SlimeRule.learned(at: p.nodes) }
        return learned
    }

    /// 長出東西的卡開著的話是哪一樣。截圖可以固定開著
    private func shownSprout(_ p: SlimeProfile) -> SlimeTrait? {
        if preview == .sprouted, doneToday { return store.state.slimeSprout(p.id, today: t) }
        return sprout
    }

    /// 你不在的時候留下什麼：今天還沒動過（沒餵、沒跳過、不在放手）才有。截圖可以指定哪一種
    private func shownTrace(_ p: SlimeProfile) -> SlimeTrace? {
        guard trip == nil, log == nil, !onLetGo, p.look.stage != .egg, p.look.stage != .graduate else { return nil }
        if case .trace(let fixed)? = preview { return fixed }
        return store.state.slimeTrace(p.id, today: t)
    }

    /// 牠的位子左上角在這一塊的哪裡
    private func figureOrigin(_ look: SlimeLook, size: CGSize, sky: CGFloat, width: CGFloat) -> CGPoint {
        CGPoint(x: (width - size.width) / 2, y: max(0, figureTop(look.kind, size: size, sky: sky)))
    }

    /// 畫在牠後面的：書在牠左邊（擋在蠟燭前面）、石頭在牠右邊，都放在窗台上。泥和葉子在牠身上，另外畫
    @ViewBuilder
    private func groundTrace(_ trace: SlimeTrace, look: SlimeLook, size: CGSize, sky: CGFloat, width: CGFloat) -> some View {
        // 牠實際畫多寬的一半
        let half: CGFloat = size.width * SlimeView.bodyScale(look.stage) / 2
        if trace == .hole {
            // hole 是舊名字：搬到窗台之後挖不了洞，改成牠搬來的兩本書
            let hole: CGSize = SlimeTraceMark.holeSize
            let x: CGFloat = max(Sz.screenMargin + hole.width / 2, width / 2 - half - Sp.s2 - hole.width / 2)
            SlimeTraceMark(trace: trace)
                .frame(width: hole.width, height: hole.height)
                .position(x: x, y: sky + TodayStage.foot - hole.height / 2)
        } else if trace == .pebble {
            let pebble: CGSize = SlimeTraceMark.pebbleSize
            let x: CGFloat = min(width - Sz.screenMargin - pebble.width / 2, width / 2 + half + Sp.s2 + pebble.width / 2)
            // 放在窗台前緣，玻璃罐的前面
            SlimeTraceMark(trace: trace)
                .frame(width: pebble.width, height: pebble.height)
                .position(x: x, y: sky + TodayStage.foot + Sp.s2 - pebble.height / 2)
        }
    }

    /// 畫在牠身上的：兩塊泥、頭上一片葉子
    @ViewBuilder
    private func bodyTrace(_ trace: SlimeTrace, look: SlimeLook, size: CGSize, sky: CGFloat, width: CGFloat) -> some View {
        let origin: CGPoint = figureOrigin(look, size: size, sky: sky, width: width)
        let scale: CGFloat = SlimeView.bodyScale(look.stage)
        if trace == .mud {
            let deep: Color = Theme.garden(scheme).soilDeep // domy-garden: 牠身上沾的土是插畫
            ZStack(alignment: .topLeading) {
                ForEach(0..<TodayStage.mud.count, id: \.self) { i in
                    let blob = TodayStage.mud[i]
                    let at: CGPoint = SlimeView.spot(blob.at, look: look, width: size.width)
                    Ellipse()
                        .fill(deep.opacity(0.8))
                        .frame(width: blob.size.width * size.width * scale, height: blob.size.height * size.width * scale)
                        .position(x: origin.x + at.x, y: origin.y + at.y)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else if trace == .leaf {
            let head: CGPoint = SlimeView.spot(SlimeShape.of(look.kind).head, look: look, width: size.width)
            let wide: CGFloat = size.width * scale * TodayStage.leafWide
            let tall: CGFloat = wide * SlimeTraceMark.leafRatio
            SlimeTraceMark(trace: trace)
                .frame(width: wide, height: tall)
                .rotationEffect(Angle.degrees(-10))
                .position(x: origin.x + head.x, y: origin.y + head.y - tall * 0.3)
        }
    }

    // MARK: 長按排

    /// 木櫃上同一個位置換樣子：放手中、今天跳過、還沒做（長按鈕）、瞄準中（教怎麼彈）、做完了。
    /// 做完之後要出去玩是點窗戶，這一排沒有按鈕
    @ViewBuilder
    private func counter(_ slime: SlimeProfile?) -> some View {
        if onLetGo {
            StagePill(text: "放手中", icon: "hourglass")
        } else if let log, log.t == .leave {
            let reason: String = log.reason ?? ""
            StagePill(text: reason.isEmpty ? "今天跳過" : "跳過・\(reason)")
                .accessibilityLabel(reason.isEmpty ? "今天跳過" : "今天跳過，\(reason)")
        } else if !doneToday {
            let shape: SlimeShape? = slime.map { SlimeShape.of($0.look.kind) }
            // 蛋的殼色就是牠孵出來的顏色，同一個欄位
            HoldButton(title: trip == nil ? "按住，今天做了" : "按住，做個便當",
                       jelly: shape?.shell ?? Theme.accent, lite: shape?.lite ?? Theme.soft,
                       hint: store.state.longAbsence(today: t) ? "從今天再開始" : "做完最小一步，按住一下",
                       onDrop: { dropFrame = $0 }) { feed() }
        } else if aimingNow {
            aimRow
        } else {
            donePill
        }
    }

    /// 窗開著的時候木櫃上那一句（cream 字，不能按）：教怎麼彈
    private var aimRow: some View {
        let text: String = aimText
        return HStack(spacing: Sp.s2) {
            if text.hasPrefix("往下拉") {
                Image(systemName: "chevron.down")
                    .font(Ty.headline.font.weight(.bold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .domyType(Ty.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(Theme.cream)
        .frame(maxWidth: .infinity)
        .frame(height: Theme.mainButton)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .combine)
    }

    /// 做完了的狀態膠囊。出遠門那幾天順便講便當的事；回來的那一節讀屏多講一句
    private var donePill: some View {
        let text: String = doneText
        return DonePill(text)
            .accessibilityLabel(doneToday && store.state.isReturn(t) ? "接回來了，\(text)" : text)
    }

    /// 今天這一顆是健康 App 記的（走路或睡覺達標）
    private var fedByHealth: Bool {
        guard let id = store.state.habit?.id else { return false }
        return store.state.healthFed(id, on: t)
    }

    private var doneText: String {
        guard let trip else { return fedByHealth ? "牠自己吃了" : "今天做了" }
        if trip.start == t { return "牠出發了" }
        return picking ? "今天做了" : "便當寄出去了"
    }

    /// 瞄準中木櫃上那句：教怎麼彈。選了氣球就講要去哪；第一次看到氣球教一下它可以點
    private var aimText: String {
        if let going { return "往下拉，去\(FarStories.title(going))" }
        if store.state.trips.isEmpty, !store.tripPlaces.isEmpty { return "點氣球，選個地方" }
        return "往下拉，放手"
    }

    /// 點了窗（窗可以開的時候）：窗戶打開、進瞄準。讀屏開著拉不了彈弓，直接讓牠出去
    private func startAiming(_ p: SlimeProfile) {
        guard !store.screenReaderOn() else {
            sendQuietly(p)
            return
        }
        Haptic.select()
        withAnimation(Feel.transition) { aiming = true }
    }

    /// 窗開著的時候再點一下窗：關上，回一般狀態，選好的氣球也放掉
    private func stopAiming() {
        Haptic.select()
        pull = nil
        destination = nil
        withAnimation(Feel.transition) { aiming = false }
    }

    // MARK: 在窗外玩一下就回來

    private struct PlayWatch: Equatable {
        var habit: String?
        var day: DayKey
        var went: Bool
        var flying: Bool
        var active: Bool
    }

    /// 牠在窗外玩：睡到該回來的那一刻，讓畫面重看一次（away 變回 nil，牠就回窗台、窗戶關上）。
    /// app 在背景時不等，回前景這個會重跑，畫面也會照現在的時間重算
    private func waitHome() async {
        while !Task.isCancelled {
            guard scenePhase == .active, let id: String = slime?.id,
                  let left: Double = store.state.playLeft(id, today: t, now: store.now()) else { return }
            try? await Task.sleep(for: .seconds(left + 0.1))
            guard !Task.isCancelled else { return }
            withAnimation(Feel.transition) { homeTick &+= 1 }
        }
    }

    // MARK: 彈出窗外

    /// 截圖用：停在拉著的時候
    private var previewPull: FlingPull? {
        if case .pull(let dx, let dy)? = preview { return FlingPull(dx: dx, dy: dy) }
        return nil
    }

    private func guests(_ slime: SlimeProfile?, _ away: HomeSpot?) -> [HomeGuest] {
        guard let slime, let away else { return [] }
        return [HomeGuest(look: slime.look, spot: away)]
    }

    /// 牠的腳在窗景圖的哪裡（圖高的倍數，會大於 1）
    private func footLine(_ sky: CGFloat, _ place: HomeWindow) -> Double {
        Double((sky + TodayStage.foot - place.picture.minY) / place.picture.height)
    }

    /// 在外面的那隻：點了一樣彈那張卡
    private func awayDoor(_ p: SlimeProfile, _ spot: HomeSpot, place: HomeWindow) -> some View {
        let wide: CGFloat = max(Sz.touch, CGFloat(spot.size) * place.picture.width)
        let foot: CGPoint = place.point(spot.x, spot.y)
        return Button { openCard() } label: {
            Color.clear
                .frame(width: wide, height: wide)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(p.name)，今天在\(spot.name)")
        .accessibilityHint("點兩下看牠長到哪了")
        .position(x: foot.x, y: foot.y - wide * 0.4)
    }

    /// 手指在拉：會飛了、拉滿了各震一下。拉著的時候自動問的卡先等
    private func pulled(_ drag: CGSize?) {
        let next: FlingPull? = drag.map { FlingPull(dx: Double($0.width), dy: Double($0.height)) }
        let before: FlingPull? = pull
        pull = next
        guard let next else {
            if flight == nil { busy = false }
            return
        }
        busy = true
        if next.armed, before?.armed != true { Haptic.pullTick(full: false) }
        if next.down, next.length >= FlingPull.full, (before?.length ?? 0) < FlingPull.full { Haptic.pullTick(full: true) }
    }

    /// 放手。拉得不夠就回 false，當成捏一捏。落在哪放手那一刻就定了，先記起來再演
    private func fling(_ drag: CGSize, _ p: SlimeProfile, size: CGSize, sky: CGFloat, place: HomeWindow?) -> Bool {
        let aim = FlingPull(dx: Double(drag.width), dy: Double(drag.height))
        guard aim.armed, aimingNow, let place else { return false }
        let home = Double(size.width * SlimeView.bodyScale(p.look.stage) / place.picture.width)
        guard let path = FlingPath(aim, from: footLine(sky, place), home: home,
                                   spots: HomeSpot.of(store.homeView), bell: place.bellSpot) else { return false }
        pull = nil
        let far: HomeView? = going
        if !reduceMotion {
            busy = true
            boarding = far != nil
            flight = SlimeFlight(path: path, start: Date())
        }
        depart(p.id, spot: path.spot, far: far)
        Haptic.fling(aim.force)
        SoundPlayer.shared.boing()
        guard !reduceMotion else {
            busy = false
            if store.screenReaderOn() { announce(p, path.spot, far: far) }
            return true
        }
        flightTask?.cancel()
        flightTask = Task { @MainActor in
            var clock = 0.0
            for event in path.events {
                try? await Task.sleep(for: .seconds(max(0, event.time - clock)))
                guard !Task.isCancelled else { return }
                clock = max(clock, event.time)
                switch event.bump {
                case .wall:
                    Haptic.bump(0.3)
                    SoundPlayer.shared.plop()
                case .bell:
                    bellHit = Date()
                    Haptic.bump(0.5)
                    SoundPlayer.shared.chime()
                case .land(let power):
                    Haptic.bump(power)
                    SoundPlayer.shared.plop()
                }
            }
            if far != nil {
                // 不管掉在哪，氣球都會過來接
                boarding = false
                ride = SlimeRide(spot: path.spot, start: Date())
                flight = nil
                try? await Task.sleep(for: .seconds(SlimeRide.seconds))
                guard !Task.isCancelled else { return }
                ride = nil
            }
            flight = nil
            busy = false
            if store.screenReaderOn() { announce(p, path.spot, far: far) }
        }
        return true
    }

    /// 讀屏的「讓牠出去玩」：挑一個還沒去過的，不用瞄
    private func sendQuietly(_ p: SlimeProfile) {
        guard ready else { return }
        let spots: [HomeSpot] = HomeSpot.of(store.homeView)
        let gone: Set<String> = Set(store.state.outings.map(\.spot))
        guard let spot = spots.first(where: { !gone.contains($0.id) }) ?? spots.randomElement() else { return }
        let far: HomeView? = going
        depart(p.id, spot: spot, far: far)
        announce(p, spot, far: far)
    }

    /// 選了氣球就是出遠門，沒選就是去窗外
    private func depart(_ id: String, spot: HomeSpot, far: HomeView?) {
        if let far { store.startTrip(id, to: far) } else { store.sendOut(id, to: spot) }
        destination = nil
        aiming = false
    }

    private func announce(_ p: SlimeProfile, _ spot: HomeSpot, far: HomeView?) {
        let text: String = far.map { "\(p.name)坐上氣球，去\(FarStories.title($0))了" } ?? "\(p.name)今天在\(spot.name)"
        UIAccessibility.post(notification: .announcement, argument: text)
    }

    // MARK: 出遠門

    /// 出門時的牌子、挑便當那一排、點氣球的地方、坐氣球飛走（撿到的東西 2026-12-25 搬到架子牆了）
    @ViewBuilder
    private func tripLayer(_ p: SlimeProfile?, _ trip: Trip?, size: CGSize?, sky: CGFloat, width: CGFloat,
                           place: HomeWindow?, parked: Bool) -> some View {
        if let p, let far = trip?.view {
            above(sky + Sp.s2, own: Sz.touch) {
                Button { openCard() } label: { AwaySign(place: far) }
                    .buttonStyle(DomyPressStyle())
                    .accessibilityLabel("\(p.name)在\(FarStories.title(far))")
                    .accessibilityHint("點兩下看牠長到哪了")
            }
        }
        if let place, parked { balloonDoor(place) }
        if let p, let ride, let size, let place {
            SlimeRideView(ride: ride, look: p.look, size: size, place: place,
                          from: place.balloon(store.homeView, open: true))
        }
        if let p, trip != nil, picking, !staging, !chewing {
            above(sky - Sz.touch, own: LunchPicker.height) {
                LunchPicker(items: store.state.lunchChoices(today: t)) { pack($0, p.id) }
            }
            .transition(.scale(scale: 0.9, anchor: .bottom).combined(with: .opacity))
        }
    }

    /// 瞄準中才能點；其他時候只給讀屏念，不擋手指
    @ViewBuilder
    private func balloonDoor(_ place: HomeWindow) -> some View {
        let at: CGRect = place.balloon(store.homeView, open: opened)
        if aimingNow && opened {
            Button {
                busy = true
                choosing = true
            } label: {
                Color.clear
                    .frame(width: max(Sz.touch, at.width), height: max(Sz.touch, at.height))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("熱氣球")
            .accessibilityHint("點兩下選牠要去哪")
            .position(x: at.midX, y: at.midY)
        } else {
            Color.clear
                .frame(width: at.width, height: at.height)
                .accessibilityElement()
                .accessibilityLabel("窗外停著一顆熱氣球")
                .position(x: at.midX, y: at.midY)
                .allowsHitTesting(false)
        }
    }

    private func choose(_ place: HomeView?) {
        Haptic.select()
        destination = place
        choosing = false
    }

    private func pack(_ item: Keepsake?, _ id: String) {
        Haptic.select()
        SoundPlayer.shared.plop()
        withAnimation(Feel.transition) { store.packLunch(id, item) }
        store.readyToAsk()
        if store.screenReaderOn() {
            UIAccessibility.post(notification: .announcement, argument: "便當寄出去了")
        }
    }

    private struct PostcardMoment: Equatable {
        var habit: String?
        var day: DayKey
        var watched: Bool
    }

    /// 打開今天頁、停一下再給。上面有別的東西（新功能頁、記到一半、正在瞄準）就留到下次
    private func showPostcard() async {
        guard watched, postcard == nil, farCard == nil, let id = slime?.id,
              store.state.newFarCard(id, today: t) != nil || store.state.newPostcard(id, today: t) != nil else { return }
        try? await Task.sleep(for: .seconds(0.5))
        guard !Task.isCancelled, watched, !feeding, !staging, !showCard, !naming, !choosing, !aiming,
              UpdateNoticeSetup.notice.whatsNew == nil else { return }
        // 遠門寄回來的先給；窗外那張留到下次打開
        if let far = store.state.newFarCard(id, today: t) {
            store.postcardOpen = true
            farCard = far
            store.markFarCardSeen(far)
            return
        }
        guard let card = store.state.newPostcard(id, today: t) else { return }
        store.postcardOpen = true
        postcard = card
        store.markPostcardSeen(id)
    }

    /// 明信片收掉了：今天已經記好的話，原本要自動問的接著問
    private func postcardClosed() {
        store.postcardOpen = false
        if doneToday { store.readyToAsk() }
    }

    // MARK: 按滿那一刻

    /// 按滿那一刻：烤好剝開的地瓜從長按鈕飛向牠嘴邊，一邊飛一邊縮小，到了就不見（平常是透明的，不擋手指）；
    /// 按鈕上那一顆原本的位置炸開一下（HoldFX，按鈕那時已經換成「今天做了」，所以畫在這裡）
    @ViewBuilder
    private func feast(_ p: SlimeProfile, size: CGSize, sky: CGFloat, width: CGFloat, origin: CGPoint) -> some View {
        let shape: SlimeShape = SlimeShape.of(p.look.kind)
        // 量不到地瓜在哪就從按鈕左半邊出發
        let rough = CGPoint(x: width / 2 - HomeSize.holdWidth / 4, y: room.holdRow.midY - room.windowTop)
        let drop: CGPoint = dropFrame.map { CGPoint(x: $0.midX - origin.x, y: $0.midY - origin.y) } ?? rough
        let to: CGPoint = trip == nil ? mouth(p.look, size: size, sky: sky, width: width)
            : CGPoint(x: width / 2, y: sky - Sp.s3)
        FeedPotato(open: true)
            .scaleEffect(1.7 - 0.9 * bite)
            .position(x: drop.x + (to.x - drop.x) * bite, y: drop.y + (to.y - drop.y) * bite)
            .opacity(feeding ? 1 : 0)
            .allowsHitTesting(false)
        if let burstAt {
            TimelineView(.animation) { timeline in
                HoldFXCanvas(layer: .burst, p: 1, clock: 0, tb: max(0, timeline.date.timeIntervalSince(burstAt)),
                             reduceMotion: reduceMotion, jelly: shape.shell, lite: shape.lite)
                    .scaleEffect(HoldButton.fxScale)
                    .position(x: drop.x, y: drop.y)
            }
            .allowsHitTesting(false)
        }
    }

    /// 炸開：記下起點，收完把時間清掉
    private func startBurst() {
        burstTask?.cancel()
        burstAt = Date()
        burstTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(HoldFX.burstDuration + 0.05))
            guard !Task.isCancelled else { return }
            burstAt = nil
        }
    }

    /// 記一節。真的記成了才演：地瓜飛到牠嘴邊 → 牠壓扁再彈回 → 閉眼。
    /// 減少動態時不飛不彈，牠直接閉眼。震動和聲音在 onRecord 裡，這裡不多加
    private func feed() {
        let before = doneToday
        let bare: [SlimeTrait]? = slime?.look.traits
        // 牠不在家：這次是便當，不問名字也不出學會的卡
        let out: Bool = trip != nil
        onRecord()
        guard !before, doneToday, let fed: SlimeProfile = slime else { return }
        feedTask?.cancel()
        showTask?.cancel()
        // 這一次之後要接什麼：第一次孵出來問名字、剛好學會動作出卡
        let ask: Bool = !out && store.state.slimeShouldAskName(fed.id, today: t)
        let move: SlimeMove? = out ? nil : SlimeRule.learned(at: fed.nodes)
        // 同一次又學動作又長東西：只出學會的卡，身上照樣長
        let bud: SlimeTrait? = out || move != nil ? nil : store.state.slimeSprout(fed.id, today: t)
        // 剛好拿到穿戴：前面的卡收了再出一張
        let wear: Bool = !out && store.state.newWear(fed.id, today: t) != nil
        staging = true
        busy = ask || move != nil || bud != nil || wear || picking
        startBurst()
        guard !reduceMotion else {
            afterMeal(ask: ask, move: move)
            return
        }
        oldTraits = bare
        chewing = true
        squashed = false
        bite = 0
        feeding = true
        withAnimation(Feel.change) { bite = 1 }
        feedTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(TodayStage.flySeconds))
            guard !Task.isCancelled else { return }
            feeding = false
            bite = 0
            chewing = false
            withAnimation(Feel.press) { squashed = true }
            try? await Task.sleep(for: .seconds(TodayStage.squashSeconds))
            guard !Task.isCancelled else { return }
            withAnimation(Feel.open) { squashed = false }
            try? await Task.sleep(for: .seconds(TodayStage.restSeconds))
            guard !Task.isCancelled else { return }
            afterMeal(ask: ask, move: move)
        }
    }

    // MARK: 吃完之後：取名字 → 學會的卡 → 泡泡

    /// 吃的動畫播完了。要問名字就先問（卡收了才接後面的），不然直接接學會的卡
    private func afterMeal(ask: Bool, move: SlimeMove?) {
        guard doneToday else { return }
        if ask {
            waitingMove = move
            naming = true
        } else {
            showLearn(move)
        }
    }

    /// 取名字的卡收了（按了哪一顆、往下拉掉都算）：記成問過，等它收完再接後面的
    private func named() {
        if let id: String = slime?.id { store.markSlimeAsked(id) }
        let move: SlimeMove? = waitingMove
        waitingMove = nil
        showTask?.cancel()
        showTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(TodayStage.sheetSeconds))
            guard !Task.isCancelled else { return }
            showLearn(move)
        }
    }

    /// 這一顆剛好學會動作：牠做一次、上面出卡，三秒自己收。沒學會就直接出泡泡。
    /// 減少動態時 SlimeMoveFX 自己不做動作，只留卡；讀屏開著時卡不自己收，念完自己點掉
    private func showLearn(_ move: SlimeMove?) {
        guard let move, doneToday, let p: SlimeProfile = slime else {
            showSprout()
            return
        }
        actMove = move
        actPlays += 1
        withAnimation(Feel.open) { learned = move }
        showTask?.cancel()
        guard !store.screenReaderOn() else {
            UIAccessibility.post(notification: .announcement,
                                 argument: SlimeLearnCard.spoken(name: p.name, move: move, nodes: p.nodes))
            return
        }
        showTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(TodayStage.learnSeconds))
            guard !Task.isCancelled else { return }
            closeLearn()
        }
    }

    /// 學會的卡收掉（三秒到了，或點了它），接著出泡泡
    private func closeLearn() {
        showTask?.cancel()
        showTask = nil
        withAnimation(Feel.transition) { learned = nil }
        showWear()
    }

    /// 這一次剛好長出東西：上面出一張卡，三秒自己收，點了也收。沒長就直接出泡泡
    private func showSprout() {
        guard doneToday, trip == nil, let p: SlimeProfile = slime,
              let bud: SlimeTrait = store.state.slimeSprout(p.id, today: t) else {
            showWear()
            return
        }
        withAnimation(Feel.open) { sprout = bud }
        showTask?.cancel()
        guard !store.screenReaderOn() else {
            UIAccessibility.post(notification: .announcement,
                                 argument: SlimeSproutCard.spoken(name: p.name, trait: bud, nodes: p.nodes))
            return
        }
        showTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(TodayStage.learnSeconds))
            guard !Task.isCancelled else { return }
            closeSprout()
        }
    }

    /// 長出東西的卡收掉，接著出泡泡
    private func closeSprout() {
        showTask?.cancel()
        showTask = nil
        withAnimation(Feel.transition) { sprout = nil }
        showWear()
    }

    /// 這一次剛好拿到穿戴（做到第 7、21、45 天）：前面的卡收了之後再出一張，三秒自己收，點了也收。沒拿到就直接出泡泡
    private func showWear() {
        guard doneToday, trip == nil, let p: SlimeProfile = slime,
              let item: OutfitItem = store.state.newWear(p.id, today: t) else {
            finish()
            return
        }
        withAnimation(Feel.open) { wearGift = item }
        showTask?.cancel()
        guard !store.screenReaderOn() else {
            UIAccessibility.post(notification: .announcement,
                                 argument: SlimeWearCard.spoken(item: item, nodes: p.nodes))
            return
        }
        showTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(TodayStage.learnSeconds))
            guard !Task.isCancelled else { return }
            closeWear()
        }
    }

    /// 拿到穿戴的卡收掉，接著出泡泡
    private func closeWear() {
        showTask?.cancel()
        showTask = nil
        withAnimation(Feel.transition) { wearGift = nil }
        finish()
    }

    /// 都演完了：泡泡可以出來，外面自動問的卡也可以問了
    private func finish() {
        withAnimation(Feel.open) { staging = false }
        busy = picking
    }

    /// 演到一半被打斷（換習慣）：全部放回原樣
    private func settle() {
        feedTask?.cancel()
        feedTask = nil
        feeding = false
        bite = 0
        chewing = false
        squashed = false
        burstTask?.cancel()
        burstTask = nil
        burstAt = nil
        aiming = false
        showTask?.cancel()
        showTask = nil
        staging = false
        learned = nil
        sprout = nil
        wearGift = nil
        oldTraits = nil
        waitingMove = nil
        flightTask?.cancel()
        flightTask = nil
        flight = nil
        boarding = false
        ride = nil
        destination = nil
        pull = nil
        busy = picking
    }
}

/// 木櫃上不能按的狀態（放手中、今天跳過）：跟 DonePill 同一種 cream 細框、同樣高 60，前面不放勾。
/// HomeKit 的 DonePill 一定帶勾，這兩種狀態放勾會看錯，所以這裡另外一個
private struct StagePill: View {
    var text: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: Sp.s2) {
            if let icon {
                Image(systemName: icon)
                    .font(Ty.headline.font.weight(.bold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .domyType(Ty.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(Theme.cream)
        .padding(.horizontal, Sp.s4)
        .frame(maxWidth: .infinity)
        .frame(height: Theme.mainButton)
        .overlay(Capsule().strokeBorder(Theme.cream.opacity(0.6), lineWidth: Sz.hairline * 1.5))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .combine)
    }
}

/// 出遠門的兩張表單。另外包一層，TodayStage.body 才不會太長編不動
private struct TripSheets: ViewModifier {
    @Binding var farCard: FarCard?
    @Binding var choosing: Bool
    var chosen: HomeView?
    var onPick: (HomeView?) -> Void
    var onClosed: () -> Void
    var onChosen: () -> Void
    @Environment(Store.self) private var store

    func body(content: Content) -> some View {
        content
            .sheet(item: $farCard, onDismiss: { onClosed() }) { card in
                FarCardSheet(card: card, gift: store.state.giftWith(card, today: store.today), onKeep: { farCard = nil })
            }
            .sheet(isPresented: $choosing, onDismiss: { onChosen() }) {
                BalloonSheet(places: store.tripPlaces, chosen: chosen, onPick: onPick)
            }
    }
}
