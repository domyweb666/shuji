import SwiftUI
import UIKit
import WidgetKit

// 小工具上的那一隻（docs/史萊姆-不無聊五樣-規格.md 第三節）。
// 畫牠只有 WidgetSlimeView 這一個入口：主畫面小／中、中尺寸的一列、鎖定畫面圓形、待機模式都叫它。
// 之後牠身上要帶穿戴（完整版第 4 項），加在 WidgetSlimeView 裡就全部都有。
// 鎖定畫面、待機模式夜間紅光（widgetRenderingMode 不是 fullColor）它自己改成只畫輪廓，外面不用管。
// 身體是圖（ShujiWidget/Assets.xcassets 的 Slime-<id>，app 那張縮成寬 450，tools/slime/calm.py 一起輸出），眼睛和蛋由這裡畫。
//
// ⚠️ 這裡的表和畫法是 Shuji/Views/SlimeArt.swift（SlimeShape、SlimeDraw.eyes、SlimeDraw.egg）抄過來的最小一份：
// 小工具編不到 app 的檔。那邊改了眼睛位置、大小、顏色、蛋的樣子，或換了圖，這裡要跟著改（圖也要重新複製）。
// 小工具不畫的：體型大小（一律畫滿）、花紋、配件、草帽、時段的光、眼皮垂多少。

/// 一隻的尺寸和顏色，數字照抄 SlimeArt.swift 的 SlimeShape。位置都是圖寬高的比例
struct WidgetSlimeShape {
    /// 圖高／圖寬
    let ratio: Double
    let eyes: [CGPoint]
    let eyeSize: Double
    /// 身體半徑占圖寬多少
    let radius: Double
    /// 身體下緣
    let bottom: Double
    let ink: Color
    // 蛋殼、斑點、亮面
    let shell: Color
    let spot: Color
    let lite: Color

    /// 小的小工具上牠最寬、最高多少；中的最寬多少（畫板 Fun-Widget：96 與 110）
    static let small: CGFloat = 96 // domy-ignore: 插畫尺寸
    static let smallTall: CGFloat = 90 // domy-ignore: 插畫尺寸
    static let medium: CGFloat = 110 // domy-ignore: 插畫尺寸

    /// kind 是 SlimeKind 的 rawValue。不認得的（新版 app 加了新的一隻）是 nil，小工具就照舊只有字
    static func of(_ kind: String) -> WidgetSlimeShape? { table[kind] }

    private static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private static func hex(_ value: UInt32) -> Color { Color(uiColor: UIColor(domyHex: value)) }

