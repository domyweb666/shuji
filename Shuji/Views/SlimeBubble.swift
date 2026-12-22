import SwiftUI

// 今天頁牠頭上的三樣東西，還有你不在的時候留下的小東西（docs/史萊姆-不無聊五樣-規格.md 第二節）。
// 版面照畫板 Fun-Talk、Fun-Away、Fun-Learn。擺在哪裡由 TodayStage 算，這裡只管長相。

// MARK: - 對話泡泡

/// 牠今天講的那一句：白底泡泡，下面一個小尖角指著牠。不能點
struct SlimeBubble: View {
    var text: String
    /// 讀屏念「（名字）說：……」
    var name: String

    /// 尖角是一塊轉 45 度的小方塊：多大、圓角、露出泡泡底下多少
    private static let tailSide: CGFloat = 18 // domy-ignore: 插畫尺寸，照畫板 Fun-Talk
    private static let tailCorner: CGFloat = 3 // domy-ignore: 插畫尺寸
    private static let tailDrop: CGFloat = 8 // domy-ignore: 插畫位置
    /// 尖角的尖端比泡泡底低多少（給外面留位子用）
    static let tail: CGFloat = 12 // domy-ignore: 插畫尺寸，18 的方塊轉 45 度再往下 8
    /// 一行字的泡泡多高（不含尖角）
    static var height: CGFloat { Ty.body.lineHeight + Sp.s3 * 2 }

    var body: some View {
        Text(text)
            .domyType(Ty.body)
            .foregroundStyle(Theme.fg)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s5)
            .padding(.vertical, Sp.s3)
            .background {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
                        .fill(Theme.sheetInner)
                    RoundedRectangle(cornerRadius: SlimeBubble.tailCorner, style: .continuous)
                        .fill(Theme.sheetInner)
                        .frame(width: SlimeBubble.tailSide, height: SlimeBubble.tailSide)
                        .rotationEffect(Angle.degrees(45))
                        .offset(y: SlimeBubble.tailDrop)
                }
                .compositingGroup()
                .domyShadow(DomyTokens.Elevation.level1)
            }
            .padding(.bottom, SlimeBubble.tail)
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(name)說：\(text)")
    }
}

// MARK: - 你不在的時候那一行

/// 白底膠囊小字：「你不在的時候，牠挖了一個洞。」
struct SlimeTraceLine: View {
    var trace: SlimeTrace

    static var height: CGFloat { Ty.subheadline.lineHeight + Sp.s2 * 2 }

    var body: some View {
        Text(trace.line)
            .domyType(Ty.subheadline)
            .foregroundStyle(Theme.fg2)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s5)
            .padding(.vertical, Sp.s2)
            .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
            .allowsHitTesting(false)
    }
}

// MARK: - 學會那張卡

private extension SlimeMove {
    /// 卡上第三行：捏牠的時候會看到什麼
    var teach: String {
        switch self {
        case .bubble: return "捏牠的時候，牠會吐泡泡給你看。"
        case .flat: return "捏牠的時候，牠會扁給你看。"
        case .roll: return "捏牠的時候，牠會滾給你看。"
        case .hop: return "捏牠的時候，牠會彈給你看。"
        case .spin: return "捏牠的時候，牠會轉給你看。"
        case .nap: return "捏牠的時候，牠會裝睡給你看。"
        case .carry: return "捏牠的時候，牠會頂給你看。"
        }
    }
}

/// 「第 15 顆／芋圓學會打滾了／捏牠的時候，牠會滾給你看。」疊在今天頁上，三秒自己收，點了也收
struct SlimeLearnCard: View {
    var name: String
    var move: SlimeMove
    /// 吃到第幾顆
    var nodes: Int
    var onClose: () -> Void

    /// 三行字加上下留白，大概多高（給外面留位子用）
    static var height: CGFloat {
        Sp.s3 * 2 + Ty.footnote.lineHeight + Ty.title3.lineHeight + Ty.subheadline.lineHeight + Sp.s2 * 2
    }

    /// 讀屏、朗讀通知共用
    static func spoken(name: String, move: SlimeMove, nodes: Int) -> String {
        "第 \(nodes) 顆，\(name)學會\(move.label)了。\(move.teach)"
    }

