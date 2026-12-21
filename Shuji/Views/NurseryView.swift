import SwiftUI

/// 苗圃：現在養的那一隻（今天頁點史萊姆推進來，docs/史萊姆-規格.md）。
/// 主角是大卡裡的史萊姆，下面一張卡兩條進度，最下面去家譜。不寫分數和門檻。
struct NurseryView: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 捏一捏：按住之後手指拖了多遠；沒按住是 nil。放開、被打斷都會自己回到 nil。不存檔、不記次數
    @GestureState private var pinch: CGSize? = nil

    /// 大卡最矮多高、土多厚、史萊姆最寬最高
    private static let cardHeight: CGFloat = 300 // domy-ignore: 插畫尺寸，照畫板
    private static let soilHeight: CGFloat = 56 // domy-ignore: 插畫尺寸
    private static let slimeWidth: CGFloat = 190 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 160 // domy-ignore: 插畫尺寸
    /// 按住多久才算捏。比這個早滑走的是在捲頁面
    private static let squeezeDelay: Double = 0.15

    private var slime: SlimeProfile? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)
    }

    var body: some View {
        let slime = self.slime
        DomyScreen {
            if let slime {
                stage(slime)
                growth(slime)
            } else {
                DomyEmptyState(title: "現在沒有在養的")
            }
            if slime != nil || !store.state.basket.isEmpty {
                DomyButton("看家譜", variant: .secondary) { store.route.append(.slimeFamily) }
            }
        }
        .navigationTitle("苗圃")
    }

    // MARK: 大卡

    private func stage(_ p: SlimeProfile) -> some View {
        let kind = p.look.kind
        let width: CGFloat = SlimeView.fitted(kind, width: NurseryView.slimeWidth, height: NurseryView.slimeHeight)
        let held: Bool = pinch != nil
        let shape = squished(width: width)
        // 支點在腳底，底貼著土不動
        let foot = UnitPoint(x: 0.5, y: CGFloat(SlimeShape.of(kind).bottom))
        return VStack(alignment: .leading, spacing: 0) {
            if p.second || !p.inherited.isEmpty { heirs(p.inherited, second: p.second) }
            // 小芽、旗子高出位子，不要碰到標籤
            Spacer(minLength: width * SlimeView.headroom + Sp.s2)
            SlimeView(look: p.look, width: width, asleep: doneToday,
                      moving: store.route.last == .nursery)
                .scaleEffect(x: shape.width, y: shape.height, anchor: foot)
                // 按住、放開那一下用彈的；拖的過程直接跟手指
                .animation(Feel.open, value: held)
                // 手勢掛在變形的外面：只有牠身上那一塊收得到，位子不會跟著變形跑
                .contentShape(Rectangle())
                .gesture(squeeze, including: reduceMotion ? .subviews : .all)
                .onChange(of: held) { _, down in
                    if down { Haptic.squeeze() }
                }
                .frame(maxWidth: .infinity)
                // 腳底站進土裡一點
                .padding(.bottom, NurseryView.soilHeight - Sp.s3)
        }
        .padding([.top, .horizontal], Sp.s4)
        .frame(maxWidth: .infinity, minHeight: NurseryView.cardHeight)
        .background(alignment: .bottom) { ground }
        .background(Theme.soft)
        .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
    }

    // MARK: 捏一捏（docs/史萊姆-農場-規格.md 第三批）

    /// 先按住一下，接著才跟手指。直接用拖的手勢會把捲動吃掉；
    /// 這樣還沒按住就滑走的，按住那一段先失敗，頁面照樣捲
    private var squeeze: some Gesture {
        LongPressGesture(minimumDuration: NurseryView.squeezeDelay)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($pinch) { value, state, _ in
                switch value {
                case .second(true, let drag):
                    // 剛按住、手指還沒動的時候 drag 是 nil
                    let moved: CGSize = drag?.translation ?? CGSize.zero
                    state = moved
                default:
                    state = nil
                }
            }
    }

    /// 現在壓成幾倍。按住還沒拖就先陷下去一點；減少動態時手勢沒掛，永遠是原形
    private func squished(width: CGFloat) -> CGSize {
        guard let pinch, !reduceMotion else { return CGSize(width: 1, height: 1) }
        let s = FeelMath.squish(dx: Double(pinch.width), dy: Double(pinch.height) + FeelMath.squishPress,
                                size: Double(width))
        return CGSize(width: s.wide, height: s.tall)
    }

    private var ground: some View {
        Rectangle()
            .fill(Theme.garden(scheme).soil) // domy-garden: 苗圃的土是插畫
            .frame(height: NurseryView.soilHeight)
            .accessibilityHidden(true)
    }

    /// 跟今天頁一樣，記好了就在打盹
    private var doneToday: Bool { store.state.log(on: store.today)?.t == .done }

    /// 繼承了什麼、誰給的。習慣名長了在籤裡換行。重新種回來的最前面多一籤「二次發芽」
    private func heirs(_ list: [SlimeInherited], second: Bool) -> some View {
        WrapChips(spacing: Sp.s2) {
            if second { tag("二次發芽") }
            ForEach(Array(list.enumerated()), id: \.offset) { _, item in
                tag("\(item.trait.label)・來自 \(item.from)")
            }
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.strong)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s3)
            .padding(.vertical, Sp.s2)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Rd.lg, style: .continuous))
    }

    // MARK: 兩條進度

    private func growth(_ p: SlimeProfile) -> some View {
        Card {
            CardBody(spacing: Sp.s6) {
                VStack(alignment: .leading, spacing: Sp.s1) {
                    Text(p.look.kind.name)
                        .domyType(Ty.title2)
                        .foregroundStyle(Theme.fg)
                    Text(p.title)
                        .domyType(Ty.body)
                        .foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                GrowthBar(label: "長大", value: "\(p.nodes) 節", part: NurseryView.grown(p))
                GrowthBar(label: "變自動", value: NurseryView.easeText(p), part: p.look.ease)
            }
        }
    }

    /// 離成體走了多少，長到成體就是滿的。對著同一個終點走，換體型時才不會往回掉
    static func grown(_ p: SlimeProfile) -> Double {
        min(1, Double(p.nodes) / Double(SlimeRule.adultNodes))
    }

    /// 白話，不寫分數
    static func easeText(_ p: SlimeProfile) -> String {
        if p.score == nil { return "還沒問過" }
        if p.look.ease >= 1 { return "幾乎自動了" }
        return p.look.ease < 0.5 ? "還要提醒自己" : "快要自動了"
    }
}

/// 一條進度：左邊是什麼、右邊到哪了，下面一條
private struct GrowthBar: View {
    var label: String
    var value: String
    /// 0 到 1
    var part: Double

    private static let thick: CGFloat = 10 // domy-ignore: 進度條粗細

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s3) {
                Text(label)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                Spacer(minLength: 0)
                Text(value)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg2)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            .fixedSize(horizontal: false, vertical: true)
            Capsule()
                .fill(Theme.soft)
                .frame(height: GrowthBar.thick)
                .overlay(alignment: .leading) { filled }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    private var filled: some View {
        GeometryReader { geo in
            let p = CGFloat(min(1, max(0, part)))
            // 有一點點就至少是一顆圓點
            Capsule()
                .fill(Theme.accent)
                .frame(width: p > 0 ? max(GrowthBar.thick, geo.size.width * p) : 0)
        }
    }
}
