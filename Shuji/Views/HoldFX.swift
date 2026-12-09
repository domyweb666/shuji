import SwiftUI

/// 按住地瓜的特效（多米 2026-12-09 給的參考影片）。
/// 按著：塵點和短光條往地瓜聚，肚子裡烤出橘黃，快滿的時候微微發抖。
/// 按滿那一下：色塊閃三格變成一圈往外擴、光束射出去、碎屑飛開，0.6 秒收完。
/// 全部是時間的函數，沒有狀態。算式跟 `docs/按住特效原型.html` 同一組
/// （這台沒有 Swift 編譯器，樣子是在原型調的），改一邊要改另一邊。
/// 座標原點在地瓜中心，單位是點。
enum HoldFX {
    /// 外圈橢圓的半徑
    static let rx = Double(PotatoBody<EmptyView>.ringSize.width / 2)
    static let ry = Double(PotatoBody<EmptyView>.ringSize.height / 2)
    /// 炸開多久收完
    static let burstDuration: TimeInterval = 0.6
    /// 特效畫布：比地瓜的位子大，光束和碎屑才飛得出去
    static let canvasSize = CGSize(width: 440, height: 440)

    struct Palette {
        let ring: Color
        let core: Color
        let flesh: Color
        let bright: Color
    }

    static func palette(_ scheme: ColorScheme) -> Palette {
        Palette(ring: Theme.potatoRing(scheme), core: Theme.bakedCore, flesh: Theme.bakedFlesh, bright: Theme.bright)
    }

    // MARK: 算式

    /// 固定的亂數：同一組 (i, k) 永遠同一個值，粒子才不用存狀態
    static func rnd(_ i: Int, _ k: Int) -> Double {
        let x = sin(Double(i) * 127.1 + Double(k) * 311.7) * 43758.5453
        return x - x.rounded(.down)
    }

    static func clamp01(_ x: Double) -> Double { max(0, min(1, x)) }

    static func easeOut(_ x: Double) -> Double {
        let y = 1 - clamp01(x)
        return 1 - y * y * y
    }

    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

    /// 外圈再往外 d 點、角度 a 的位置
    static func onRing(_ a: Double, _ d: Double) -> CGPoint {
        CGPoint(x: cos(a) * (rx + d), y: sin(a) * (ry + d))
    }

    private static func ellipse(_ w: Double, _ h: Double) -> CGRect {
        CGRect(x: -w, y: -h, width: w * 2, height: h * 2)
    }

    /// 「按住」兩個字什麼時候淡掉（肚子烤黃之後白字看不清楚）
    static func labelOpacity(_ p: Double) -> Double { 1 - clamp01((p - 0.1) / 0.35) }

    /// 按到後面地瓜微微發抖
    static func tremble(p: Double, clock: Double) -> CGSize {
        let amp = 1.6 * clamp01((p - 0.55) / 0.45)
        return CGSize(width: amp * sin(clock * 47), height: amp * cos(clock * 53))
    }

    // MARK: 按住的時候

