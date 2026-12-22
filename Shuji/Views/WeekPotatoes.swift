import Accessibility
import SwiftUI

// 週報：一排七個小盤子（docs/史萊姆為主-第二批規格.md 第 3 項，2026-12-22）。
// 取代 WeekVineView 的那條藤；資料、那一句話、改法卡、預估都跟原本一樣，只換上面那張圖和說話的角色。
// WeekVineView.swift 留著沒人叫，第四批一起清。

/// 一整排盤子念給讀屏聽的那一句
enum WeekPlates {
    /// 例：「這週餵了 4 天，跳過 1 天。」數字從那一週的七天來
    static func spoken(_ leaves: [WeekLeaf]) -> String {
        let fed: Int = leaves.filter { $0.grown }.count
        let back: Int = leaves.filter { $0.kind == WeekLeaf.Kind.back }.count
        let skipped: Int = leaves.filter { $0.kind == WeekLeaf.Kind.skip }.count
        let missed: Int = leaves.filter { $0.kind == WeekLeaf.Kind.missed }.count
        var parts: [String] = []
        if fed > 0 { parts.append("餵了 \(fed) 天") }
        if back > 0 { parts.append("其中 \(back) 天是回來的") }
        if skipped > 0 { parts.append("跳過 \(skipped) 天") }
        if missed > 0 { parts.append("沒餵 \(missed) 天") }
        if parts.isEmpty { return "這週還沒有紀錄。" }
        return "這週" + parts.joined(separator: "，") + "。"
    }
}

/// 週報整頁：上面一排七個盤子，土裡是那一句、說話的牠、改法、預估。
/// 整頁打開由外面加 `.fullSheet()`（四問與週報同一張卡；紀錄頁的週報列也是）。
struct WeekPotatoesView: View {
    var report: WeekReport
    var close: () -> Void
    /// 測試用的假回覆；正式版永遠是 nil
    var fake: WeekReviewOutput? = nil
    /// 從紀錄頁的週報列打開：只能看。AI 那句沒存，只放程式寫的那一句，不出改法
    var readOnly = false

    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    /// 牠說的那一句；nil 是還沒算
    @State private var finding: String? = nil
    @State private var change: WeekChange? = nil
    @State private var changed = false
    @State private var needsConsent = false
    /// 同意送出去之後加一，再問一次
    @State private var round = 0
    /// AI 那句已經換上了
    @State private var replaced = false

    /// 說話的那一隻最寬、最高多少
    private static let slimeWidth: CGFloat = 96 // domy-ignore: 插畫尺寸，跟原本那顆地瓜一樣寬
    private static let slimeHeight: CGFloat = 84 // domy-ignore: 插畫尺寸

    var body: some View {
        let ledger: Ledger = store.state.ledger(today: store.today)
        let leaves: [WeekLeaf] = ledger.weekLeaves(end: report.end)
        let week: Int = ledger.weekNumber(end: report.end)
        let deep: Color = Theme.garden(scheme).soilDeep // domy-garden: 週報下半是土，插畫
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    sky(leaves, week: week)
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
                deep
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
        let fed: Int = leaves.filter { $0.grown }.count
        return VStack(alignment: .leading, spacing: Sp.s4) {
            // 整頁的卡右上一顆 xmark
            HStack(alignment: .top, spacing: Sp.s3) {
                header(fed, week: week)
                Spacer(minLength: 0)
                RoundIconButton("xmark", label: "關掉") { close() }
            }
            .padding(.horizontal, Sz.screenMargin)
            .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            WeekPotatoRow(leaves: leaves)
                .padding(.horizontal, Sz.screenMargin)
                .frame(maxWidth: Theme.contentMaxWidth)
                .frame(maxWidth: .infinity)
        }
        .padding(.top, Sp.s4)
        .padding(.bottom, Sp.s5)
        .frame(maxWidth: .infinity)
        .background(Theme.sheetBackground)
    }

    private func header(_ n: Int, week: Int) -> some View {
        let big = Text("\(n) 天")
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
        // 名字沿用藤那一版的，拍圖和測試腳本找得到
        .accessibilityIdentifier("week-vine")
    }

    // MARK: 土