    private static let table: [String: WidgetSlimeShape] = [
        "honey": WidgetSlimeShape(
            ratio: 804.0 / 904, eyes: [p(0.373, 0.515), p(0.622, 0.515)], eyeSize: 1, radius: 0.470, bottom: 0.971,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0xBDA66D), spot: hex(0x9A8451), lite: hex(0xD9CFA6)), // domy-ignore: 插畫色
        "mint": WidgetSlimeShape(
            ratio: 768.0 / 954, eyes: [p(0.298, 0.526), p(0.547, 0.494)], eyeSize: 0.95, radius: 0.445, bottom: 0.970,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0x81A094), spot: hex(0x657F75), lite: hex(0xB5CBC4)), // domy-ignore: 插畫色
        "taro": WidgetSlimeShape(
            ratio: 770.0 / 950, eyes: [p(0.334, 0.529), p(0.573, 0.516)], eyeSize: 0.88, radius: 0.447, bottom: 0.970,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0x736B88), spot: hex(0x595270), lite: hex(0xAFA9BE)), // domy-ignore: 插畫色
        "peach": WidgetSlimeShape(
            ratio: 790.0 / 974, eyes: [p(0.367, 0.499), p(0.604, 0.506)], eyeSize: 1.1, radius: 0.436, bottom: 0.971,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0x9E7376), spot: hex(0x80595C), lite: hex(0xC9B0B3)), // domy-ignore: 插畫色
        "xiancao": WidgetSlimeShape(
            ratio: 844.0 / 930, eyes: [p(0.409, 0.494), p(0.658, 0.482)], eyeSize: 0.8, radius: 0.456, bottom: 0.973,
            ink: hex(0xE9E2D4), // domy-ignore: 插畫色
            shell: hex(0x56504B), spot: hex(0x8A847E), lite: hex(0x726B65)), // domy-ignore: 插畫色
        "tangyuan": WidgetSlimeShape(
            ratio: 844.0 / 800, eyes: [p(0.361, 0.529), p(0.603, 0.564)], eyeSize: 1.15, radius: 0.489, bottom: 0.975,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0xEFECE9), spot: hex(0xA39F9B), lite: hex(0xFAF9F7)), // domy-ignore: 插畫色
        "diedou": WidgetSlimeShape(
            ratio: 806.0 / 952, eyes: [p(0.453, 0.515), p(0.694, 0.529)], eyeSize: 0.9, radius: 0.446, bottom: 0.971,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0x58668C), spot: hex(0x414E70), lite: hex(0x8B9BBD)), // domy-ignore: 插畫色
        "qishui": WidgetSlimeShape(
            ratio: 760.0 / 966, eyes: [p(0.444, 0.502), p(0.686, 0.503)], eyeSize: 1, radius: 0.439, bottom: 0.970,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0xAFCAD1), spot: hex(0x86A3AC), lite: hex(0xD3E3E5)), // domy-ignore: 插畫色
        "buding": WidgetSlimeShape(
            ratio: 786.0 / 936, eyes: [p(0.359, 0.462), p(0.596, 0.479)], eyeSize: 1.1, radius: 0.453, bottom: 0.971,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0xD1C593), spot: hex(0x9B7659), lite: hex(0xE6E1BF)), // domy-ignore: 插畫色
        "zhennai": WidgetSlimeShape(
            ratio: 832.0 / 886, eyes: [p(0.340, 0.522), p(0.591, 0.521)], eyeSize: 1, radius: 0.479, bottom: 0.972,
            ink: hex(0x14161C), // domy-ignore: 插畫色
            shell: hex(0xA48E77), spot: hex(0x3A2A20), lite: hex(0xC9BFAB)), // domy-ignore: 插畫色
    ]
}

/// 牠或牠的蛋。不會動（小工具是一張靜態的畫）。給多大的位子就照比例縮進去，
/// 外面用 .frame(maxWidth:maxHeight:) 限制最大多大。讀屏由外面整個小工具一起念，這裡不念
struct WidgetSlimeView: View {
    var shape: WidgetSlimeShape
    /// SlimeKind 的 rawValue，圖檔名用
    var kind: String
    var egg: Bool
    /// 今天做了：眼睛彎彎閉著
    var asleep: Bool
    /// 牠戴的（完整版的穿戴，WidgetWear.swift）。沒戴、沒買是 nil。蛋和只有輪廓的模式不畫
    var wear: WidgetWear? = nil
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var mode

    private var dark: Bool { scheme == .dark }
    /// 鎖定畫面（vibrant）、待機模式夜間紅光、iOS 18 著色的主畫面（accented）：顏色會被系統抽掉，牠只留輪廓和眼睛
    private var outline: Bool { mode != .fullColor }
    /// 圖寬／圖高
    private var aspect: CGFloat { CGFloat(1 / shape.ratio) }
    private var shade: Color { Color(uiColor: UIColor(domyHex: 0x46281C)) } // domy-ignore: 插畫色

    @ViewBuilder
    var body: some View {
        if outline {
            lineFigure
                .accessibilityHidden(true)
        } else {
            figure
                // 大理石在白底、黑曜石在深色底都要看得到邊（照 SlimeArt.swift 的 SlimeHalo，寬 96 時的大小）
                .shadow(color: dark ? Color.white.opacity(0.32) : shade.opacity(0.26),
                        radius: dark ? 1.5 : 2.3, x: 0, y: dark ? 0 : 1) // domy-ignore: 插畫的影子
                .accessibilityHidden(true)
        }
    }

