import SwiftUI

// 手錶上的牠：簡化畫法，一團身體色塊加兩顆眼睛；蛋是一顆有斑點的蛋。
// 手機上的牠是圖（Shuji/Views/SlimeArt.swift），手錶先不帶圖，只照種類上色。
// ⚠️ 顏色抄自 SlimeArt.swift 的 SlimeShape（shell、lite、spot、ink），2026-12-27 改成沉穩低彩度那一組。那邊加了新的一隻或改了色，這裡要跟著改；
// 不認得的種類先用琥珀的顏色。

struct WatchSlimeLook {
    let body: Color
    let lite: Color
    let spot: Color
    let ink: Color

    static func of(_ kind: String) -> WatchSlimeLook { table[kind] ?? table["honey"]! }

    private static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    private static func make(_ body: UInt32, _ lite: UInt32, _ spot: UInt32, _ ink: UInt32) -> WatchSlimeLook {
        WatchSlimeLook(body: hex(body), lite: hex(lite), spot: hex(spot), ink: hex(ink))
    }

    private static let table: [String: WatchSlimeLook] = [
        "honey": make(0xBDA66D, 0xD9CFA6, 0x9A8451, 0x14161C),
        "mint": make(0x81A094, 0xB5CBC4, 0x657F75, 0x14161C),
        "taro": make(0x736B88, 0xAFA9BE, 0x595270, 0x14161C),
        "peach": make(0x9E7376, 0xC9B0B3, 0x80595C, 0x14161C),
        "xiancao": make(0x56504B, 0x726B65, 0x8A847E, 0xE9E2D4),
        "tangyuan": make(0xEFECE9, 0xFAF9F7, 0xA39F9B, 0x14161C),
        "diedou": make(0x58668C, 0x8B9BBD, 0x414E70, 0x14161C),
        "qishui": make(0xAFCAD1, 0xD3E3E5, 0x86A3AC, 0x14161C),
        "buding": make(0xD1C593, 0xE6E1BF, 0x9B7659, 0x14161C),
        "zhennai": make(0xA48E77, 0xC9BFAB, 0x3A2A20, 0x14161C),
    ]
}

/// 牠或牠的蛋。給多大的位子就照比例縮進去。happy：今天做了，眼睛彎彎的
struct WatchSlimeView: View {
    var look: WatchSlimeLook
    var egg: Bool
    var happy: Bool

    /// 寬／高。牠扁一點，蛋高一點
    private var aspect: CGFloat { egg ? 0.8 : 1.18 }