    private var soil: some View {
        let garden: Theme.Garden = Theme.garden(scheme) // domy-garden: 週報下半是土，插畫
        let top: Color = garden.soil // domy-garden: 土
        let bottom: Color = garden.soilDeep // domy-garden: 土
        return VStack(alignment: .leading, spacing: Sp.s5) {
            talk
            answer
            if case .trialResult(let r)? = report.observation {
                TrialResultCard(result: r)
            }
            estimate
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, Sp.s5)
        .padding(.bottom, Sp.s6)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
    }

    /// 那一句全寬，說話的牠小小一隻站在下面
    private var talk: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            bubble
            speaker
        }
    }

    /// 現在看的這個習慣的那一隻（還沒餵過就是蛋）。對不到就不畫
    private var speakerLook: SlimeLook? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)?.look
    }

    @ViewBuilder
    private var speaker: some View {
        if let look = speakerLook {
            let width: CGFloat = SlimeView.fitted(look.kind, width: WeekPotatoesView.slimeWidth,
                                                  height: WeekPotatoesView.slimeHeight)
            SlimeView(look: look, width: width)
                // 頭上的配件高出位子，不要頂到上面那一句
                .padding(.top, width * SlimeView.headroom)
                .accessibilityHidden(true)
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
                PlateThinkingDots()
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
                PlateEstimateBar(value: Double(p.done) / Double(p.total))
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

// MARK: - 一排七個盤子

/// 週一到週日（照那一週的七天）一天一個盤子，下面標星期。讀屏整排念成一句。
/// 寬 375 的手機：內容寬 335，六個間距各 4，一欄 44，盤子 40 放得下；更窄就跟著欄寬縮
struct WeekPotatoRow: View {
    var leaves: [WeekLeaf]

    var body: some View {
        HStack(alignment: .top, spacing: Sp.s1) {
            ForEach(leaves, id: \.day) { leaf in
                VStack(spacing: Sp.s2) {
                    WeekPlate(kind: leaf.kind)
                    Text(leaf.day.weekName)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.fg2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WeekPlates.spoken(leaves))
        .accessibilityAddTraits(.isImage)
    }
}

/// 一天的盤子。跟原本七片葉的狀態一對一：
/// 餵了＝空盤留一片地瓜皮；回來那天＝一樣的空盤，旁邊多一朵小花；跳過＝蓋著小蓋子；
/// 沒餵、已經過去＝整顆烤地瓜還在；還沒到（或不用記的日子）＝淡淡的空盤。
/// 沒餵的那天不加表情、不用紅色，星期的字也不加粗
struct WeekPlate: View {
    var kind: WeekLeaf.Kind
    @Environment(\.colorScheme) private var scheme

    /// 盤子最大多大（欄寬不夠會跟著縮）
    static let size: CGFloat = 40 // domy-ignore: 插畫尺寸，七個加六個間距在 335 裡放得下
    /// 還沒到的那幾天整個盤子淡多少
    private static let faint: Double = 0.4
    /// 地瓜佔盤子多寬：整顆的大一點，剩的皮小一點
    private static let wholeScale: CGFloat = 0.74
    private static let peelScale: CGFloat = 0.56

    /// 盤子上放什麼；沒有就是空的
    private var food: PotatoFood.Look? {
        switch kind {
        case .done, .back: return PotatoFood.Look.eaten
        case .missed: return PotatoFood.Look.baked
        case .none, .skip: return nil
        }
    }

    private var foodScale: CGFloat {
        kind == WeekLeaf.Kind.missed ? WeekPlate.wholeScale : WeekPlate.peelScale
    }

    private var fade: Double {
        kind == WeekLeaf.Kind.none ? WeekPlate.faint : 1
    }

    var body: some View {
        let garden: Theme.Garden = Theme.garden(scheme) // domy-garden: 盤子、蓋子、小花是插畫
        let kind: WeekLeaf.Kind = self.kind
        ZStack {
            Canvas { ctx, size in
                WeekPlate.drawPlate(ctx, size: size, garden: garden) // domy-garden: 盤子是插畫
            }
            if let food {
                PotatoFood(look: food)
                    .scaleEffect(foodScale)
            }
            Canvas { ctx, size in
                WeekPlate.drawTop(ctx, size: size, kind: kind, garden: garden) // domy-garden: 蓋子、小花是插畫
            }
        }
        .opacity(fade)
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: WeekPlate.size)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // 下面的座標一律是「盤子那一格邊長的 1/100」，原點在左上角

    private static func scaled(_ ctx: GraphicsContext, size: CGSize) -> GraphicsContext {
        var g: GraphicsContext = ctx
        let unit: CGFloat = min(size.width, size.height) / 100
        g.scaleBy(x: unit, y: unit)
        return g
    }

    private static func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
    }

    /// 盤子：鬆土色的圓、深土色的邊，裡面一圈淡淡的盤底（跟今天頁那個圓盤同一套顏色）
    private static func drawPlate(_ ctx: GraphicsContext, size: CGSize, garden: Theme.Garden) {
        let g: GraphicsContext = scaled(ctx, size: size)
        g.fill(circle(50, 50, 42), with: .color(garden.looseSoil)) // domy-garden: 盤面
        g.stroke(circle(50, 50, 40), with: .color(garden.ring), lineWidth: 4) // domy-garden: 盤邊
        g.stroke(circle(50, 50, 27), with: .color(garden.ring.opacity(0.3)), lineWidth: 2) // domy-garden: 盤底
    }

    private static func drawTop(_ ctx: GraphicsContext, size: CGSize, kind: WeekLeaf.Kind, garden: Theme.Garden) {
        let g: GraphicsContext = scaled(ctx, size: size)
        switch kind {
        case .skip:
            drawLid(g, garden: garden) // domy-garden: 蓋子
        case .back:
            drawFlower(g, garden: garden) // domy-garden: 小花
        case .none, .done, .missed:
            break
        }
    }

    /// 跳過：一個小蓋子蓋在盤子上，上面一顆鈕
    private static func drawLid(_ g: GraphicsContext, garden: Theme.Garden) {
        var dome = Path()
        dome.move(to: CGPoint(x: 20, y: 64))
        dome.addCurve(to: CGPoint(x: 50, y: 30), control1: CGPoint(x: 20, y: 45), control2: CGPoint(x: 32, y: 30))
        dome.addCurve(to: CGPoint(x: 80, y: 64), control1: CGPoint(x: 68, y: 30), control2: CGPoint(x: 80, y: 45))
        dome.closeSubpath()
        let brim = Path(roundedRect: CGRect(x: 14, y: 62, width: 72, height: 8), cornerSize: CGSize(width: 4, height: 4))
        g.fill(circle(50, 25, 6), with: .color(garden.ring)) // domy-garden: 蓋子的鈕
        g.fill(dome, with: .color(garden.skipMark)) // domy-garden: 蓋子，跟月曆的跳過圈同一個深土色
        g.stroke(dome, with: .color(garden.ring), lineWidth: 3) // domy-garden: 蓋子的邊，深色模式靠它看得清
        g.fill(brim, with: .color(garden.ring)) // domy-garden: 蓋子的底邊
        var shine = Path()
        shine.move(to: CGPoint(x: 30, y: 54))
        shine.addQuadCurve(to: CGPoint(x: 43, y: 38), control: CGPoint(x: 31, y: 42))
        let light: Color = garden.potatoRoot.opacity(0.55) // domy-garden: 蓋子上的亮面
        g.stroke(shine, with: .color(light), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    /// 回來那天：盤子右上角旁邊一朵五瓣小花（小花用深一階的花瓣色，淺底也看得清）
    private static func drawFlower(_ g: GraphicsContext, garden: Theme.Garden) {
        let cx: CGFloat = 84
        let cy: CGFloat = 16
        for k in 0..<5 {
            let a: Double = Double(k) / 5 * 2 * Double.pi - Double.pi / 2
            let px: CGFloat = cx + CGFloat(cos(a)) * 7
            let py: CGFloat = cy + CGFloat(sin(a)) * 7
            g.fill(circle(px, py, 6), with: .color(garden.flowerPetalSmall)) // domy-garden: 花瓣
        }
        g.fill(circle(cx, cy, 4.2), with: .color(garden.flowerCore)) // domy-garden: 花心
    }
}

// MARK: - 小零件

/// 還在想：三個點
private struct PlateThinkingDots: View {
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
        .accessibilityLabel("在想")
    }
}

/// 土底上的進度條
private struct PlateEstimateBar: View {
    /// 0 到 1
    var value: Double

    var body: some View {
        let filled: Color = Theme.bakedRim // domy-garden: 土上的進度條，跟原本週報同一個顏色
        Capsule()
            .fill(Color.white.opacity(0.3))
            .frame(height: Sp.s3)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(filled)
                        .frame(width: geo.size.width * CGFloat(min(1, max(0, value))))
                }
            }
            .accessibilityHidden(true)
    }
}
