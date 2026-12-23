import SwiftUI

/// 按住長按鈕的特效（多米 2026-12-09 給的參考影片；2026-12-23 介面重新規劃從地瓜搬到果凍滴上）。
/// 按著：塵點和短光條往按鈕上那滴果凍聚，果凍慢慢脹大，快滿的時候微微發抖。
/// 按滿那一下：色塊閃三格變成一圈往外擴、光束射出去、碎屑飛開，不到一秒收完。
/// 強弱有三組數字（Tune），app 用哪一組改 `tune` 那一行。
/// 全部是時間的函數，沒有狀態。算式跟 `docs/按住特效原型.html` 同一組
/// （這台沒有 Swift 編譯器，樣子是在原型調的），改一邊要改另一邊。原型還是地瓜那一圈的半徑，這裡換成果凍滴的。
/// 座標原點在果凍滴中心，單位是點。
enum HoldFX {
    /// 果凍滴外面那一圈的半徑：光條和塵點聚到這一圈上，炸開也從這裡擴出去
    static let rx = Double(HomeSize.dropInButton) * 0.5 + 6
    static let ry = Double(HomeSize.dropInButton) * 0.45 + 6
    /// 特效畫布：比按鈕大很多，光束和碎屑才飛得出去。只有按著和炸開的時候才存在
    /// 高度要夠：全開的光束往上飛得遠，畫布太矮會被切出一條線
    static let canvasSize = CGSize(width: 440, height: 1100)

    /// 強度。三組數字對原型的 TUNE，名字也一樣
    struct Tune {
        /// 光條幾根、長度倍數、粗細倍數、從多遠射進來、用不用純白
        var sparks: Int
        var sparkLen: Double
        var sparkW: Double
        var sparkFar: Double
        var white: Bool
        /// 塵點幾顆
        var dust: Int
        /// 發抖幾點、脹大多少、最後兩成再多脹多少
        var shake: Double
        var swell: Double
        var over: Double
        /// 光束幾道、飛多遠、多長、多寬
        var beams: Int
        var beamGo: Double
        var beamLen: Double
        var beamW: Double
        /// 色塊擴多大
        var disc: Double
        /// 碎屑幾片、飛多遠的倍數
        var chips: Int
        var chipGo: Double
        /// 以果凍滴為中心閃一團白，中心多濃（0 是不閃）
        var flash: Double
        /// 炸開幾秒收完
        var burst: Double

        static let calm = Tune(sparks: 12, sparkLen: 1, sparkW: 1, sparkFar: 1, white: false, dust: 16,
                               shake: 1.6, swell: 0.08, over: 0,
                               beams: 10, beamGo: 190, beamLen: 70, beamW: 12, disc: 70,
                               chips: 14, chipGo: 1, flash: 0, burst: 0.6)
        static let bold = Tune(sparks: 18, sparkLen: 1.7, sparkW: 1.4, sparkFar: 1.3, white: true, dust: 24,
                               shake: 2.4, swell: 0.1, over: 0.08,
                               beams: 14, beamGo: 260, beamLen: 130, beamW: 22, disc: 100,
                               chips: 24, chipGo: 1.4, flash: 0, burst: 0.7)
        static let wild = Tune(sparks: 26, sparkLen: 2.4, sparkW: 1.8, sparkFar: 1.6, white: true, dust: 34,
                               shake: 3.2, swell: 0.12, over: 0.14,
                               beams: 18, beamGo: 340, beamLen: 200, beamW: 34, disc: 140,
                               chips: 40, chipGo: 1.9, flash: 0.35, burst: 0.8)
    }

    /// app 現在用的強度（多米 2026-12-09 選全開）
    static let tune = Tune.wild
    /// 炸開多久收完
    static var burstDuration: TimeInterval { tune.burst }
    /// 閃白那一團的半徑
    static let flashRadius: Double = 340

    struct Palette {
        let ring: Color
        let core: Color
        let flesh: Color
        let bright: Color
    }

