import SwiftUI
import UIKit

/// 今天頁的下半（docs/史萊姆為主-第一批規格.md，畫布「A 按住下面的地瓜」）。
/// 史萊姆站在土面上當主角；土裡由上到下是一排長大的格子、餵牠的地瓜圓盤、一行字。藤、根、捲鬚都不畫了。
/// 每一塊的位置都從這裡的固定高度算，所以按滿那一刻知道小地瓜要從哪裡飛到牠嘴邊。
/// 沒餵的日子牠照樣站著，畫面上沒有任何催促。
///
/// 2026-12-22「不無聊五樣」（docs/史萊姆-不無聊五樣-規格.md）：牠頭上會多三樣東西，一次只出一樣——
/// 還沒餵時「你不在的時候」那一行和土上的小東西；餵到學會動作的那一顆出一張卡；餵完牠講一句的泡泡。
/// 餵完的順序：吃 → 取名字的卡（第一顆）→ 學會的卡 → 泡泡。頭上放不下就先縮牠。
struct TodayStage: View {
    /// 看著今天頁牠才動（別頁、上面蓋著表單、推進子頁都停）
    var watched: Bool
    /// 餵完還在演（取名字的卡、學會的卡）：外面自動問的卡先等（TodayView）
    @Binding var busy: Bool
    /// 按滿：記一節（TodayView.recordNode，震動和聲音都在那裡）
    var onRecord: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 截圖用：固定畫某一種痕跡，或停在剛學會那一刻
    @Environment(\.slimeFunPreview) private var preview

    /// 按滿之後飛向牠的那顆小地瓜在不在、飛到哪（0 在圓盤、1 在嘴邊）
    @State private var feeding = false
    @State private var bite: CGFloat = 0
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
    /// 牠正在做的那個動作、做了幾次（SlimeMoveFX 看到次數變了就做一次）
    @State private var actMove: SlimeMove? = nil
    @State private var actPlays: Int = 0
    /// 取名字的卡收了之後要接著出的那張學會的卡
    @State private var waitingMove: SlimeMove? = nil
    @State private var showTask: Task<Void, Never>? = nil

    /// 史萊姆最寬多少（照畫布）；土面以上最少、最多留多高。畫面矮的時候先縮牠
    private static let slimeWidth: CGFloat = 240 // domy-ignore: 插畫尺寸
    private static let skyMin: CGFloat = 96 // domy-ignore: 插畫畫布高度
    /// 2026-12-22 從 200 加到 264：畫面夠高的時候多留一截給牠頭上的泡泡，牠就不用縮
    private static let skyMax: CGFloat = 264 // domy-ignore: 插畫畫布高度
    /// 腳底踩進土面多少
    private static let foot: CGFloat = 10 // domy-ignore: 插畫位置
    /// 上面那條淺土多厚
    private static let strip: CGFloat = 36 // domy-ignore: 插畫尺寸
    /// 格子的圓點多大、隔多開；排不下就一起縮
    private static let dot: CGFloat = 9 // domy-ignore: 插畫尺寸
    private static let dotGap: CGFloat = 6 // domy-ignore: 插畫尺寸
    /// 學會動作的那一顆畫大一點；還沒亮的大點外面多一圈（畫板 Fun-Learn）
    private static let bigDot: CGFloat = 13 // domy-ignore: 插畫尺寸
    private static let dotRing: CGFloat = 2 // domy-ignore: 插畫尺寸
    /// 圓盤下面那行字佔多高
    private static let captionHeight: CGFloat = Ty.headline.lineHeight
    /// 土面到圓盤頂：淺土、留白、格子、留白
    private static var dishTop: CGFloat { strip + Sp.s5 + dot + Sp.s5 }
    /// 小地瓜飛多久、牠壓扁多久才彈回來。整段不到 0.8 秒
    private static let flySeconds: Double = 0.3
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

