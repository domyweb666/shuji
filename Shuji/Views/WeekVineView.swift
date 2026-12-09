import Accessibility
import SwiftUI

/// 週報：一條藤七片葉，土裡的地瓜說一句，要改就按一下（多米 2026-11-25 定，草圖 WeekB）。
/// 2026-12-09 只動比例：地瓜縮到寬 96，那一句全寬放在藤正下方，底部數字往上收。
/// 整頁打開由外面加 `.fullSheet()`（四問與週報同一張卡；田的週卡也是）。
struct WeekVineView: View {
    var report: WeekReport
    var close: () -> Void
    /// 測試用的假回覆；正式版永遠是 nil
    var fake: WeekReviewOutput? = nil
    /// 從田的週卡打開：只能看。AI 那句沒存，只放程式寫的那一句，不出改法
    var readOnly = false

    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    /// 地瓜說的那一句；nil 是還沒算
    @State private var finding: String? = nil
    @State private var change: WeekChange? = nil
    @State private var changed = false
    @State private var needsConsent = false
    /// 同意送出去之後加一，再問一次
    @State private var round = 0
    /// AI 那句已經換上了
    @State private var replaced = false

    private var garden: Theme.Garden { Theme.garden(scheme) }

    var body: some View {
        let ledger = store.state.ledger(today: store.today)
        let leaves = ledger.weekLeaves(end: report.end)
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    sky(leaves, week: ledger.weekNumber(end: report.end))
                    soil
                }
                .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background {
            // 拉過頭的時候，上面是天、下面是土
            VStack(spacing: 0) {
                Theme.sheetBackground
                garden.soilDeep
            }
            .ignoresSafeArea()
        }
        .tint(Theme.accent)
        .task(id: round) { await load() }
        .sheet(isPresented: $needsConsent) {
            AIConsentSheet(agree: agree, decline: { needsConsent = false })
        }
    }

    // MARK: 天

    private func sky(_ leaves: [WeekLeaf], week: Int) -> some View {
        VStack(alignment: .leading, spacing: Sp.s4) {
            // 整頁的卡右上一顆 xmark
            HStack(alignment: .top, spacing: Sp.s3) {
                header(leaves.filter(\.grown).count, week: week)
                Spacer(minLength: 0)
                RoundIconButton("xmark", label: "關掉") { close() }
            }
            .padding(.horizontal, Sz.screenMargin)
            .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            VStack(spacing: Sp.s1) {
                WeekDayNames(leaves: leaves)
                WeekVine(leaves: leaves)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(WeekWords.spoken(leaves))
            .accessibilityAddTraits(.isImage)
        }
        .padding(.top, Sp.s4)
        .background(Theme.sheetBackground)
    }

    private func header(_ n: Int, week: Int) -> some View {
        let big = Text("\(n) 片")
            .domyType(Ty.largeTitle)
            .monospacedDigit()
            .foregroundStyle(Theme.fg)
        let small = Text("第 \(week) 週")
            .domyType(Ty.body)
            .foregroundStyle(Theme.fg2)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s3) {
                big
                small
            }
            VStack(alignment: .leading, spacing: Sp.s1) {
                big
                small
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("week-vine")
    }

    // MARK: 土

    private var soil: some View {
        VStack(alignment: .leading, spacing: Sp.s5) {
            talk
            answer
            if case .trialResult(let r)? = report.observation {
                TrialResultCard(result: r)
            }
            estimate
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.bottom, Sp.s6)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(LinearGradient(colors: [garden.soil, garden.soilDeep], startPoint: .top, endPoint: .bottom))
    }

    /// 那一句全寬貼著藤，說話的地瓜縮小放在下面
    private var talk: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            bubble
            WeekPotato()
        }
    }

    private var bubble: some View {
        Group {
            if let finding {
                Text(finding)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            } else {
                ThinkingDots()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Sp.s5)
        .padding(.vertical, Sp.s4)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .accessibilityIdentifier("week-finding")
    }

    /// 有句子才有按鈕；只能看的週不出改法
    @ViewBuilder
    private var answer: some View {
        if finding != nil {
            if let change, !readOnly {
                changeCard(change)
            } else {
                DomyButton("好", variant: .secondary) { close() }
            }
        }
    }

    private func changeCard(_ c: WeekChange) -> some View {
        VStack(alignment: .leading, spacing: Sp.s4) {
            VStack(alignment: .leading, spacing: Sp.s2) {
                Text(changed ? "改好了" : c.label)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                Text(c.text)
                    .domyType(Ty.title1)
                    .foregroundStyle(Theme.fg)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            if changed {
                DomyButton("好", variant: .secondary) { close() }
            } else {
                VStack(spacing: Sp.s2) {
                    DomyButton("就這樣改") { apply(c) }
                    DomyButton("先不改", variant: .plain, fullWidth: true) { keep() }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Sp.s6)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous))
    }

    @ViewBuilder
    private var estimate: some View {
        if let p = store.state.estimateProgress(today: store.today), p.total > 0 {
            let date = store.state.estimateDate(today: store.today)
            let walked = Text("做了 \(p.done) 天")
            let grown = Text(verbatim: date.map { "大概 \($0.month)月\($0.day)日長好" } ?? "快長好了")
            VStack(alignment: .leading, spacing: Sp.s3) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Sp.s3) {
                        walked
                        Spacer(minLength: Sp.s3)
                        grown
                    }
                    VStack(alignment: .leading, spacing: Sp.s1) {
                        walked
                        grown
                    }
                }
                .domyType(Ty.headline)
                .monospacedDigit()
                .foregroundStyle(Color.white)
                EstimateBar(value: Double(p.done) / Double(p.total))
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: 動作

    /// 先放程式寫的那一句，AI 回來再換；卡關掉了（task 取消）就不換
    private func load() async {
        guard let input = store.state.weekReviewInput(end: report.end, today: store.today) else {
            close()
            return
        }
        if finding == nil { settle(WeekWords.fallback(input)) }
        guard !readOnly, !replaced else { return }
        if let fake {
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { replace(fake) }
            return
        }
        guard AIClient.shared.isAvailable else { return }
        guard AIClient.shared.hasConsented else {
            needsConsent = true
            return
        }
        let out = await WeekReviewAI.ask(input, habitId: store.state.habit?.id)
        if !Task.isCancelled, let out { replace(out) }
    }

    /// 程式寫的那一句（沒有改法）
    private func settle(_ text: String) {
        withAnimation(Feel.transition) {
            change = nil
            finding = text
        }
        AccessibilityNotification.Announcement(text).post()
    }

    /// AI 回來了：換句子，有改法就出改法卡
    private func replace(_ out: WeekReviewOutput) {
        let text = WeekWords.sentence(out.finding)
        let same = text == finding
        replaced = true
        withAnimation(Feel.transition) {
            change = store.state.habit.flatMap { WeekChange(out.change, habit: $0) }
            finding = text
        }
        if !same { AccessibilityNotification.Announcement(text).post() }
    }

    private func agree() {
        AIClient.shared.hasConsented = true
        needsConsent = false
        round += 1
    }

    private func apply(_ c: WeekChange) {
        Haptic.select()
        store.updateHabit(via: .week) { c.field.apply(c.text, to: &$0) }
        withAnimation(Feel.change) { changed = true }
    }

    /// 沒別的要看就關掉；試兩週的結果還在下面就留著
    private func keep() {
        if case .trialResult? = report.observation {
            withAnimation(Feel.change) { change = nil }
        } else {
            close()
        }
    }
}

// MARK: - 藤

/// 一到日，漏掉的那天粗一點
private struct WeekDayNames: View {
    var leaves: [WeekLeaf]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(leaves, id: \.day) { leaf in
                Text(leaf.day.weekName)
                    .domyType(Ty.subheadline)
                    .fontWeight(leaf.kind == .missed ? .bold : .regular)
                    .foregroundStyle(leaf.kind == .missed ? Theme.strong : Theme.fg2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity)
    }
}

/// 插畫：土面、藤、七片葉、根。葉子由左到右長出來，0.4 秒。
/// 田的週卡用 card：不畫土（卡底自己有一條）、不動、漏掉的不畫虛線葉、花用小花的顏色
struct WeekVine: View {
    enum Look { case report, card }

    var leaves: [WeekLeaf]
    var look: Look = .report
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date? = nil
    @State private var grown = false

    static let height: CGFloat = 150 // domy-ignore: 插畫尺寸
    /// 土面離插畫頂端多遠
    static let soilLine: CGFloat = 56 // domy-ignore: 插畫座標
    private static let duration: TimeInterval = 0.4
    /// 葉子比月曆格放大多少
    private static let leafScale = 1.6

    var body: some View {
        let full = grown || reduceMotion || look == .card
        TimelineView(.animation(paused: full)) { timeline in
            Canvas { ctx, size in
                draw(&ctx, size: size, p: full ? 1 : progress(timeline.date))
            }
        }
        .frame(height: WeekVine.height)
        .task {
            start = Date()
            try? await Task.sleep(for: .seconds(WeekVine.duration + 0.1))
            grown = true
        }
    }

    private func progress(_ now: Date) -> Double {
        guard let start else { return 0 }
        return min(1, max(0, now.timeIntervalSince(start) / WeekVine.duration))
    }

    private func draw(_ ctx: inout GraphicsContext, size: CGSize, p: Double) {
        let garden = Theme.garden(scheme)
        let soilY = Double(WeekVine.soilLine)
        let inner = min(size.width, Theme.contentMaxWidth) - Sz.screenMargin * 2
        let column = Double(inner) / 7
        let left = Double(size.width - inner) / 2
        func x(_ i: Int) -> Double { left + column * (Double(i) + 0.5) }
        func surface(_ at: Double) -> Double { soilY + sin(at * 0.035) * 2.2 }
        /// 藤貼著土面
        func vineY(_ i: Int) -> Double { surface(x(i)) - 1 }
        /// 每片葉子自己的進度，一片接一片
        func grow(_ i: Int) -> Double {
            let t = min(1, max(0, (p - Double(i) / 7 * 0.6) / 0.4))
            return 1 - pow(1 - t, 3)
        }

        var soil = Path()
        soil.move(to: CGPoint(x: 0, y: size.height))
        soil.addLine(to: CGPoint(x: 0, y: soilY))
        var sx = 0.0
        while sx <= Double(size.width) + 10 {
            soil.addLine(to: CGPoint(x: sx, y: surface(sx)))
            sx += 10
        }
        soil.addLine(to: CGPoint(x: size.width, y: size.height))
        soil.closeSubpath()
        if look == .report { ctx.fill(soil, with: .color(garden.soil)) }

        for (i, leaf) in leaves.enumerated() where leaf.grown {
            let s = grow(i)
            if s <= 0 { continue }
            var root = Path()
            root.move(to: CGPoint(x: x(i), y: vineY(i)))
            root.addQuadCurve(to: CGPoint(x: x(i) - 4, y: vineY(i) + 68 * s),
                              control: CGPoint(x: x(i) + 8, y: vineY(i) + 34 * s))
            ctx.stroke(root, with: .color(garden.root), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }

        // 藤爬到最後一片長出來的葉子
        if let last = leaves.lastIndex(where: { $0.grown }) {
            var vine = Path()
            vine.move(to: CGPoint(x: left * 0.5, y: surface(left * 0.5) - 1))
            for i in 0...last {
                let from = i == 0 ? left * 0.5 : x(i - 1)
                vine.addQuadCurve(to: CGPoint(x: x(i), y: vineY(i)),
                                  control: CGPoint(x: (from + x(i)) / 2, y: vineY(i) - 4))
            }
            if last < 6 {
                let tip = x(last) + column * 0.5
                vine.addLine(to: CGPoint(x: tip, y: surface(tip) - 1))
            }
            ctx.stroke(vine.trimmedPath(from: 0, to: p), with: .color(garden.vine),
                       style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        }

        for (i, leaf) in leaves.enumerated() where leaf.kind != .none && !(look == .card && leaf.kind == .missed) {
            let s = grow(i)
            if s <= 0 { continue }
            var g = ctx
            // 從葉柄長出來
            g.translateBy(x: x(i), y: vineY(i) - 2)
            g.scaleBy(x: WeekVine.leafScale * s, y: WeekVine.leafScale * s)
            g.translateBy(x: 0, y: -12)
            mark(&g, leaf.kind, garden)
        }
    }

    /// 跟月曆的葉子同一套座標
    private func mark(_ g: inout GraphicsContext, _ kind: WeekLeaf.Kind, _ garden: Theme.Garden) {
        switch kind {
        case .none:
            break
        case .done, .back:
            g.fill(WeekVine.leafPath, with: .color(garden.leaf))
            var rib = Path()
            rib.move(to: CGPoint(x: 0, y: 11))
            rib.addLine(to: CGPoint(x: 0, y: -4))
            g.stroke(rib, with: .color(garden.leafDark), lineWidth: 1)
            if kind == .back { flower(&g, garden) }
        case .skip:
            // 跳過圈用深土色，跟月曆同一個（梅紫留給能按的）
            g.stroke(Path(ellipseIn: CGRect(x: -7, y: -7, width: 14, height: 14)), with: .color(garden.skipMark), lineWidth: 2)
        case .missed:
            g.stroke(WeekVine.leafPath, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2]))
        }
    }

    private func flower(_ g: inout GraphicsContext, _ garden: Theme.Garden) {
        // 週卡縮一半，花不到 16pt，用深一階的小花色
        let petal = look == .card ? garden.flowerPetalSmall : garden.flowerPetal
        for k in 0..<5 {
            let a = Double(k) / 5 * 2 * Double.pi - Double.pi / 2
            let fx = 8 + cos(a) * 4
            let fy = 6 + sin(a) * 4
            g.fill(Path(ellipseIn: CGRect(x: fx - 3.4, y: fy - 3.4, width: 6.8, height: 6.8)), with: .color(petal))
        }
        g.fill(Path(ellipseIn: CGRect(x: 5.6, y: 3.6, width: 4.8, height: 4.8)), with: .color(garden.flowerCore))
    }

    private static var leafPath: Path {
        var leaf = Path()
        leaf.move(to: CGPoint(x: 0, y: 12))
        leaf.addCurve(to: CGPoint(x: -7, y: -10), control1: CGPoint(x: -12, y: 8), control2: CGPoint(x: -15, y: -7))
        leaf.addCurve(to: CGPoint(x: 0, y: -6), control1: CGPoint(x: -3, y: -11), control2: CGPoint(x: -1, y: -8))
        leaf.addCurve(to: CGPoint(x: 7, y: -10), control1: CGPoint(x: 1, y: -8), control2: CGPoint(x: 3, y: -11))
        leaf.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: 15, y: -7), control2: CGPoint(x: 12, y: 8))
        leaf.closeSubpath()
        return leaf
    }
}