    var body: some View {
        Button(action: onClose) {
            VStack(spacing: Sp.s2) {
                Text("第 \(nodes) 顆")
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                Text("\(name)學會\(move.label)了")
                    .domyType(Ty.title3)
                    .foregroundStyle(Theme.fg)
                Text(move.teach)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s5)
            .padding(.vertical, Sp.s3)
            .frame(maxWidth: .infinity)
            .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
            .domyShadow(DomyTokens.Elevation.level1)
            .contentShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SlimeLearnCard.spoken(name: name, move: move, nodes: nodes))
        .accessibilityHint("點兩下收起來")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - 你不在的時候留下的小東西

/// 洞、石頭、葉子：各畫在自己的小框裡，塞滿給的框。泥點是兩顆橢圓，TodayStage 直接畫在牠身上
struct SlimeTraceMark: View {
    var trace: SlimeTrace
    @Environment(\.colorScheme) private var scheme

    /// 洞、石頭畫多大（照畫板 Fun-Away）；葉子跟著牠的大小，給的是寬高比
    static let holeSize = CGSize(width: 84, height: 28) // domy-ignore: 插畫尺寸
    static let pebbleSize = CGSize(width: 34, height: 26) // domy-ignore: 插畫尺寸
    static let leafRatio: CGFloat = 30.0 / 46.0

    /// 石頭的顏色，淺深同一顆
    private static let stone = Theme.hex(0xB9B4C4) // domy-ignore: 插畫色

    var body: some View {
        let garden = Theme.garden(scheme) // domy-garden: 土上的小東西是插畫
        let soil: Color = garden.soil // domy-garden: 洞邊的土屑
        let deep: Color = garden.soilDeep // domy-garden: 洞口
        let leaf: Color = garden.leaf // domy-garden: 葉子
        let vein: Color = garden.leafDark // domy-garden: 葉脈
        Canvas { context, size in
            var g: GraphicsContext = context
            switch trace {
            case .hole:
                g.scaleBy(x: size.width / 120, y: size.height / 40)
                SlimeTraceMark.hole(g, rim: deep, crumb: soil)
            case .pebble:
                g.scaleBy(x: size.width / 40, y: size.height / 30)
                SlimeTraceMark.pebble(g)
            case .leaf:
                g.scaleBy(x: size.width / 46, y: size.height / 30)
                SlimeTraceMark.leaf(g, blade: leaf, vein: vein)
            case .mud:
                break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private static func dot(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    /// 洞（120×40）：一圈翻出來的土、中間暗下去，旁邊三顆土屑
    private static func hole(_ g: GraphicsContext, rim: Color, crumb: Color) {
        g.fill(Path(ellipseIn: CGRect(x: 10, y: 4, width: 100, height: 28)), with: .color(rim))
        g.fill(Path(ellipseIn: CGRect(x: 24, y: 8, width: 72, height: 16)), with: .color(Color.black.opacity(0.38)))
        g.fill(dot(12, 10, 5), with: .color(crumb))
        g.fill(dot(106, 12, 4), with: .color(crumb))
        g.fill(dot(96, 4, 3), with: .color(crumb))
    }

    /// 石頭（40×30）：圓圓一顆，上面一道亮
    private static func pebble(_ g: GraphicsContext) {
        var rock = Path()
        rock.move(to: pt(4, 22))
        rock.addCurve(to: pt(24, 4), control1: pt(2, 10), control2: pt(14, 2))
        rock.addCurve(to: pt(34, 24), control1: pt(36, 6), control2: pt(40, 18))
        rock.addCurve(to: pt(4, 22), control1: pt(26, 30), control2: pt(8, 30))
        rock.closeSubpath()
        g.fill(rock, with: .color(stone))
        var shine = Path()
        shine.move(to: pt(12, 12))
        shine.addCurve(to: pt(26, 9), control1: pt(16, 8), control2: pt(22, 7))
        g.stroke(shine, with: .color(Color.white.opacity(0.85)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    /// 葉子（46×30）：斜斜一片，中間一條脈
    private static func leaf(_ g: GraphicsContext, blade: Color, vein: Color) {
        var body = Path()
        body.move(to: pt(4, 24))
        body.addCurve(to: pt(43, 7), control1: pt(8, 4), control2: pt(30, 0))
        body.addCurve(to: pt(4, 24), control1: pt(40, 24), control2: pt(20, 31))
        body.closeSubpath()
        g.fill(body, with: .color(blade))
        var rib = Path()
        rib.move(to: pt(8, 22))
        rib.addQuadCurve(to: pt(38, 10), control: pt(22, 19))
        g.stroke(rib, with: .color(vein), style: StrokeStyle(lineWidth: 2, lineCap: .round))
    }
}

// MARK: - 截圖用的入口

/// 截圖測試用：今天頁固定畫某一種痕跡，或固定停在「剛學會」那一刻
enum SlimeFunPreview: Equatable {
    /// 還沒餵的時候畫這一種痕跡（平常是用習慣編號加日期算的，指定不了）
    case trace(SlimeTrace)
    /// 今天這一顆剛好學會動作：卡一直開著，牠停在動作做到一半
    case learned
}

private struct SlimeFunPreviewKey: EnvironmentKey {
    static let defaultValue: SlimeFunPreview? = nil
}

extension EnvironmentValues {
    /// 截圖測試用；nil 照平常
    var slimeFunPreview: SlimeFunPreview? {
        get { self[SlimeFunPreviewKey.self] }
        set { self[SlimeFunPreviewKey.self] = newValue }
    }
}
