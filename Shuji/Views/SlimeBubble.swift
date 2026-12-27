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

/// 白底膠囊小字：「你不在的時候，牠搬了兩本書來。」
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

/// 「第 15 天／紫水晶學會打滾了／捏牠的時候，牠會滾給你看。」疊在今天頁上，三秒自己收，點了也收
struct SlimeLearnCard: View {
    var name: String
    var move: SlimeMove
    /// 做到第幾天
    var nodes: Int
    var onClose: () -> Void

    /// 三行字加上下留白，大概多高（給外面留位子用）
    static var height: CGFloat {
        Sp.s3 * 2 + Ty.footnote.lineHeight + Ty.title3.lineHeight + Ty.subheadline.lineHeight + Sp.s2 * 2
    }

    /// 讀屏、朗讀通知共用
    static func spoken(name: String, move: SlimeMove, nodes: Int) -> String {
        "第 \(nodes) 天，\(name)學會\(move.label)了。\(move.teach)"
    }

    var body: some View {
        SlimeDayCard(day: "第 \(nodes) 天", title: "\(name)學會\(move.label)了", line: move.teach,
                     spoken: SlimeLearnCard.spoken(name: name, move: move, nodes: nodes), onClose: onClose)
    }
}

private extension SlimeTrait {
    /// 卡上中間那一行，前面接牠的名字
    var sprouted: String {
        switch self {
        case .morning, .day, .night: return "染上\(label)了"
        case .flowers: return "身上多了一朵花"
        case .home, .road, .work: return "長出\(label)了"
        case .quick, .steady: return label
        }
    }

    /// 卡上第三行：為什麼長這個
    var because: String {
        if case .flowers = self { return "因為你又回來了。" }
        return "因為是\(why)。"
    }
}

/// 身上長出東西那張卡：「第 7 天／紫水晶染上月光色了／因為是睡前做的。」跟學會的卡同一個樣子、一樣高
struct SlimeSproutCard: View {
    var name: String
    var trait: SlimeTrait
    /// 做到第幾天
    var nodes: Int
    var onClose: () -> Void

    /// 讀屏、朗讀通知共用
    static func spoken(name: String, trait: SlimeTrait, nodes: Int) -> String {
        "第 \(nodes) 天，\(name)\(trait.sprouted)。\(trait.because)"
    }

    var body: some View {
        SlimeDayCard(day: "第 \(nodes) 天", title: "\(name)\(trait.sprouted)", line: trait.because,
                     spoken: SlimeSproutCard.spoken(name: name, trait: trait, nodes: nodes), onClose: onClose)
    }
}

/// 拿到穿戴那張卡：「第 7 天／拿到毛線帽了／到帽架幫牠戴上。」跟學會的卡同一個樣子、一樣高（規則與字在 Core/WearRule.swift）
struct SlimeWearCard: View {
    var item: OutfitItem
    /// 做到第幾天
    var nodes: Int
    var onClose: () -> Void

    /// 讀屏、朗讀通知共用
    static func spoken(item: OutfitItem, nodes: Int) -> String {
        "第 \(nodes) 天，\(WearRule.cardTitle(item))。\(WearRule.cardLine)"
    }

    var body: some View {
        SlimeDayCard(day: "第 \(nodes) 天", title: WearRule.cardTitle(item), line: WearRule.cardLine,
                     spoken: SlimeWearCard.spoken(item: item, nodes: nodes), onClose: onClose)
    }
}

/// 三張卡共用的樣子：三行字、點了收
private struct SlimeDayCard: View {
    var day: String
    var title: String
    var line: String
    var spoken: String
    var onClose: () -> Void

    var body: some View {
        Button(action: onClose) {
            VStack(spacing: Sp.s2) {
                Text(day)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                Text(title)
                    .domyType(Ty.title3)
                    .foregroundStyle(Theme.fg)
                Text(line)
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
        .accessibilityLabel(spoken)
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
    static let holeSize = CGSize(width: 76, height: 52) // domy-ignore: 插畫尺寸
    static let pebbleSize = CGSize(width: 34, height: 26) // domy-ignore: 插畫尺寸
    static let leafRatio: CGFloat = 30.0 / 46.0

    /// 石頭的顏色，淺深同一顆
    private static let stone = Theme.hex(0xB9B4C4) // domy-ignore: 插畫色

    var body: some View {
        if trace == .hole {
            Image("Home-Books")
                .resizable()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            drawn
        }
    }

    private var drawn: some View {
        let garden = Theme.garden(scheme) // domy-garden: 窗台上的小東西是插畫
        let leaf: Color = garden.leaf // domy-garden: 葉子
        let vein: Color = garden.leafDark // domy-garden: 葉脈
        return Canvas { context, size in
            var g: GraphicsContext = context
            switch trace {
            case .pebble:
                g.scaleBy(x: size.width / 40, y: size.height / 30)
                SlimeTraceMark.pebble(g)
            case .leaf:
                g.scaleBy(x: size.width / 46, y: size.height / 30)
                SlimeTraceMark.leaf(g, blade: leaf, vein: vein)
            case .hole, .mud:
                break
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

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
    /// 還沒做的時候畫這一種痕跡（平常是用習慣編號加日期算的，指定不了）
    case trace(SlimeTrace)
    /// 今天這一次剛好學會動作：卡一直開著，牠停在動作做到一半
    case learned
    /// 今天這一次剛好長出特徵：卡一直開著
    case sprouted
    /// 按了「出去玩」、瞄準中：窗戶打開，木櫃上的按鈕變「先不要」
    case aim
    /// 瞄準中拉著彈弓：手指拖了多少
    case pull(dx: Double, dy: Double)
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