/// 有眼睛的地瓜：D（跟土裡那顆同一個），2026-12-09 縮到寬 96（原本 140×104，比例不變）
private struct WeekPotato: View {
    private static let width: CGFloat = 96 // domy-ignore: 插畫尺寸
    private static let height: CGFloat = 72 // domy-ignore: 插畫尺寸，照原本 140×104 的比例

    var body: some View {
        PotatoFace()
            .frame(width: WeekPotato.width, height: WeekPotato.height)
            .accessibilityHidden(true)
    }
}

/// 還在想：三個點
private struct ThinkingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 0.4)) { timeline in
            let on = Int(timeline.date.timeIntervalSinceReferenceDate / 0.4) % 3
            HStack(spacing: Sp.s2) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Theme.fg2)
                        .opacity(reduceMotion || i == on ? 1 : 0.3)
                        .frame(width: Sp.s2, height: Sp.s2)
                }
            }
        }
        .frame(minHeight: Sp.s6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("地瓜在想")
    }
}

/// 土底上的進度條
private struct EstimateBar: View {
    /// 0 到 1
    var value: Double

    var body: some View {
        Capsule()
            .fill(Color.white.opacity(0.3))
            .frame(height: Sp.s3)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(Theme.bakedRim)
                        .frame(width: geo.size.width * CGFloat(min(1, max(0, value))))
                }
            }
            .accessibilityHidden(true)
    }
}