    /// 塵點慢慢往地瓜聚、短光條一根一根射進來。p 越大越多、越長
    static func charge(_ g: inout GraphicsContext, p: Double, clock: Double, c: Palette) {
        guard p > 0.001 else { return }
        // 塵點
        for j in 0..<16 {
            let period = 1.1 + 0.9 * rnd(j, 11)
            let ph = clock / period + rnd(j, 12)
            let whole = ph.rounded(.down)
            let cyc = Int(whole)
            let u = ph - whole
            let a = 2 * Double.pi * rnd(j * 17 + cyc, 13) + 0.6 * u
            let d = lerp(110 - 40 * rnd(j, 14), 14, u * u)
            let r = 1.2 + 1.6 * rnd(j, 15)
            let alpha = 0.6 * sin(Double.pi * u) * clamp01(p * 4)
            let pt = onRing(a, d)
            let color: Color = j % 3 == 0 ? c.core : c.ring
            let dot = CGRect(x: Double(pt.x) - r, y: Double(pt.y) - r, width: r * 2, height: r * 2)
            g.fill(Path(ellipseIn: dot), with: .color(color.opacity(alpha)))
        }
        // 光條
        let n = 12
        let width = CGFloat(2 + 1.5 * p)
        for i in 0..<n {
            let gate = 0.04 + 0.5 * Double(i) / Double(n)
            guard p > gate else { continue }
            let period = 0.42 + 0.3 * rnd(i, 1)
            let ph = clock / period + rnd(i, 2)
            let whole = ph.rounded(.down)
            let cyc = Int(whole)
            let u = ph - whole
            let a = 2 * Double.pi * rnd(i * 31 + cyc, 3)
            let d = lerp(52 + 30 * rnd(i + cyc, 4), 5, u * u)
            let len = (6 + 14 * p) * (0.6 + 0.8 * rnd(i, 5)) * (1 - 0.5 * u)
            let alpha = pow(max(0, sin(Double.pi * u)), 0.7) * clamp01((p - gate) * 8)
            var line = Path()
            line.move(to: onRing(a, d))
            line.addLine(to: onRing(a, d + len))
            let color: Color = i % 4 == 1 ? c.core : c.ring
            g.stroke(line, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    // MARK: 按滿那一下

    /// tb 是按滿後過了幾秒。減少動態時只有一圈原地淡掉
    static func burst(_ g: inout GraphicsContext, tb: Double, c: Palette, reduceMotion: Bool) {
        guard tb >= 0, tb < burstDuration else { return }
        if reduceMotion {
            let alpha = 0.8 * (1 - tb / burstDuration)
            g.stroke(Path(ellipseIn: ellipse(rx + 8, ry + 8)), with: .color(c.ring.opacity(alpha)), lineWidth: 6)
            return
        }
        // 色塊：先實心，再從中間挖洞變成一圈
        let outer = lerp(6, 70, easeOut(tb / 0.45))
        let hole = tb < 0.1 ? 0 : 0.96 * easeOut((tb - 0.1) / 0.3)
        let fade = tb < 0.3 ? 1 : 1 - clamp01((tb - 0.3) / 0.25)
        let flash: Color
        if tb < 0.06 { flash = c.ring } else if tb < 0.12 { flash = c.core } else if tb < 0.2 { flash = c.bright } else { flash = c.ring }
        var disc = Path(ellipseIn: ellipse(rx + outer, ry + outer))
        if hole > 0 { disc.addEllipse(in: ellipse((rx + outer) * hole, (ry + outer) * hole)) }
        g.fill(disc, with: .color(flash.opacity(fade)), style: FillStyle(eoFill: true))
        // 光束：裡窄外寬的楔形
        let k = clamp01(tb / 0.35)
        if k < 1 {
            let beams = 10
            for i in 0..<beams {
                let a = 2 * Double.pi * (Double(i) + 0.6 * rnd(i, 7)) / Double(beams)
                let d0 = 10 + 190 * easeOut(k) * (0.7 + 0.6 * rnd(i, 8))
                let len = 70 * (1 - k) + 8
                let w = (12 * (1 - k) + 2) * (0.6 + 0.8 * rnd(i, 9))
                let p0 = onRing(a, d0)
                let p1 = onRing(a, d0 + len)
                let dx = Double(p1.x - p0.x)
                let dy = Double(p1.y - p0.y)
                let length = max(1, (dx * dx + dy * dy).squareRoot())
                let nx = -dy / length
                let ny = dx / length
                var wedge = Path()
                wedge.move(to: CGPoint(x: Double(p0.x) + nx * 1.5, y: Double(p0.y) + ny * 1.5))
                wedge.addLine(to: CGPoint(x: Double(p1.x) + nx * w, y: Double(p1.y) + ny * w))
                wedge.addLine(to: CGPoint(x: Double(p1.x) - nx * w, y: Double(p1.y) - ny * w))
                wedge.addLine(to: CGPoint(x: Double(p0.x) - nx * 1.5, y: Double(p0.y) - ny * 1.5))
                wedge.closeSubpath()
                let color: Color
                if i % 4 == 1 { color = c.core } else if i % 5 == 2 { color = c.bright } else { color = c.ring }
                g.fill(wedge, with: .color(color.opacity(1 - k * k)))
            }
        }
        // 碎屑
        let q = tb / burstDuration
        for j in 0..<14 {
            let a = 2 * Double.pi * rnd(j, 21)
            let d = 10 + (70 + 90 * rnd(j, 22)) * easeOut(q)
            let pt = onRing(a, d)
            let s = 2.5 + 3 * rnd(j, 23)
            let move = CGAffineTransform(translationX: pt.x, y: pt.y + CGFloat(90 * q * q)).rotated(by: CGFloat(a + q * 6))
            let chip = Path(CGRect(x: -s, y: -s, width: s * 2, height: s * 2)).applying(move)
            let color: Color
            if j % 3 == 0 { color = c.flesh } else if j % 3 == 1 { color = c.core } else { color = c.ring }
            g.fill(chip, with: .color(color.opacity(1 - q)))
        }
    }
}

/// 特效的畫布。疊在地瓜的位子上，比位子大，不佔版面、不擋手指、讀屏不唸
struct HoldFXCanvas: View {
    enum Layer {
        /// 按住的聚氣，墊在地瓜後面
        case charge
        /// 按滿的炸開，蓋在地瓜上面
        case burst
    }

    var layer: Layer
    /// 按到哪（0 到 1）
    var p: Double
    /// 一直在走的時間（秒），粒子照它動
    var clock: Double
    /// 按滿後過了幾秒；nil 是沒在炸
    var tb: Double?
    var reduceMotion: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { ctx, size in
            var g = ctx
            g.translateBy(x: size.width / 2, y: size.height / 2)
            let c = HoldFX.palette(scheme)
            switch layer {
            case .charge:
                if !reduceMotion { HoldFX.charge(&g, p: p, clock: clock, c: c) }
            case .burst:
                if let tb { HoldFX.burst(&g, tb: tb, c: c, reduceMotion: reduceMotion) }
            }
        }
        .frame(width: HoldFX.canvasSize.width, height: HoldFX.canvasSize.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
