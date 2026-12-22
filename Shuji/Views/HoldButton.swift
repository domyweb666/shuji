import SwiftUI

/// 舊的那顆橫躺地瓜的尺寸與外觀（2026-12-22 今天頁換成 FeedDish 加 PotatoFood，這個今天頁不用了；
/// HoldFX 的特效還照它的外圈算，PotatoSkip、PotatoSeal 也還在，先留著）。
/// 造型是 B（多米 2026-11-26 換掉 D）：橫躺、長條彎身、一根細根往上，記好了縱切攤開冒煙。
/// 插畫座標照畫布（寬 380 高 400），地瓜身體中心在 (194, 222)，縮成 0.84 倍放進 264×196 的位子。
struct PotatoBody<Label: View>: View {
    var fill: Color
    /// 外圈跑到哪（0 到 1）
    var ring: CGFloat
    var ringColor: Color
    /// 記好了：1 是剝開，0 是原本的樣子
    var open: CGFloat = 0
    /// 剝開的那塊上面有打勾：紋路不畫
    var written = false
    /// 按住的時候肚子烤黃到哪（0 到 1）
    var heat: CGFloat = 0
    @ViewBuilder var label: Label
    @Environment(\.colorScheme) private var scheme

    /// 地瓜本體、外圈、整塊佔的大小（插畫，不走代號）
    static var bodySize: CGSize { CGSize(width: 222, height: 89) }
    static var ringSize: CGSize { CGSize(width: 252, height: 136) }
    static var frameSize: CGSize { CGSize(width: 264, height: 196) }
    /// 畫布比佔的位子高，上面多出來的給煙和細根
    private static var drawSize: CGSize { CGSize(width: 264, height: 260) }
    /// 跳過、放手這種不能按的狀態不畫外圈（PotatoSkip、PotatoSeal 用環境值關掉）
    @Environment(\.potatoTrackHidden) private var trackHidden

    var body: some View {
        let mud = Theme.garden(scheme).soilDeep
        ZStack {
            Group {
                PotatoRing(progress: 1)
                    // 外圈的底：不透明深土，疊在鬆土上才看得清（改版第 10 項，A 版）
                    .stroke(trackHidden ? Color.clear : Theme.garden(scheme).ring, lineWidth: Sz.heroRingWidth)
                PotatoRing(progress: ring)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: Sz.heroRingWidth * 2, lineCap: .round))
            }
            .frame(width: Self.ringSize.width, height: Self.ringSize.height)
            .opacity(1 - open)
            if open > 0.01 {
                SteamWisps(color: ringColor, active: open > 0.99)
                    .frame(width: Self.drawSize.width, height: Self.drawSize.height)
                    .opacity(open)
            }
            PotatoArt(open: true, fill: fill, rim: ringColor, mud: mud, written: written)
                .frame(width: Self.drawSize.width, height: Self.drawSize.height)
                .opacity(open)
            PotatoArt(open: false, fill: fill, rim: ringColor, mud: mud, written: written, heat: heat)
                .frame(width: Self.drawSize.width, height: Self.drawSize.height)
                .opacity(1 - open)
            label
        }
        .frame(width: Self.frameSize.width, height: Self.frameSize.height)
    }
}

/// B 的地瓜。open：縱切攤開、冒煙。竹籃、挖出來、付費頁的小地瓜（PotatoView）也用這個畫
struct PotatoArt: View {
    /// 深色的跳過、放手地瓜加一圈描邊，免得融進深土（PotatoSkip、PotatoSeal 用環境值傳進來）
    @Environment(\.potatoOutline) private var outline
    var open: Bool
    var fill: Color
    var rim: Color
    /// 留著給呼叫的地方傳，B 沒有泥
    var mud: Color
    var written: Bool
    /// 畫布縮放：土裡那顆是 0.84；nil 就照位子塞滿（給小地瓜用）
    var scale: CGFloat? = 0.84
    /// 整顆的時候肚子烤黃到哪（0 到 1），按住才有
    var heat: CGFloat = 0