    /// 只有輪廓：身體的圖當模子，往八個方向各印一次再把中間挖掉，剩一圈線；眼睛照畫。蛋是描殼的邊
    private var lineFigure: some View {
        Canvas { ctx, size in
            // 線多粗：圖寬的 3.5%
            let w: CGFloat = size.width * 0.035
            let box = CGRect(x: w, y: w, width: size.width - w * 2, height: size.height - w * 2)
            var g: GraphicsContext = ctx
            g.translateBy(x: w, y: w)
            let unit: CGFloat = box.width / 100
            g.scaleBy(x: unit, y: unit)
            if egg {
                WidgetSlimeDraw.eggLine(g, shape: shape, width: 3.5)
                return
            }
            var stamp: GraphicsContext.ResolvedImage = ctx.resolve(Image("Slime-\(kind)").renderingMode(.template))
            stamp.shading = .color(Color.white)
            ctx.drawLayer { layer in
                for step in 0..<8 {
                    let turn: Double = Double(step) * Double.pi / 4
                    layer.draw(stamp, in: box.offsetBy(dx: CGFloat(cos(turn)) * w, dy: CGFloat(sin(turn)) * w))
                }
                layer.blendMode = .destinationOut
                // 身體是半透明的果凍，挖三次才挖得乾淨
                for _ in 0..<3 { layer.draw(stamp, in: box) }
            }
            WidgetSlimeDraw.eyes(g, shape: shape, asleep: asleep, ink: Color.white)
        }
        .aspectRatio(aspect, contentMode: .fit)
    }

    @ViewBuilder
    private var figure: some View {
        if egg {
            Canvas { ctx, size in
                var g: GraphicsContext = ctx
                let unit: CGFloat = size.width / 100
                g.scaleBy(x: unit, y: unit)
                WidgetSlimeDraw.egg(&g, shape: shape)
            }
            .aspectRatio(aspect, contentMode: .fit)
        } else {
            Image("Slime-\(kind)")
                .resizable()
                .interpolation(.high)
                .aspectRatio(aspect, contentMode: .fit)
                .overlay {
                    Canvas { ctx, size in
                        var g: GraphicsContext = ctx
                        let unit: CGFloat = size.width / 100
                        g.scaleBy(x: unit, y: unit)
                        WidgetSlimeDraw.eyes(g, shape: shape, asleep: asleep)
                    }
                }
                .overlay {
                    if let wear, !wear.isEmpty { WidgetWearLayer(wear: wear, kind: kind, shape: shape) }
                }
                // 戴著帽子或頭上的小東西會高出牠的圖：整隻縮一點、腳不動，才不會被小工具的邊切掉
                .scaleEffect(wear?.onTop == true ? 0.8 : 1, anchor: .bottom) // domy-ignore: 插畫位置
        }
    }
}

/// 每一筆怎麼畫。座標單位是「身體寬的 1/100」，原點在圖的左上角。照抄 SlimeArt.swift 的 SlimeDraw
private enum WidgetSlimeDraw {
    // MARK: 眼睛

    /// 大小照捏捏史萊姆：半寬 S×0.056、半高 S×0.080、線寬 S×0.034。小工具上眼睛全開，不看有多自動
    /// 2026-12-27 收斂可愛：照 SlimeArt.swift 的 SlimeTune 縮小（眼睛 ×0.8、線 ×0.9、亮點 0.3），那邊改了這三個數字要跟著改
    private static let eyeScale: Double = 0.8
    private static let eyeLine: Double = 0.9
    private static let glint: Double = 0.3

    /// ink 有給（只畫輪廓時）：眼睛用這個顏色，不畫反光那一點
    static func eyes(_ gc: GraphicsContext, shape: WidgetSlimeShape, asleep: Bool, ink flat: Color? = nil) {
        let ink: Color = flat ?? shape.ink
        let s: Double = shape.radius * 100 * shape.eyeSize * 1.35
        let hw: Double = s * 0.056 * eyeScale
        let hh: Double = s * 0.080 * eyeScale
        let line = StrokeStyle(lineWidth: CGFloat(s * 0.034 * eyeLine), lineCap: .round)
        for eye in shape.eyes {
            var g: GraphicsContext = gc
            g.translateBy(x: eye.x * 100, y: eye.y * CGFloat(shape.ratio * 100))
            if asleep {
                var lid = Path()
                lid.move(to: pt(-hw * 1.35, -hh * 0.1))
                lid.addQuadCurve(to: pt(hw * 1.35, -hh * 0.1), control: pt(0, hh * 1.05))
                g.stroke(lid, with: .color(ink), style: line)
                continue
            }
            g.fill(oval(0, 0, hw, hh), with: .color(ink))
            if flat != nil { continue }
            let dot: Double = hw * glint
            g.fill(oval(-hw * 0.32, -hh * 0.4, dot, dot), with: .color(Color.white.opacity(0.92)))
        }
    }