    /// 顏色跟著這隻史萊姆的果凍：jelly 是牠的亮色、lite 是亮面。木櫃上再混一點 cream
    static func palette(jelly: Color, lite: Color) -> Palette {
        Palette(ring: jelly, core: lite, flesh: Theme.cream, bright: Theme.bright)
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

    /// 舊的那顆地瓜上「按住」兩個字什麼時候淡掉。長按鈕不用了，先留著
    static func labelOpacity(_ p: Double) -> Double { 1 - clamp01((p - 0.1) / 0.35) }

    /// 按到 p 的時候果凍滴脹多大（最後兩成多脹一點，像快撐破）
    static func swell(_ p: Double) -> Double {
        let o = clamp01((p - 0.8) / 0.2)
        return 1 + tune.swell * p + tune.over * o * o
    }

    /// 按到後面果凍滴微微發抖
    static func tremble(p: Double, clock: Double) -> CGSize {
        let amp = tune.shake * clamp01((p - 0.55) / 0.45)
        return CGSize(width: amp * sin(clock * 47), height: amp * cos(clock * 53))
    }

    // MARK: 按住的時候

    /// 塵點慢慢往果凍滴聚、短光條一根一根射進來。p 越大越多、越長
    static func charge(_ g: inout GraphicsContext, p: Double, clock: Double, c: Palette) {
        guard p > 0.001 else { return }
        let k = tune
        // 塵點
        for j in 0..<k.dust {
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
        let n = k.sparks
        let width = CGFloat((2 + 1.5 * p) * k.sparkW)
        let white: Color = k.white ? .white : c.ring
        for i in 0..<n {
            let gate = 0.04 + 0.5 * Double(i) / Double(n)
            guard p > gate else { continue }
            let period = 0.42 + 0.3 * rnd(i, 1)
            let ph = clock / period + rnd(i, 2)
            let whole = ph.rounded(.down)
            let cyc = Int(whole)
            let u = ph - whole
            let a = 2 * Double.pi * rnd(i * 31 + cyc, 3)
            let d = lerp((52 + 30 * rnd(i + cyc, 4)) * k.sparkFar, 5, u * u)
            let len = (6 + 14 * p) * (0.6 + 0.8 * rnd(i, 5)) * (1 - 0.5 * u) * k.sparkLen
            let alpha = pow(max(0, sin(Double.pi * u)), 0.7) * clamp01((p - gate) * 8)
            var line = Path()
            line.move(to: onRing(a, d))
            line.addLine(to: onRing(a, d + len))
            let color: Color = i % 4 == 1 ? c.core : white
            g.stroke(line, with: .color(color.opacity(alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    // MARK: 按滿那一下

    /// tb 是按滿後過了幾秒。減少動態時只有一圈原地淡掉
    static func burst(_ g: inout GraphicsContext, tb: Double, c: Palette, reduceMotion: Bool) {
        let k = tune
        guard tb >= 0, tb < k.burst else { return }
        if reduceMotion {
            let alpha = 0.8 * (1 - tb / k.burst)
            g.stroke(Path(ellipseIn: ellipse(rx + 8, ry + 8)), with: .color(c.ring.opacity(alpha)), lineWidth: 6)
            return
        }
        // 以果凍滴為中心閃一團白，往外淡掉（只有全開有）。不整塊塗滿，畫布邊才不會露出來
        if k.flash > 0, tb < 0.12 {
            let alpha = k.flash * (1 - tb / 0.12)
            let glow = Gradient(colors: [Color.white.opacity(alpha), Color.white.opacity(0)])
            g.fill(Path(ellipseIn: ellipse(flashRadius, flashRadius)),
                   with: .radialGradient(glow, center: .zero, startRadius: 0, endRadius: CGFloat(flashRadius)))
        }
        // 色塊：先實心，再從中間挖洞變成一圈
        let outer = lerp(6, k.disc, easeOut(tb / 0.45))
        let hole = tb < 0.1 ? 0 : 0.96 * easeOut((tb - 0.1) / 0.3)
        let fade = tb < 0.3 ? 1 : 1 - clamp01((tb - 0.3) / 0.25)
        let flash: Color
        if tb < 0.06 { flash = c.ring } else if tb < 0.12 { flash = c.core } else if tb < 0.2 { flash = c.bright } else { flash = c.ring }
        var disc = Path(ellipseIn: ellipse(rx + outer, ry + outer))
        if hole > 0 { disc.addEllipse(in: ellipse((rx + outer) * hole, (ry + outer) * hole)) }
        g.fill(disc, with: .color(flash.opacity(fade)), style: FillStyle(eoFill: true))
        // 光束：裡窄外寬的楔形
        let bk = clamp01(tb / (0.35 * k.burst / 0.6))
        if bk < 1 {
            let beams = k.beams
            for i in 0..<beams {
                let a = 2 * Double.pi * (Double(i) + 0.6 * rnd(i, 7)) / Double(beams)
                let d0 = 10 + k.beamGo * easeOut(bk) * (0.7 + 0.6 * rnd(i, 8))
                let len = k.beamLen * (1 - bk) + 8
                let w = (k.beamW * (1 - bk) + 2) * (0.6 + 0.8 * rnd(i, 9))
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
                g.fill(wedge, with: .color(color.opacity(1 - bk * bk)))
            }
        }
        // 碎屑
        let q = tb / k.burst
        for j in 0..<k.chips {
            let a = 2 * Double.pi * rnd(j, 21)
            let d = 10 + (70 + 90 * rnd(j, 22)) * k.chipGo * easeOut(q)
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

/// 特效的畫布。中心對準按鈕上的果凍滴，比按鈕大，不佔版面、不擋手指、讀屏不唸
struct HoldFXCanvas: View {
    enum Layer {
        /// 按住的聚氣
        case charge
        /// 按滿的炸開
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
    /// 這隻史萊姆的果凍色、亮面色
    var jelly: Color
    var lite: Color

    var body: some View {
        Canvas { ctx, size in
            var g = ctx
            g.translateBy(x: size.width / 2, y: size.height / 2)
            let c = HoldFX.palette(jelly: jelly, lite: lite)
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