    /// 地瓜身體中心（固定縮放時對準位子中心）
    static let center = CGPoint(x: 194, y: 222)
    /// 整顆含細根與鬚的範圍（畫布座標），塞滿時用
    static let whole = CGRect(x: 60, y: 104, width: 274, height: 182)
    /// 往上那根細根的根尖（畫布座標）。今天頁藤的根接到這裡，整顆、剝開都一樣（多米 2026-12-13：要連起來）
    static let rootTip = CGPoint(x: 150, y: 106)
    /// 土裡那顆（縮 0.84）的根尖，離地瓜位子中心多遠
    static var rootTipFromCenter: CGSize {
        CGSize(width: (rootTip.x - center.x) * 0.84, height: (rootTip.y - center.y) * 0.84)
    }

    /// 往上的那根細根，畫在身體後面（起點藏在身體裡）
    private func drawRoot(_ g: inout GraphicsContext) {
        var root = Path()
        root.move(to: CGPoint(x: 116, y: 182))
        root.addCurve(to: Self.rootTip, control1: CGPoint(x: 126, y: 150), control2: CGPoint(x: 152, y: 136))
        g.stroke(root, with: .color(rim.opacity(0.85)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    /// 畫布座標換到位子裡：回傳縮放和畫布中心要對到的點
    static func fit(_ size: CGSize, scale: CGFloat?) -> (s: CGFloat, anchor: CGPoint) {
        if let scale { return (scale, center) }
        let s = min(size.width / whole.width, size.height / whole.height)
        return (s, CGPoint(x: whole.midX, y: whole.midY))
    }

    var body: some View {
        Canvas { ctx, size in
            var g = ctx
            let (s, a) = Self.fit(size, scale: scale)
            g.translateBy(x: size.width / 2, y: size.height / 2)
            g.scaleBy(x: s, y: s)
            g.translateBy(x: -a.x, y: -a.y)
            if open { drawOpen(&g) } else { drawWhole(&g) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 每一條是 起點、控制點、終點
    private func quads(_ list: [[CGFloat]]) -> Path {
        var p = Path()
        for q in list {
            p.move(to: CGPoint(x: q[0], y: q[1]))
            p.addQuadCurve(to: CGPoint(x: q[4], y: q[5]), control: CGPoint(x: q[2], y: q[3]))
        }
        return p
    }

    private func drawWhole(_ g: inout GraphicsContext) {
        drawRoot(&g)
        g.fill(BShape.body, with: .color(fill))
        if heat > 0.001 {
            // 按住的熱：從肚子中間烤出來的橘黃，按滿剛好佔滿整顆（算式同 HoldFX 的原型）
            var h = g
            h.clip(to: BShape.body)
            h.fill(BShape.heat(150 * heat, 64 * heat), with: .color(Theme.bakedFlesh))
            h.fill(BShape.heat(104 * heat, 40 * heat), with: .color(Theme.bakedCore))
        }
        g.fill(BShape.shade, with: .color(.black.opacity(0.2)))
        var shine = Path()
        shine.move(to: CGPoint(x: 112, y: 184))
        shine.addCurve(to: CGPoint(x: 236, y: 186), control1: CGPoint(x: 140, y: 166), control2: CGPoint(x: 200, y: 164))
        g.stroke(shine, with: .color(.white.opacity(0.3)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        let hairs = quads([[146, 252, 142, 266, 134, 280], [224, 262, 228, 274, 236, 284], [276, 220, 286, 212, 298, 210]])
        g.stroke(hairs, with: .color(rim.opacity(0.75)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        if outline != .clear {
            // 畫布座標，土裡那顆縮 0.84，約 2pt
            g.stroke(BShape.body, with: .color(outline), lineWidth: 2.4)
        }
    }

    private func drawOpen(_ g: inout GraphicsContext) {
        // 熱氣不畫在這裡：原本三條粗的 S 線多米嫌「有點鳥」（2026-12-10），改成 SteamWisps 慢慢往上飄
        // 剝開了根還在，藤的根才接得上（2026-12-13）
        drawRoot(&g)
        g.fill(BShape.boat, with: .color(fill))
        g.fill(BShape.boat, with: .color(.black.opacity(0.2)))
        g.fill(BShape.cream, with: .color(Theme.bakedRim))
        g.fill(BShape.flesh, with: .color(Theme.bakedFlesh))
        g.fill(BShape.core, with: .color(Theme.bakedCore))
        if !written {
            let lines = quads([[162, 218, 176, 224, 190, 220], [196, 226, 210, 232, 226, 228], [178, 236, 190, 240, 202, 237]])
            g.stroke(lines, with: .color(Theme.bakedLine.opacity(0.6)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }
}

/// 有眼睛的 B：回來卡、對話、這週的田、田的「還太少」共用。照位子塞滿置中，位子由呼叫的地方給
/// dots：想的時候三個點的透明度；nil 畫兩隻眼睛。眼睛顏色跟著壓在產品色上的字色走，深色模式才看得到
struct PotatoFace: View {
    var dots: [Double]? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            PotatoArt(open: false, fill: Theme.accent, rim: Theme.potatoRing(scheme),
                      mud: Theme.garden(scheme).soilDeep, written: false, scale: nil)
            Canvas { ctx, size in
                let (s, a) = PotatoArt.fit(size, scale: nil)
                func dot(_ x: CGFloat, _ y: CGFloat, _ opacity: Double) {
                    let c = CGPoint(x: size.width / 2 + (x - a.x) * s, y: size.height / 2 + (y - a.y) * s)
                    let r = 9 * s
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
                             with: .color(Theme.onAccent.opacity(opacity)))
                }
                if let dots {
                    for (i, o) in dots.prefix(3).enumerated() { dot(150 + CGFloat(i) * 32, 220, o) }
                } else {
                    dot(158, 218, 1)
                    dot(204, 216, 1)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// B 的外形（畫布座標）
private enum BShape {
    /// 起點，之後每三點一段曲線
    static func curves(_ p: [(CGFloat, CGFloat)], close: Bool = true) -> Path {
        var path = Path()
        func pt(_ i: Int) -> CGPoint { CGPoint(x: p[i].0, y: p[i].1) }
        path.move(to: pt(0))
        var i = 1
        while i + 2 < p.count {
            path.addCurve(to: pt(i + 2), control1: pt(i), control2: pt(i + 1))
            i += 3
        }
        if close { path.closeSubpath() }
        return path
    }

    /// 整顆：左邊尖頭，上緣拱起，右邊拖一條往下彎的尾巴
    static let body = curves([(66, 206), (88, 164), (146, 154), (200, 168), (254, 182), (300, 222), (326, 254),
                              (296, 262), (250, 270), (198, 262), (140, 256), (88, 240), (66, 206)])
    /// 下緣的陰影
    static let shade = curves([(326, 254), (296, 262), (250, 270), (198, 262), (140, 256), (88, 240), (66, 206),
                               (100, 232), (150, 242), (200, 246), (250, 250), (296, 246), (326, 254)])
    /// 縱切攤開的外皮：兩頭尖的船形
    static let boat = curves([(60, 210), (94, 170), (150, 160), (198, 168), (254, 178), (304, 222), (330, 256),
                              (294, 266), (248, 276), (196, 270), (130, 264), (80, 240), (60, 210)])
    private static func shrink(_ p: Path, _ sx: CGFloat, _ sy: CGFloat, dx: CGFloat = 0, dy: CGFloat = 0) -> Path {
        let c = CGPoint(x: 196, y: 222)
        let t = CGAffineTransform(translationX: c.x + dx, y: c.y + dy).scaledBy(x: sx, y: sy).translatedBy(x: -c.x, y: -c.y)
        return p.applying(t)
    }
    /// 皮裡面一圈淡色
    static let cream = shrink(boat, 0.93, 0.8)
    /// 烤好的肉
    static let flesh = shrink(boat, 0.86, 0.66)
    /// 黃色肉心，記好了的打勾放在這裡
    static let core = shrink(boat, 0.62, 0.44, dx: -6, dy: 4)
    /// 按住時烤黃的那一塊：順著身體斜一點的橢圓，rx、ry 是半徑
    static func heat(_ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
            .applying(CGAffineTransform(translationX: 196, y: 214).rotated(by: 0.22))
    }
}

/// 從正上方順時針跑的橢圓圈
struct PotatoRing: Shape {
    var progress: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let steps = 120
        let n = Int((CGFloat(steps) * max(0, min(1, progress))).rounded())
        guard n > 0 else { return p }
        for i in 0...n {
            let a = Double(i) / Double(steps) * 2 * Double.pi - Double.pi / 2
            let pt = CGPoint(x: rect.midX + rect.width / 2 * CGFloat(cos(a)), y: rect.midY + rect.height / 2 * CGFloat(sin(a)))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        return p
    }
}

/// 跳過：深色的地瓜，理由寫在上面
struct PotatoSkip: View {
    var reason: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PotatoBody(fill: Theme.potatoSkip, ring: 0, ringColor: Theme.potatoRing(scheme)) {
            VStack(spacing: Sp.s1) {
                Text("跳過").domyType(Ty.title1)
                if !reason.isEmpty {
                    Text(reason)
                        .domyType(Ty.callout)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: PotatoBody<EmptyView>.bodySize.width * 0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reason.isEmpty ? "今天跳過" : "今天跳過，\(reason)")
        .environment(\.potatoOutline, Theme.garden(scheme).potatoOutline)
        .environment(\.potatoTrackHidden, true)
    }
}

/// 放手：安靜的淡色
struct PotatoSeal: View {
    var icon: String
    var title: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        PotatoBody(fill: Theme.soft, ring: 0, ringColor: Theme.potatoRing(scheme)) {
            VStack(spacing: Sp.s1) {
                Image(systemName: icon).font(Ty.title2.font)
                Text(title).domyType(Ty.headline)
            }
            .foregroundStyle(Theme.strong)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .environment(\.potatoOutline, Theme.garden(scheme).potatoOutline)
        .environment(\.potatoTrackHidden, true)
    }
}

// MARK: - 餵史萊姆的地瓜（2026-12-22，docs/史萊姆為主-第一批規格.md）

/// 食物地瓜的外形（畫布 120×80，照 .uiux/史萊姆為主-2026-12-22/gen_canvas.py 的 potato()）
private enum FoodShape {
    /// 畫布多大、地瓜的中心在畫布的哪裡
    static let canvas = CGSize(width: 120, height: 80)
    static let center = CGPoint(x: 60, y: 43)
    /// 整顆的皮
    static let skin = BShape.curves([(8, 46), (10, 26), (34, 16), (62, 18), (90, 20), (112, 30), (112, 46),
                                     (112, 62), (88, 70), (60, 68), (32, 66), (8, 62), (8, 46)])
    /// 剝開露出來的肉
    static let flesh = BShape.curves([(24, 40), (34, 28), (58, 24), (80, 28), (94, 31), (100, 38), (96, 44),
                                      (84, 54), (44, 54), (28, 48), (23, 46), (22, 43), (24, 40)])
    /// 肉上面一道亮的
    static let gloss = BShape.curves([(40, 40), (50, 34), (68, 33), (80, 37)], close: false)
    /// 吃完沾在皮上的兩小塊
    static let crumbs: Path = {
        var p = Path()
        p.addEllipse(in: CGRect(x: 36, y: 43, width: 13, height: 6))
        p.addEllipse(in: CGRect(x: 78, y: 33, width: 8, height: 4))
        return p
    }()
    /// 按住時從肉中間烤出來的黃：rx、ry 是半徑
    static func heat(_ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: 60 - rx, y: 40 - ry, width: rx * 2, height: ry * 2))
    }
}

/// 史萊姆吃的那顆地瓜：剝開的烤地瓜，紫皮、橘黃肉，沒有臉、沒有細根。照位子塞滿置中。
/// 有臉的那顆（PotatoArt、PotatoFace）對話、貼紙、竹籃還在用，這顆只給今天頁
struct PotatoFood: View {
    enum Look {
        /// 剝開、熱的，可以餵
        case baked
        /// 吃完了，剩皮
        case eaten
        /// 今天跳過：整顆沒剝，用跳過的顏色
        case skipped
        /// 放手中：整顆沒剝，安靜的淡色
        case resting
    }

    var look: Look = .baked
    /// 按住的時候肉烤黃到哪（0 到 1）
    var heat: CGFloat = 0
    @Environment(\.colorScheme) private var scheme

    /// 位子的寬高比照畫布
    static let ratio: CGFloat = 80.0 / 120

    var body: some View {
        let garden = Theme.garden(scheme)
        let look = self.look
        let heat = max(0, min(1, self.heat))
        Canvas { ctx, size in
            var g = ctx
            let s = min(size.width / FoodShape.canvas.width, size.height / FoodShape.canvas.height)
            g.translateBy(x: size.width / 2, y: size.height / 2)
            g.scaleBy(x: s, y: s)
            g.translateBy(x: -FoodShape.center.x, y: -FoodShape.center.y)
            switch look {
            case .baked:
                g.fill(FoodShape.skin, with: .color(garden.potatoSkin))
                g.fill(FoodShape.flesh, with: .color(Theme.bakedFlesh))
                if heat > 0.001 {
                    // 按住的熱：從肉中間烤出一片黃，按滿剛好佔滿整塊肉
                    var h = g
                    h.clip(to: FoodShape.flesh)
                    h.fill(FoodShape.heat(42 * heat, 17 * heat), with: .color(Theme.bakedCore))
                }
                g.stroke(FoodShape.flesh, with: .color(Theme.bakedRim), lineWidth: 3)
                g.stroke(FoodShape.gloss, with: .color(Theme.bakedCore), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            case .eaten:
                // 挖空的皮：外形跟剝開那顆一樣，裡面剩一層淡的，和兩小塊沒吃乾淨的
                g.fill(FoodShape.skin, with: .color(garden.potatoSkin))
                g.fill(FoodShape.flesh, with: .color(Theme.bakedRim))
                g.fill(FoodShape.crumbs, with: .color(Theme.bakedFlesh))
            case .skipped:
                g.fill(FoodShape.skin, with: .color(garden.potatoSkip))
                g.stroke(FoodShape.skin, with: .color(garden.potatoOutline), lineWidth: 2.4)
            case .resting:
                g.fill(FoodShape.skin, with: .color(Theme.soft))
                g.stroke(FoodShape.skin, with: .color(garden.potatoOutline), lineWidth: 2.4)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 土裡那個圓盤，裡面放地瓜。能按的是一圈鬆土色、冒著熱氣；餵過、跳過、放手是沉下去的深色。
/// 今天頁各種狀態都用這一個，大小一樣，換狀態位置不跳
struct FeedDish: View {
    var food: PotatoFood.Look = .baked
    /// 沉下去：深一階，不冒熱氣，外圈不跑
    var sunk = false
    /// 外圈跑到哪（0 到 1），按住才有
    var ring: CGFloat = 0
    /// 按住的時候肉烤黃到哪（0 到 1）
    var heat: CGFloat = 0
    /// 裡面那顆脹多大、抖到哪（按住才有；圓盤自己不動，才不會擠到上面的格子和下面的字）
    var swell: CGFloat = 1
    var shake: CGSize = .zero
    /// 蓋在地瓜上的小圖示（放手中的沙漏）
    var icon: String? = nil
    @Environment(\.colorScheme) private var scheme

    /// 圓盤直徑、裡面地瓜的位子（插畫，不走代號；照畫布 132 與 92）
    static let size: CGFloat = 132
    static let foodSize = CGSize(width: 92, height: 92 * PotatoFood.ratio)
    /// 熱氣的畫布（SteamWisps 照有臉那顆的座標畫，要這麼大才不會被切掉）、縮多少、往下移多少
    private static let steamCanvas = CGSize(width: 264, height: 260)
    private static let steamScale: CGFloat = 0.6
    private static let steamDrop: CGFloat = 12

    var body: some View {
        let garden = Theme.garden(scheme)
        ZStack {
            Circle().fill(sunk ? garden.soilDeep : garden.looseSoil)
            // 沉下去的再壓暗一階；淺色深色都比旁邊的土深
            Circle().fill(Color.black.opacity(sunk ? 0.22 : 0))
            // 底下是木頭，沉下去的那圈用半透明的白才看得到邊
            Circle().strokeBorder(sunk ? Color.white.opacity(0.22) : garden.ring, lineWidth: Sz.heroRingWidth)
            Circle()
                .trim(from: 0, to: sunk ? 0 : max(0, min(1, ring)))
                .stroke(Theme.potatoRing(scheme), style: StrokeStyle(lineWidth: Sz.heroRingWidth * 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
            PotatoFood(look: food, heat: heat)
                .frame(width: FeedDish.foodSize.width, height: FeedDish.foodSize.height)
                .scaleEffect(swell)
                .offset(shake)
            if let icon {
                Image(systemName: icon)
                    .font(Ty.title2.font)
                    .foregroundStyle(Theme.strong)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: FeedDish.size, height: FeedDish.size)
        .overlay {
            if !sunk && food == .baked {
                SteamWisps(color: Theme.potatoRing(scheme))
                    .frame(width: FeedDish.steamCanvas.width, height: FeedDish.steamCanvas.height)
                    .scaleEffect(FeedDish.steamScale)
                    .offset(y: FeedDish.steamDrop)
            }
        }
    }
}

/// 按住土裡那顆地瓜一秒半，外圈跑滿就記一節（餵史萊姆一顆）。放開就縮回去。
/// 這是整個 app 唯一的核心動作，刻意要「按住」而不是「點一下」。按著的時候地瓜慢慢脹大、肉越烤越黃，
/// 周圍有光條聚過來；按滿炸開一下（特效在 HoldFX.swift）。
/// 2026-12-22 換造型：原本是一顆有外圈的橫躺地瓜，現在是一個圓盤裡放剝開的烤地瓜；計時、震動、特效都沒動。
/// 下面那行字（按住餵牠／明天見）由今天頁自己排（TodayStage）。
struct HoldButton: View {
    /// 只給讀屏
    var hint: String
    /// 今天記好了：圓盤沉下去、裡面剩地瓜皮，再按只會輕輕晃。用同一個 view，換樣子才接得起來
    var done = false
    /// 今天是回來的那一節：只差在讀屏說法
    var back = false
    var onComplete: () -> Void

    /// 三段震動的前兩下；第三下在記好那一刻
    @State private var beatTask: Task<Void, Never>? = nil
    /// 記過了又按：整顆輕輕晃一次，每次加一
    @State private var wobbles: CGFloat = 0
    /// 截圖用：固定停在按到一半的樣子
    @Environment(\.holdPreview) private var preview

    @GestureState private var pressing = false
    @State private var startTime: Date? = nil
    @State private var releaseTime: Date? = nil
    @State private var releaseProgress: CGFloat = 0
    /// 按滿了：換成「記好了」之前外圈停在滿的，不閃回空圈
    @State private var full = false
    @State private var resetTask: Task<Void, Never>? = nil
    /// 按滿那一刻：炸開從這裡算時間，收完清掉（清掉畫面才停下來不再重畫）
    @State private var burstTime: Date? = nil
    @State private var burstTask: Task<Void, Never>? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let duration: TimeInterval = FeelMath.holdSeconds
    private static let resetDuration: TimeInterval = 0.25
    private var duration: TimeInterval { HoldButton.duration }
    private var resetDuration: TimeInterval { HoldButton.resetDuration }

    /// 特效的算式照原本那顆橫躺地瓜的外圈（寬 252、高 136 的橢圓）。圓盤是正圓，把特效的畫布壓成一樣的形狀，
    /// 光條和碎屑才會落在圓盤邊上。HoldFX 的算式沒動
    private static var fxScale: CGSize {
        CGSize(width: FeedDish.size / PotatoBody<EmptyView>.ringSize.width,
               height: FeedDish.size / PotatoBody<EmptyView>.ringSize.height)
    }

    var body: some View {
        TimelineView(.animation(paused: startTime == nil && releaseTime == nil && burstTime == nil)) { timeline in
            let p = progress(at: timeline.date)
            // 粒子照這個時間動。取餘數讓數字保持小，三角函數才準
            let clock = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
            let tb = burstTime.map { max(0, timeline.date.timeIntervalSince($0)) }
            let moving = !reduceMotion && !done
            let shake = moving ? HoldFX.tremble(p: Double(p), clock: clock) : CGSize.zero
            let swell = moving ? CGFloat(HoldFX.swell(Double(p))) : 1
            FeedDish(food: done ? .eaten : .baked, sunk: done, ring: done ? 0 : p,
                     heat: done ? 0 : p, swell: swell, shake: shake)
                .modifier(Wobble(turns: wobbles))
                // 記好了換樣子用平平的換場，不播原本「烤好剝開」那一下
                .animation(reduceMotion ? nil : Feel.transition, value: done)
                // 特效不跟著地瓜脹大、發抖：聚氣墊在後面，炸開蓋在上面。沒在按、沒在炸就不放畫布
                .background {
                    if !done && !reduceMotion && p > 0 {
                        HoldFXCanvas(layer: .charge, p: Double(p), clock: clock, tb: nil, reduceMotion: false)
                            .scaleEffect(x: HoldButton.fxScale.width, y: HoldButton.fxScale.height)
                    }
                }
                .overlay {
                    if let tb {
                        HoldFXCanvas(layer: .burst, p: 1, clock: clock, tb: tb, reduceMotion: reduceMotion)
                            .scaleEffect(x: HoldButton.fxScale.width, y: HoldButton.fxScale.height)
                    }
                }
        }
        .frame(width: FeedDish.size, height: FeedDish.size)
        .animation(Feel.press, value: pressing)
        .contentShape(Circle())
        .gesture(
            LongPressGesture(minimumDuration: duration, maximumDistance: 40)
                .updating($pressing) { value, state, _ in state = value && !done }
                .onEnded { _ in complete() }
        )
        // 記過了再點：只輕輕晃一下，不震也不出聲
        .simultaneousGesture(TapGesture().onEnded { wobble() })
        .onChange(of: pressing) { _, isPressing in
            if isPressing {
                resetTask?.cancel()
                full = false
                releaseTime = nil
                startTime = Date()
                startBeats()
                SoundPlayer.shared.prime()
            } else if let s = startTime {
                // 放開（沒按滿）：外圈從現在的進度縮回去
                releaseProgress = min(1, CGFloat(Date().timeIntervalSince(s) / duration))
                releaseTime = Date()
                startTime = nil
                beatTask?.cancel()
                scheduleResetEnd()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(done ? (back ? "接回來了，今天餵過了" : "今天餵過了") : "按住一秒半，餵一顆")
        .accessibilityValue(done ? "明天見" : "")
        .accessibilityHint(done ? "" : hint)
        .accessibilityAddTraits(done ? [] : .isButton)
        .accessibilityAction { complete() }
    }

    /// 三段漸強的前兩下，放開就不震了
    private func startBeats() {
        beatTask?.cancel()
        Haptic.prepareHold()
        beatTask = Task {
            for stage in 1..<FeelMath.holdBeats {
                try? await Task.sleep(for: .seconds(FeelMath.beatTime(stage) - FeelMath.beatTime(stage - 1)))
                guard !Task.isCancelled else { return }
                Haptic.holdBeat(stage)
            }
        }
    }

    private func wobble() {
        guard done, !reduceMotion else { return }
        withAnimation(.linear(duration: 0.45)) { wobbles += 1 }
    }

    private func progress(at date: Date) -> CGFloat {
        if let preview, !done { return CGFloat(preview) }
        if full { return 1 }
        if let s = startTime {
            return min(1, CGFloat(date.timeIntervalSince(s) / duration))
        }
        if let r = releaseTime {
            let k = 1 - min(1, date.timeIntervalSince(r) / resetDuration)
            return releaseProgress * CGFloat(k)
        }
        return 0
    }

    private func scheduleResetEnd() {
        resetTask?.cancel()
        resetTask = Task {
            try? await Task.sleep(for: .seconds(resetDuration + 0.05))
            guard !Task.isCancelled else { return }
            releaseTime = nil
            full = false
        }
    }

    private func complete() {
        guard !done else { return }
        beatTask?.cancel()
        resetTask?.cancel()
        startTime = nil
        releaseTime = nil
        releaseProgress = 0
        full = true
        startBurst()
        onComplete()
        // 沒記成（按鈕還在）就放回去
        scheduleResetEnd()
    }

    /// 炸開：記下起點，收完把時間清掉
    private func startBurst() {
        burstTask?.cancel()
        burstTime = Date()
        burstTask = Task {
            try? await Task.sleep(for: .seconds(HoldFX.burstDuration + 0.05))
            guard !Task.isCancelled else { return }
            burstTime = nil
        }
    }
}

/// 輕輕晃三下、越晃越小，支點在圓盤底。turns 每加 1 晃一次，停在整數時不歪
private struct Wobble: ViewModifier, Animatable {
    var turns: CGFloat
    var animatableData: CGFloat {
        get { turns }
        set { turns = newValue }
    }

    func body(content: Content) -> some View {
        let x = Double(turns - turns.rounded(.down))
        content.rotationEffect(.degrees(2.6 * (1 - x) * sin(x * 6 * Double.pi)), anchor: .bottom)
    }
}

private struct HoldPreviewKey: EnvironmentKey {
    static let defaultValue: Double? = nil
}

extension EnvironmentValues {
    /// 截圖測試用：地瓜固定停在按到這麼多（0 到 1）的樣子；nil 照平常
    var holdPreview: Double? {
        get { self[HoldPreviewKey.self] }
        set { self[HoldPreviewKey.self] = newValue }
    }
}

private struct PotatoOutlineKey: EnvironmentKey {
    static let defaultValue: Color = .clear
}

extension EnvironmentValues {
    /// 地瓜身體的描邊色；.clear 不畫
    var potatoOutline: Color {
        get { self[PotatoOutlineKey.self] }
        set { self[PotatoOutlineKey.self] = newValue }
    }
}

private struct PotatoTrackHiddenKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// true：不畫地瓜外圈（跳過、放手）
    var potatoTrackHidden: Bool {
        get { self[PotatoTrackHiddenKey.self] }
        set { self[PotatoTrackHiddenKey.self] = newValue }
    }
}

/// 烤好的地瓜冒的熱氣：三縷細細的煙從肉上面慢慢往上飄、越高越淡，彼此錯開不同步。
/// 取代原本三條粗的 S 線（多米 2026-12-10：「三條熱氣線有點鳥」）。座標照 PotatoArt 的畫布。
/// 減少動態時停在一格不動。
struct SteamWisps: View {
    var color: Color
    /// 地瓜完全剝開才動；剝開到一半就畫靜態一格
    var active = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 三縷煙的起點 x、底部 y、各自的相位（畫布座標）
    private static let wisps: [(x: Double, base: Double, phase: Double)] = [
        (164, 166, 0.0), (198, 160, 0.37), (232, 168, 0.71),
    ]
    /// 一縷煙往上飄多高
    private static let rise = 66.0
    /// 一縷從冒出來到散掉幾秒
    private static let cycle = 3.2

    var body: some View {
        let still = reduceMotion || !active
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { tl in
            let t = still ? 1.1 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
            Canvas { ctx, size in
                var g = ctx
                let (s, a) = PotatoArt.fit(size, scale: 0.84)
                g.translateBy(x: size.width / 2, y: size.height / 2)
                g.scaleBy(x: s, y: s)
                g.translateBy(x: -a.x, y: -a.y)
                for w in Self.wisps { draw(&g, w, t: t) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 一縷煙：沿一條會左右擺的線往上，切成小段，各段照高度和這一輪的進度給透明度
    private func draw(_ g: inout GraphicsContext, _ w: (x: Double, base: Double, phase: Double), t: Double) {
        let u = (t / Self.cycle + w.phase).truncatingRemainder(dividingBy: 1)
        // 這一輪煙頭飄到哪：從底部往上，整縷一起往上移、慢慢拉長
        let head = 12 + Self.rise * u
        let tail = max(0, head - 44)
        let steps = 14
        var prev: CGPoint? = nil
        for i in 0...steps {
            let k = Double(i) / Double(steps)
            let h = tail + (head - tail) * k
            // 越高擺越開，擺動隨時間往上流
            let sway = (2 + h * 0.12) * sin(h * 0.11 - t * 2.4 + w.phase * 6)
            let pt = CGPoint(x: w.x + sway, y: w.base - h)
            if let p0 = prev {
                var seg = Path()
                seg.move(to: p0)
                seg.addLine(to: pt)
                // 剛冒出來淡、飄到半空最濃、越高越散；一輪的頭尾也淡進淡出
                let alongHeight = max(0, 1 - h / (Self.rise + 12))
                let inCycle = sin(Double.pi * u)
                let fadeEnds = sin(Double.pi * k)
                let alpha = 0.55 * alongHeight * inCycle * (0.35 + 0.65 * fadeEnds)
                g.stroke(seg, with: .color(color.opacity(alpha)),
                         style: StrokeStyle(lineWidth: 3.2 - 1.6 * h / Self.rise, lineCap: .round))
            }
            prev = pt
        }
    }
}