    var body: some View {
        Canvas { ctx, size in
            let w: CGFloat = size.width
            let h: CGFloat = size.height
            let shape: Path = egg ? WatchSlimeView.eggPath(w, h) : WatchSlimeView.bodyPath(w, h)
            let round = Gradient(stops: [.init(color: look.lite, location: 0), .init(color: look.body, location: 0.6)])
            ctx.fill(shape, with: .radialGradient(round, center: CGPoint(x: w * 0.38, y: h * 0.3),
                                                  startRadius: 0, endRadius: w * 0.75))
            // 黑曜石是深色的，手錶底是黑的，描一圈淡邊才看得到輪廓
            ctx.stroke(shape, with: .color(Color.white.opacity(0.35)), lineWidth: 1)
            if egg {
                var inside: GraphicsContext = ctx
                inside.clip(to: shape)
                for s in WatchSlimeView.spots {
                    let r: CGFloat = w * s[2]
                    let spot = Path(ellipseIn: CGRect(x: w * s[0] - r, y: h * s[1] - r, width: r * 2, height: r * 2))
                    inside.fill(spot, with: .color(look.spot.opacity(0.8)))
                }
                return
            }
            // 2026-12-27 收斂可愛：眼睛縮成原本的八成（原 0.055、0.095），跟手機上的一樣
            let rx: CGFloat = w * 0.044
            let ry: CGFloat = h * 0.076
            let eyes: [CGFloat] = [0.36, 0.64]
            for x in eyes {
                let cx: CGFloat = w * x
                let cy: CGFloat = h * 0.56
                if happy {
                    var lid = Path()
                    lid.move(to: CGPoint(x: cx - rx * 1.4, y: cy + ry * 0.3))
                    lid.addQuadCurve(to: CGPoint(x: cx + rx * 1.4, y: cy + ry * 0.3),
                                     control: CGPoint(x: cx, y: cy - ry * 1.1))
                    ctx.stroke(lid, with: .color(look.ink), style: StrokeStyle(lineWidth: w * 0.035, lineCap: .round))
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: rx * 2, height: ry * 2)),
                             with: .color(look.ink))
                    let d: CGFloat = rx * 0.4
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - rx * 0.4 - d, y: cy - ry * 0.45 - d, width: d * 2, height: d * 2)),
                             with: .color(Color.white.opacity(0.92)))
                }
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .accessibilityHidden(true)
    }

    /// 斑點：x、y（占寬高的比例）、半徑（占寬的比例）
    private static let spots: [[CGFloat]] = [
        [0.34, 0.38, 0.11], [0.68, 0.30, 0.07], [0.70, 0.62, 0.12], [0.40, 0.72, 0.08], [0.22, 0.60, 0.06],
    ]

    /// 一團：上面圓、下面寬，底是平的弧
    private static func bodyPath(_ w: CGFloat, _ h: CGFloat) -> Path {
        var p = Path()
        let inset: CGFloat = 1
        let l: CGFloat = inset
        let r: CGFloat = w - inset
        let t: CGFloat = inset
        let b: CGFloat = h - inset
        let mid: CGFloat = w / 2
        let waist: CGFloat = t + (b - t) * 0.66
        p.move(to: CGPoint(x: mid, y: t))
        p.addCurve(to: CGPoint(x: r, y: waist), control1: CGPoint(x: mid + (r - mid) * 0.62, y: t),
                   control2: CGPoint(x: r, y: t + (b - t) * 0.30))
        p.addCurve(to: CGPoint(x: mid, y: b), control1: CGPoint(x: r, y: b - (b - t) * 0.06),
                   control2: CGPoint(x: mid + (r - mid) * 0.72, y: b))
        p.addCurve(to: CGPoint(x: l, y: waist), control1: CGPoint(x: mid - (mid - l) * 0.72, y: b),
                   control2: CGPoint(x: l, y: b - (b - t) * 0.06))
        p.addCurve(to: CGPoint(x: mid, y: t), control1: CGPoint(x: l, y: t + (b - t) * 0.30),
                   control2: CGPoint(x: mid - (mid - l) * 0.62, y: t))
        p.closeSubpath()
        return p
    }

    /// 蛋：上尖下圓
    private static func eggPath(_ w: CGFloat, _ h: CGFloat) -> Path {
        var p = Path()
        let inset: CGFloat = 1
        let l: CGFloat = inset
        let r: CGFloat = w - inset
        let t: CGFloat = inset
        let b: CGFloat = h - inset
        let mid: CGFloat = w / 2
        let belly: CGFloat = t + (b - t) * 0.63
        p.move(to: CGPoint(x: mid, y: t))
        p.addCurve(to: CGPoint(x: r, y: belly), control1: CGPoint(x: mid + (r - mid) * 0.72, y: t),
                   control2: CGPoint(x: r, y: t + (b - t) * 0.44))
        p.addCurve(to: CGPoint(x: mid, y: b), control1: CGPoint(x: r, y: b - (b - t) * 0.10),
                   control2: CGPoint(x: mid + (r - mid) * 0.60, y: b))
        p.addCurve(to: CGPoint(x: l, y: belly), control1: CGPoint(x: mid - (mid - l) * 0.60, y: b),
                   control2: CGPoint(x: l, y: b - (b - t) * 0.10))
        p.addCurve(to: CGPoint(x: mid, y: t), control1: CGPoint(x: l, y: t + (b - t) * 0.44),
                   control2: CGPoint(x: mid - (mid - l) * 0.72, y: t))
        p.closeSubpath()
        return p
    }
}