    // MARK: 蛋

    private static let eggHalf: Double = 25
    private static let eggTall: Double = 62

    /// 斑點：x、離底多高（蛋高的比例）、半寬、半高、歪多少
    private static let eggSpots: [[Double]] = [
        [36, 0.66, 6, 5, -0.3], [61, 0.80, 4.4, 3.6, 0.4], [66, 0.46, 6.4, 5.4, 0.3], [47, 0.34, 4.4, 3.8, 0],
        [31, 0.30, 4.6, 5, 0.2], [59, 0.14, 5.6, 4.4, -0.2], [52, 0.58, 2.4, 2.1, 0],
    ]

    private static func eggShell(_ floor: Double) -> Path {
        let w: Double = eggHalf
        let h: Double = eggTall
        var p = Path()
        p.move(to: pt(50, floor - h))
        p.addCurve(to: pt(50 + w, floor - h * 0.37), control1: pt(50 + w * 0.72, floor - h), control2: pt(50 + w, floor - h * 0.56))
        p.addCurve(to: pt(50, floor), control1: pt(50 + w, floor - h * 0.1), control2: pt(50 + w * 0.6, floor))
        p.addCurve(to: pt(50 - w, floor - h * 0.37), control1: pt(50 - w * 0.6, floor), control2: pt(50 - w, floor - h * 0.1))
        p.addCurve(to: pt(50, floor - h), control1: pt(50 - w, floor - h * 0.56), control2: pt(50 - w * 0.72, floor - h))
        p.closeSubpath()
        return p
    }

    /// 只描蛋殼的邊（鎖定畫面、待機模式夜間）
    static func eggLine(_ gc: GraphicsContext, shape: WidgetSlimeShape, width: Double) {
        let floor: Double = shape.ratio * 100 * shape.bottom
        gc.stroke(eggShell(floor), with: .color(Color.white), style: StrokeStyle(lineWidth: CGFloat(width), lineJoin: .round))
    }

    static func egg(_ gc: inout GraphicsContext, shape: WidgetSlimeShape) {
        let floor: Double = shape.ratio * 100 * shape.bottom
        let shell: Path = eggShell(floor)
        let round = Gradient(stops: [.init(color: shape.lite, location: 0), .init(color: shape.shell, location: 0.55)])
        gc.fill(shell, with: .radialGradient(round, center: pt(44, floor - eggTall * 0.62), startRadius: 2, endRadius: 42))

        var inside: GraphicsContext = gc
        inside.clip(to: shell)
        for s in eggSpots {
            inside.fill(oval(s[0], floor - eggTall * s[1], s[2], s[3], turn: s[4]), with: .color(shape.spot.opacity(0.8)))
        }
        let shade = Color(uiColor: UIColor(domyHex: 0x46281C)) // domy-ignore: 插畫色
        let dusk = Gradient(colors: [shade.opacity(0), shade.opacity(0.2)])
        inside.fill(shell, with: .linearGradient(dusk, startPoint: pt(50, floor - eggTall * 0.45), endPoint: pt(50, floor)))
        gc.fill(oval(41, floor - eggTall * 0.82, 4.6, 2.4, turn: -0.6), with: .color(Color.white.opacity(0.55)))
    }

    // MARK: 小工具

    private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    /// 中心在 (x, y) 的橢圓，可以歪一點
    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, turn: Double = 0) -> Path {
        let flat = Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
        return flat.applying(CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)).rotated(by: CGFloat(turn)))
    }
}
