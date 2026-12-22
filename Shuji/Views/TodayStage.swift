import SwiftUI

/// 今天頁的下半（docs/史萊姆為主-第一批規格.md，畫布「A 按住下面的地瓜」）。
/// 史萊姆站在土面上當主角；土裡由上到下是一排長大的格子、餵牠的地瓜圓盤、一行字。藤、根、捲鬚都不畫了。
/// 每一塊的位置都從這裡的固定高度算，所以按滿那一刻知道小地瓜要從哪裡飛到牠嘴邊。
/// 沒餵的日子牠照樣站著，畫面上沒有任何催促。
struct TodayStage: View {
    /// 看著今天頁牠才動（別頁、上面蓋著表單、推進子頁都停）
    var watched: Bool
    /// 按滿：記一節（TodayView.recordNode，震動和聲音都在那裡）
    var onRecord: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

    /// 史萊姆最寬多少（照畫布）；土面以上最少、最多留多高。畫面矮的時候先縮牠
    private static let slimeWidth: CGFloat = 240 // domy-ignore: 插畫尺寸
    private static let skyMin: CGFloat = 96 // domy-ignore: 插畫畫布高度
    private static let skyMax: CGFloat = 200 // domy-ignore: 插畫畫布高度
    /// 腳底踩進土面多少
    private static let foot: CGFloat = 10 // domy-ignore: 插畫位置
    /// 上面那條淺土多厚
    private static let strip: CGFloat = 36 // domy-ignore: 插畫尺寸
    /// 格子的圓點多大、隔多開；排不下就一起縮
    private static let dot: CGFloat = 9 // domy-ignore: 插畫尺寸
    private static let dotGap: CGFloat = 6 // domy-ignore: 插畫尺寸
    /// 圓盤下面那行字佔多高
    private static let captionHeight: CGFloat = Ty.headline.lineHeight
    /// 土面到圓盤頂：淺土、留白、格子、留白
    private static var dishTop: CGFloat { strip + Sp.s5 + dot + Sp.s5 }
    /// 小地瓜飛多久、牠壓扁多久才彈回來。整段不到 0.8 秒
    private static let flySeconds: Double = 0.3
    private static let squashSeconds: Double = 0.14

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
        GeometryReader { geo in
            let width: CGFloat = geo.size.width
            // 土面離這一塊的頂多高
            let sky: CGFloat = max(0, geo.size.height - below)
            let size: CGSize? = slime.map { slimeSize($0.look, sky: sky, width: width) }
            ZStack(alignment: .top) {
                ground(top: sky)
                if let slime, let size {
                    figure(slime, size: size, sky: sky)
                }
                controls(slime)
                    .padding(.top, sky + TodayStage.strip + Sp.s5)
                if let slime, let size {
                    morsel(from: CGPoint(x: width / 2, y: sky + TodayStage.dishTop + FeedDish.size / 2),
                           to: mouth(slime.look, size: size, sky: sky, width: width))
                }
            }
            .frame(width: width, height: geo.size.height, alignment: .top)
        }
        .frame(minHeight: below + TodayStage.skyMin, maxHeight: below + TodayStage.skyMax)
        .layoutPriority(1)
        // 換習慣就是換一隻：飛到一半的收掉
        .onChange(of: slime?.id) { _, _ in settle() }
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

    /// 記好了就打盹；地瓜還在飛的那一下先醒著
    private var asleep: Bool { doneToday && !chewing }

    /// 今天是回來的那一節：頭上開一朵花
    private var back: Bool { doneToday && !chewing && store.state.isReturn(t) }

    /// 牠畫多大：最寬 slimeWidth，土面以上放不下就照高縮。成體頭上有配件的多留一截給配件
    private func slimeSize(_ look: SlimeLook, sky: CGFloat, width: CGFloat) -> CGSize {
        let kind = look.kind
        let ratio = CGFloat(SlimeShape.of(kind).ratio)
        let hasTop: Bool = look.stage == .adult && look.traits.contains(where: { $0.gene == .place })
        let head: CGFloat = hasTop ? 1 + SlimeView.headroom / ratio : 1
        let tall: CGFloat = max(Sz.touch, (sky + TodayStage.foot - Sp.s2) / head)
        let wide: CGFloat = max(Sz.touch, min(TodayStage.slimeWidth, width - Sz.screenMargin * 2))
        let w = SlimeView.fitted(kind, width: wide, height: tall)
        return CGSize(width: w, height: SlimeView.height(kind, width: w))
    }

    /// 牠的位子頂端離這一塊的頂多高：身體下緣踩進土面 foot
    private func figureTop(_ kind: SlimeKind, size: CGSize, sky: CGFloat) -> CGFloat {
        sky + TodayStage.foot - size.height * CGFloat(SlimeShape.of(kind).bottom)
    }

    /// 點一下彈一張卡；按住再拖是捏一捏（SlimeSqueeze 分得開這兩個）
    private func figure(_ p: SlimeProfile, size: CGSize, sky: CGFloat) -> some View {
        let kind = p.look.kind
        let feet = UnitPoint(x: 0.5, y: CGFloat(SlimeShape.of(kind).bottom))
        // 卡開著的時候牠先不動
        return SlimeView(look: p.look, width: size.width, asleep: asleep, moving: watched && !showCard, bloom: back)
            .scaleEffect(x: squashed ? 1.1 : 1, y: squashed ? 0.8 : 1, anchor: feet)
            .modifier(SlimeSqueeze(width: size.width, anchor: feet, onTap: { openCard() }))
            // 換習慣就是換一隻，不要從上一隻變過去
            .id(p.id)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(SlimeView.label(p.look))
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

    // MARK: 格子、圓盤、字

    private func controls(_ slime: SlimeProfile?) -> some View {
        VStack(spacing: 0) {
            growth(slime.flatMap { SlimeRule.growthDots(nodes: $0.nodes) })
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

    /// 這個體型的格子：餵一次亮一格。排不下就把圓點和間距一起縮，不換行。蛋不畫格子，位子留著
    @ViewBuilder
    private func growth(_ dots: (filled: Int, total: Int)?) -> some View {
        if let dots {
            GeometryReader { geo in
                let natural: CGFloat = CGFloat(dots.total) * TodayStage.dot + CGFloat(max(0, dots.total - 1)) * TodayStage.dotGap
                let unit: CGFloat = natural > 0 ? min(1, geo.size.width / natural) : 1
                let side: CGFloat = TodayStage.dot * unit
                let dim = Theme.garden(scheme).ring.opacity(scheme == .dark ? 0.45 : 1) // domy-garden: 沒亮的格子是深土色
                HStack(spacing: TodayStage.dotGap * unit) {
                    ForEach(0..<dots.total, id: \.self) { i in
                        Circle()
                            .fill(i < dots.filled ? Color.white : dim)
                            .frame(width: side, height: side)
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
        guard !before, doneToday, slime != nil, !reduceMotion else { return }
        feedTask?.cancel()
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
        }
    }

    /// 演到一半被打斷（換習慣）：全部放回原樣
    private func settle() {
        feedTask?.cancel()
        feedTask = nil
        feeding = false
        bite = 0
        chewing = false
        squashed = false
    }
}