    /// 土面以下固定多高：淺土、格子、圓盤、字、讓給頁點的那一截
    private var below: CGFloat {
        TodayStage.dishTop + FeedDish.size + Sp.s3 + TodayStage.captionHeight + Sp.s5 + bottomInset
    }

    var body: some View {
        let below: CGFloat = self.below
        let slime: SlimeProfile? = self.slime
        // 牠頭上的三樣，一次只有一樣：學會的卡、泡泡、你不在的時候那一行
        let card: SlimeMove? = slime.flatMap { shownCard($0) }
        let line: String? = card == nil ? slime.flatMap { shownLine($0) } : nil
        let trace: SlimeTrace? = slime.flatMap { shownTrace($0) }
        let room: CGFloat = headRoom(card: card, line: line, trace: trace)
        GeometryReader { geo in
            let width: CGFloat = geo.size.width
            // 土面離這一塊的頂多高
            let sky: CGFloat = max(0, geo.size.height - below)
            let over: CGFloat = slime.map { self.crown($0.look, leaf: trace == .leaf) } ?? 0
            let size: CGSize? = slime.map { slimeSize($0.look, sky: sky, width: width, room: room, crown: over) }
            ZStack(alignment: .top) {
                ground(top: sky)
                if let slime, let size, let trace {
                    groundTrace(trace, look: slime.look, size: size, sky: sky, width: width)
                        .transition(.opacity)
                }
                if let slime, let size {
                    figure(slime, size: size, sky: sky, card: card)
                }
                if let slime, let size, let trace {
                    bodyTrace(trace, look: slime.look, size: size, sky: sky, width: width)
                        .transition(.opacity)
                }
                controls(slime)
                    .padding(.top, sky + TodayStage.strip + Sp.s5)
                if let slime, let size {
                    morsel(from: CGPoint(x: width / 2, y: sky + TodayStage.dishTop + FeedDish.size / 2),
                           to: mouth(slime.look, size: size, sky: sky, width: width))
                    let top: CGFloat = headTop(slime.look, size: size, sky: sky, crown: over)
                    if let trace {
                        above(top - Sp.s3, own: SlimeTraceLine.height) { SlimeTraceLine(trace: trace) }
                            .transition(.opacity)
                    }
                    if let line {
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
                }
            }
            .frame(width: width, height: geo.size.height, alignment: .top)
            // 餵下去那一刻痕跡和那一行一起淡掉；頭上換東西時牠的大小也跟著順順地變
            .animation(Feel.transition, value: trace)
            .animation(Feel.transition, value: room)
        }
        .frame(minHeight: below + TodayStage.skyMin, maxHeight: below + TodayStage.skyMax)
        .layoutPriority(1)
        // 換習慣就是換一隻：飛到一半的收掉
        .onChange(of: slime?.id) { _, _ in settle() }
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

    // MARK: 土

    /// 上面一條淺土、下面深土，一路到畫面底
    private func ground(top: CGFloat) -> some View {
        let garden = Theme.garden(scheme) // domy-garden: 今天頁的土是插畫
        return VStack(spacing: 0) {
            Color.clear.frame(height: top)
            garden.soil.frame(height: TodayStage.strip) // domy-garden: 今天頁的土是插畫
            garden.soilDeep // domy-garden: 今天頁的土是插畫
        }
        .accessibilityHidden(true)
    }

    // MARK: 史萊姆

    /// 記好了就打盹；地瓜還在飛的那一下、學會的卡開著的時候先醒著
    private var asleep: Bool { doneToday && !chewing && learned == nil && preview != .learned }

    /// 今天是回來的那一節：頭上開一朵花
    private var back: Bool { doneToday && !chewing && store.state.isReturn(t) }

    /// 成體頭上有沒有配件（小芽、旗子、鉛筆）
    private func hasTop(_ look: SlimeLook) -> Bool {
        look.stage == .adult && look.traits.contains(where: { $0.gene == .place })
    }

    /// 牠頭頂上還有東西高出去多少（位子寬的倍數）：配件、頂著的葉子、回來那朵花
    private func crown(_ look: SlimeLook, leaf: Bool) -> CGFloat {
        if hasTop(look) { return SlimeView.headroom }
        let scale: CGFloat = SlimeView.bodyScale(look.stage)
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

    /// 牠畫多大：最寬 slimeWidth，土面以上放不下就照高縮。成體頭上有配件的多留一截給配件。
    /// room 是頭上要留給泡泡、卡的高度：放不下就縮牠，最多縮到一半（再小就讓卡蓋到牠）
    private func slimeSize(_ look: SlimeLook, sky: CGFloat, width: CGFloat, room: CGFloat, crown: CGFloat) -> CGSize {
        let kind = look.kind
        let shape: SlimeShape = SlimeShape.of(kind)
        let ratio = CGFloat(shape.ratio)
        let head: CGFloat = hasTop(look) ? 1 + SlimeView.headroom / ratio : 1
        // 整個位子放得進土面以上
        let whole: CGFloat = (sky + TodayStage.foot - Sp.s2) / head
        // 牠實際只畫位子的 scale 倍高：頭頂到這一塊的頂要有 room
        let drawn: CGFloat = CGFloat(shape.bottom) * SlimeView.bodyScale(look.stage) + crown / ratio
        let under: CGFloat = (sky + TodayStage.foot - room) / drawn
        let tall: CGFloat = max(Sz.touch, min(whole, max(whole / 2, under)))
        let wide: CGFloat = max(Sz.touch, min(TodayStage.slimeWidth, width - Sz.screenMargin * 2))
        let w = SlimeView.fitted(kind, width: wide, height: tall)
        return CGSize(width: w, height: SlimeView.height(kind, width: w))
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

    /// 點一下彈一張卡；按住再拖是捏一捏，放開牠做一個會的動作（SlimeSqueeze 分得開這兩個）
    private func figure(_ p: SlimeProfile, size: CGSize, sky: CGFloat, card: SlimeMove?) -> some View {
        let kind = p.look.kind
        let feet = UnitPoint(x: 0.5, y: CGFloat(SlimeShape.of(kind).bottom))
        // 截圖：停在剛學會的那個動作做到一半
        let frozen: Bool = preview == .learned && card != nil
        // 卡開著的時候牠先不動
        return SlimeView(look: p.look, width: size.width, asleep: asleep,
                         moving: watched && !showCard && !naming, bloom: back)
            // 剛學會的那一個先做一次
            .modifier(SlimeMoveFX(look: p.look, width: size.width, move: frozen ? card : actMove,
                                  play: actPlays, frozen: frozen))
            .scaleEffect(x: squashed ? 1.1 : 1, y: squashed ? 0.8 : 1, anchor: feet)
            .modifier(SlimeSqueeze(width: size.width, anchor: feet, onTap: { openCard() },
                                   look: p.look, moves: p.moves))
            // 換習慣就是換一隻，不要從上一隻變過去
            .id(p.id)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(p.name)，\(p.look.stage.label)")
            .accessibilityHint("點兩下看牠長到哪了")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { openCard() }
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
        guard doneToday, !staging, !chewing, !naming, preview != .learned else { return nil }
        guard p.look.stage != .egg, p.look.stage != .graduate else { return nil }
        return store.state.slimeLine(p.id, today: t)
    }

    /// 學會的卡開著的話是哪個動作。截圖可以固定開著
    private func shownCard(_ p: SlimeProfile) -> SlimeMove? {
        if preview == .learned, doneToday { return SlimeRule.learned(at: p.nodes) }
        return learned
    }

    /// 你不在的時候留下什麼：今天還沒動過（沒餵、沒跳過、不在放手）才有。截圖可以指定哪一種
    private func shownTrace(_ p: SlimeProfile) -> SlimeTrace? {
        guard log == nil, !onLetGo, p.look.stage != .egg, p.look.stage != .graduate else { return nil }
        if case .trace(let fixed)? = preview { return fixed }
        return store.state.slimeTrace(p.id, today: t)
    }

    /// 牠的位子左上角在這一塊的哪裡
    private func figureOrigin(_ look: SlimeLook, size: CGSize, sky: CGFloat, width: CGFloat) -> CGPoint {
        CGPoint(x: (width - size.width) / 2, y: max(0, figureTop(look.kind, size: size, sky: sky)))
    }

    /// 畫在牠後面的：洞在牠左邊、石頭在牠右邊，都落在土面上。泥和葉子在牠身上，另外畫
    @ViewBuilder
    private func groundTrace(_ trace: SlimeTrace, look: SlimeLook, size: CGSize, sky: CGFloat, width: CGFloat) -> some View {
        // 牠實際畫多寬的一半
        let half: CGFloat = size.width * SlimeView.bodyScale(look.stage) / 2
        if trace == .hole {
            let hole: CGSize = SlimeTraceMark.holeSize
            let x: CGFloat = max(Sz.screenMargin + hole.width / 2, width / 2 - half - Sp.s2 - hole.width / 2)
            SlimeTraceMark(trace: trace)
                .frame(width: hole.width, height: hole.height)
                .position(x: x, y: sky + hole.height / 2)
        } else if trace == .pebble {
            let pebble: CGSize = SlimeTraceMark.pebbleSize
            let x: CGFloat = min(width - Sz.screenMargin - pebble.width / 2, width / 2 + half + Sp.s2 + pebble.width / 2)
            // 石頭底下一點埋進土裡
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

    // MARK: 格子、圓盤、字

    private func controls(_ slime: SlimeProfile?) -> some View {
        VStack(spacing: 0) {
            growth(slime.flatMap { SlimeRule.growthDots(nodes: $0.nodes) },
                   big: Set(slime.map { SlimeRule.moveDots(nodes: $0.nodes) } ?? []))
                .frame(height: TodayStage.dot)
                .padding(.horizontal, Sz.screenMargin)
            dish
                .padding(.top, Sp.s5)
                .animation(Feel.transition, value: log?.t)
            Text(caption)
                .domyType(Ty.headline)
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                // 這行字的位子固定高，最大到 xxxLarge
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .frame(height: TodayStage.captionHeight)
                .padding(.horizontal, Sz.screenMargin)
                .padding(.top, Sp.s3)
                // 圓盤自己的讀屏說法已經講了
                .accessibilityHidden(true)
        }
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity)
    }

    /// 這個體型的格子：餵一次亮一格。排不下就把圓點和間距一起縮，不換行。蛋不畫格子，位子留著。
    /// big：學會動作的那幾格畫大一點，還沒亮的外面多一圈。大點會高出這一排的位子一點，上下的留白夠
    @ViewBuilder
    private func growth(_ dots: (filled: Int, total: Int)?, big: Set<Int>) -> some View {
        if let dots {
            GeometryReader { geo in
                let bigs: Int = big.filter { $0 < dots.total }.count
                let natural: CGFloat = CGFloat(dots.total - bigs) * TodayStage.dot + CGFloat(bigs) * TodayStage.bigDot
                    + CGFloat(max(0, dots.total - 1)) * TodayStage.dotGap
                let unit: CGFloat = natural > 0 ? min(1, geo.size.width / natural) : 1
                let side: CGFloat = TodayStage.dot * unit
                let bigSide: CGFloat = TodayStage.bigDot * unit
                let ring: CGFloat = TodayStage.dotRing * unit
                let dim = Theme.garden(scheme).ring.opacity(scheme == .dark ? 0.45 : 1) // domy-garden: 沒亮的格子是深土色
                let loose: Color = Theme.garden(scheme).looseSoil // domy-garden: 還沒亮的大點外面那一圈
                HStack(spacing: TodayStage.dotGap * unit) {
                    ForEach(0..<dots.total, id: \.self) { i in
                        let lit: Bool = i < dots.filled
                        let isBig: Bool = big.contains(i)
                        Circle()
                            .fill(lit ? Color.white : dim)
                            .frame(width: isBig ? bigSide : side, height: isBig ? bigSide : side)
                            .overlay {
                                if isBig && !lit {
                                    Circle()
                                        .strokeBorder(loose, lineWidth: ring)
                                        .padding(-ring)
                                }
                            }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .animation(Feel.change, value: dots.filled)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("長大 \(dots.filled)／\(dots.total)")
            .accessibilityAddTraits(.isImage)
        } else {
            Color.clear.accessibilityHidden(true)
        }
    }

    /// 同一個位置換樣子：放手中、今天跳過、能按（按滿就餵）、餵過了
    @ViewBuilder
    private var dish: some View {
        if onLetGo {
            FeedDish(food: .resting, sunk: true, icon: "hourglass")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("放手中")
        } else if let log, log.t == .leave {
            let reason: String = log.reason ?? ""
            FeedDish(food: .skipped, sunk: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(reason.isEmpty ? "今天跳過" : "今天跳過，\(reason)")
        } else {
            HoldButton(hint: store.state.longAbsence(today: t) ? "從今天這一顆再開始" : "做完最小一步，按住一下",
                       done: doneToday,
                       back: doneToday && store.state.isReturn(t)) { feed() }
        }
    }

    private var caption: String {
        if onLetGo { return "放手中" }
        guard let log else { return "按住餵牠" }
        if log.t == .leave {
            let reason: String = log.reason ?? ""
            return reason.isEmpty ? "跳過" : "跳過・\(reason)"
        }
        return "明天見"
    }

    // MARK: 按滿那一刻

    /// 飛向牠嘴邊的小地瓜：一邊飛一邊縮小，到了就不見。平常是透明的，不擋手指
    private func morsel(from: CGPoint, to: CGPoint) -> some View {
        PotatoFood(look: .baked, heat: 1)
            .frame(width: FeedDish.foodSize.width, height: FeedDish.foodSize.height)
            .scaleEffect(1 - 0.85 * bite)
            .position(x: from.x + (to.x - from.x) * bite, y: from.y + (to.y - from.y) * bite)
            .opacity(feeding ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// 記一節。真的記成了才演：地瓜飛到牠嘴邊 → 牠彈一下 → 閉眼。
    /// 減少動態時不飛不彈，地瓜直接不見、牠直接閉眼。震動和聲音在 onRecord 裡，這裡不多加
    private func feed() {
        let before = doneToday
        onRecord()
        guard !before, doneToday, let fed: SlimeProfile = slime else { return }
        feedTask?.cancel()
        showTask?.cancel()
        // 這一顆之後要接什麼：第一顆孵出來問名字、剛好學會動作出卡
        let ask: Bool = store.state.slimeShouldAskName(fed.id, today: t)
        let move: SlimeMove? = SlimeRule.learned(at: fed.nodes)
        staging = true
        busy = ask || move != nil
        guard !reduceMotion else {
            afterMeal(ask: ask, move: move)
            return
        }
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
            finish()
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
        finish()
    }

    /// 都演完了：泡泡可以出來，外面自動問的卡也可以問了
    private func finish() {
        withAnimation(Feel.open) { staging = false }
        busy = false
    }

    /// 演到一半被打斷（換習慣）：全部放回原樣
    private func settle() {
        feedTask?.cancel()
        feedTask = nil
        feeding = false
        bite = 0
        chewing = false
        squashed = false
        showTask?.cancel()
        showTask = nil
        staging = false
        learned = nil
        waitingMove = nil
        busy = false
    }
}
