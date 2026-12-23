import SwiftUI
import UIKit

// 成就貼紙的圖（2026-12-13 多米：設定頁照豆鍵，要貼紙和他呈現的方式）。
// 豆鍵的貼紙是付費生圖做的；習慣史萊姆這一版不花錢，全部用程式畫：
// 主角是習慣史萊姆自己的地瓜（HoldButton.swift 的 PotatoFace，那個檔只讀不改），每張配一個跟成就有關的小道具或姿勢，
// 外面一圈粗黑線、再一圈白色 die-cut 粗邊。
// 掛勾：Assets 裡有 "Sticker-<成就 id>" 的圖就用圖，沒有才用程式畫的。之後真的生圖，丟進 Assets 就換掉。
//
// 這個檔整個是插畫：座標都是一次性的數字，排在 100×100 的格子上（u ＝ 一格多大）。
// 顏色只用 AchievementPalette 的貼紙插畫色和地瓜本身的梅紫。

/// 一張貼紙的圖，照給的位子塞滿（正方形）。只有圖，拿到沒拿到、進度環由 StickerView 處理
struct StickerArt: View {
    let id: String

    /// 圖畫在整張的幾成，外面留給黑線和白邊
    static let artScale: CGFloat = 0.8

    /// Assets 裡有沒有這張的圖（多米同意生圖之後放 "Sticker-node1" 這種名字）
    static func assetName(_ id: String) -> String? {
        let name = "Sticker-" + id
        return UIImage(named: name) == nil ? nil : name
    }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            art(side)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func art(_ side: CGFloat) -> some View {
        if let name = StickerArt.assetName(id) {
            Image(name)
                .resizable()
                .scaledToFit()
        } else {
            StickerDieCut(side: side) {
                StickerScene(id: id, side: side * StickerArt.artScale)
            }
        }
    }
}

// MARK: - die-cut：整組形狀外面一圈黑線、再一圈白邊

private enum StickerSymbolID: Hashable {
    case art
}

/// 把整組圖糊開再切齊（alphaThreshold），形狀就往外長一圈：先長一大圈白的，再長一小圈黑的，最上面放原圖
private struct StickerDieCut<Art: View>: View {
    let side: CGFloat
    let art: Art

    init(side: CGFloat, @ViewBuilder art: () -> Art) {
        self.side = side
        self.art = art()
    }

    var body: some View {
        let inner = side * StickerArt.artScale
        let paperBlur = side * 0.035
        let inkBlur = side * 0.013
        Canvas { ctx, size in
            guard let symbol = ctx.resolveSymbol(id: StickerSymbolID.art) else { return }
            let rect = CGRect(x: (size.width - inner) / 2, y: (size.height - inner) / 2, width: inner, height: inner)
            // 白邊：糊開之後只要有一點點就算，長得最多
            ctx.drawLayer { layer in
                layer.addFilter(.alphaThreshold(min: 0.02, color: AchievementPalette.paper))
                layer.addFilter(.blur(radius: paperBlur))
                layer.draw(symbol, in: rect)
            }
            // 粗黑線：糊得少、切得高，只長一點
            ctx.drawLayer { layer in
                layer.addFilter(.alphaThreshold(min: 0.12, color: AchievementPalette.ink))
                layer.addFilter(.blur(radius: inkBlur))
                layer.draw(symbol, in: rect)
            }
            ctx.draw(symbol, in: rect)
        } symbols: {
            art
                .frame(width: inner, height: inner)
                .tag(StickerSymbolID.art)
        }
        .frame(width: side, height: side)
    }
}

/// 小道具自己的一圈黑線（SF Symbol 沒有描邊，用同一招）。整塊比圖大一圈，擺的時候中心不變
private struct StickerInkOutline<Art: View>: View {
    let width: CGFloat
    let height: CGFloat
    /// 大約的線寬
    let line: CGFloat
    let art: Art

    init(width: CGFloat, height: CGFloat, line: CGFloat, @ViewBuilder art: () -> Art) {
        self.width = width
        self.height = height
        self.line = line
        self.art = art()
    }

    var body: some View {
        let pad = line * 3
        let blur = line * 0.8
        Canvas { ctx, _ in
            guard let symbol = ctx.resolveSymbol(id: StickerSymbolID.art) else { return }
            let rect = CGRect(x: pad, y: pad, width: width, height: height)
            ctx.drawLayer { layer in
                layer.addFilter(.alphaThreshold(min: 0.15, color: AchievementPalette.ink))
                layer.addFilter(.blur(radius: blur))
                layer.draw(symbol, in: rect)
            }
            ctx.draw(symbol, in: rect)
        } symbols: {
            art
                .frame(width: width, height: height)
                .tag(StickerSymbolID.art)
        }
        .frame(width: width + pad * 2, height: height + pad * 2)
    }
}

private extension View {
    /// 擺在 100×100 格子的 (x, y)
    func stickerAt(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat) -> some View {
        position(x: x * u, y: y * u)
    }
}

// MARK: - 16 張

/// 一張的畫面（還沒加黑線白邊）。每張一個小函式，免得一個 switch 太長算不完型別
private struct StickerScene: View {
    let id: String
    let side: CGFloat

    private var u: CGFloat { side / 100 }

    var body: some View {
        ZStack {
            scene
        }
        .frame(width: side, height: side)
        // 貼紙是印好的：深色模式也不換色
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var scene: some View {
        switch id {
        case "node1": node1
        case "node7": node7
        case "node30": node30
        case "node66": node66
        case "node100": node100
        case "node365": node365
        case "return1": return1
        case "return5": return5
        case "skipReason": skipReason
        case "halfway": halfway
        case "estimate": estimate
        case "review1": review1
        case "letgoPass": letgoPass
        case "twoHabits": twoHabits
        case "potato1": potato1
        case "potato3": potato3
        default: plain
        }
    }

    private typealias P = AchievementPalette

    /// 第一節：頭上冒出一株芽
    private var node1: some View {
        ZStack {
            StickerSymbol(name: "sparkle", u: u, size: 12, color: P.gold).stickerAt(82, 28, u)
            StickerSprout(u: u).stickerAt(52, 47, u)
            StickerBuddy(width: 66 * u).stickerAt(50, 62, u)
        }
    }

    /// 七節：舉著寫 7 的木牌
    private var node7: some View {
        ZStack {
            StickerSign(text: "7", u: u, stick: 18).stickerAt(68, 48, u)
            StickerBuddy(width: 62 * u, arms: .hold).stickerAt(44, 64, u)
        }
    }

    /// 三十節：木牌插在旁邊，手扶著
    private var node30: some View {
        ZStack {
            StickerSign(text: "30", u: u, stick: 22).stickerAt(31, 46, u)
            StickerSymbol(name: "leaf.fill", u: u, size: 12, color: P.leaf)
                .rotationEffect(.degrees(30))
                .stickerAt(85, 40, u)
            StickerBuddy(width: 60 * u, arms: .holdLeft).stickerAt(60, 64, u)
        }
    }

    /// 六十六節：拉著一顆 66 的氣球
    private var node66: some View {
        ZStack {
            StickerBalloon(text: "66", u: u, string: 24).stickerAt(70, 39, u)
            StickerBuddy(width: 60 * u, arms: .hold).stickerAt(46, 66, u)
        }
    }

    /// 一百節：戴王冠、兩手舉高，旁邊一枚 100 的章
    private var node100: some View {
        ZStack {
            StickerBuddy(width: 64 * u, arms: .up).stickerAt(50, 62, u)
            StickerSymbol(name: "crown.fill", u: u, size: 24, color: P.gold).stickerAt(52, 46, u)
            StickerBadge(text: "100", u: u, diameter: 26).stickerAt(80, 80, u)
        }
    }

    /// 一整年的份：後面一顆大太陽，底下 365 的彩帶
    private var node365: some View {
        ZStack {
            StickerSymbol(name: "sun.max.fill", u: u, size: 58, color: P.gold).stickerAt(50, 36, u)
            StickerBuddy(width: 62 * u, arms: .up).stickerAt(50, 64, u)
            StickerRibbon(text: "365", u: u).stickerAt(50, 88, u)
        }
    }

    /// 接回來了：頭上一支繞回來的箭頭，揮手
    private var return1: some View {
        ZStack {
            StickerSymbol(name: "arrow.uturn.backward", u: u, size: 34, color: P.orange).stickerAt(32, 28, u)
            StickerBuddy(width: 62 * u, arms: .wave).stickerAt(54, 66, u)
        }
    }

    /// 常回來的人：被兩支繞圈的箭頭圍著，角落一枚 5
    private var return5: some View {
        ZStack {
            StickerSymbol(name: "arrow.triangle.2.circlepath", u: u, size: 80, color: P.teal).stickerAt(50, 54, u)
            StickerBuddy(width: 52 * u).stickerAt(50, 58, u)
            StickerBadge(text: "5", u: u, diameter: 22).stickerAt(82, 22, u)
        }
    }

    /// 照顧自己：抱著一顆愛心
    private var skipReason: some View {
        ZStack {
            StickerSymbol(name: "sparkle", u: u, size: 12, color: P.gold).stickerAt(18, 32, u)
            StickerSymbol(name: "heart.fill", u: u, size: 10, color: P.pink).stickerAt(82, 26, u)
            StickerBuddy(width: 64 * u, arms: .still, part: .body).stickerAt(50, 58, u)
            StickerSymbol(name: "heart.fill", u: u, size: 24, color: P.red).stickerAt(47, 68, u)
            StickerBuddy(width: 64 * u, arms: .hug, part: .arms).stickerAt(50, 58, u)
        }
    }

    /// 走了一半：走在一條路上，前半段亮了，前面插著旗子
    private var halfway: some View {
        ZStack {
            StickerTrail(u: u).stickerAt(50, 86, u)
            StickerSymbol(name: "flag.fill", u: u, size: 28, color: P.red).stickerAt(82, 68, u)
            StickerBuddy(width: 56 * u, arms: .wave, tilt: 6).stickerAt(40, 64, u)
        }
    }

    /// 走完預計：舉著格子旗，旁邊亮晶晶
    private var estimate: some View {
        ZStack {
            StickerSymbol(name: "sparkle", u: u, size: 12, color: P.gold).stickerAt(20, 26, u)
            StickerSymbol(name: "sparkle", u: u, size: 9, color: P.gold).stickerAt(88, 80, u)
            StickerSymbol(name: "flag.checkered", u: u, size: 32, color: P.paper).stickerAt(74, 40, u)
            StickerBuddy(width: 60 * u, arms: .up).stickerAt(44, 66, u)
        }
    }

    /// 開始四問：拿著四格都打勾的板子，頭上一個問號
    private var review1: some View {
        ZStack {
            StickerBadge(text: "?", u: u, diameter: 18, fill: P.pink).stickerAt(20, 28, u)
            StickerBuddy(width: 60 * u, arms: .hold).stickerAt(40, 64, u)
            StickerClipboard(u: u)
                .rotationEffect(.degrees(8))
                .stickerAt(73, 56, u)
        }
    }

    /// 放手也會做：比讚
    private var letgoPass: some View {
        ZStack {
            StickerSymbol(name: "sparkle", u: u, size: 12, color: P.gold).stickerAt(86, 24, u)
            StickerSymbol(name: "sparkle", u: u, size: 8, color: P.gold).stickerAt(16, 40, u)
            StickerBuddy(width: 62 * u, arms: .hold, tilt: -5).stickerAt(42, 66, u)
            StickerSymbol(name: "hand.thumbsup.fill", u: u, size: 26, color: P.gold).stickerAt(71, 52, u)
        }
    }

    /// 兩塊田：兩顆地瓜各站一塊土，右邊那顆頭上有芽
    private var twoHabits: some View {
        ZStack {
            StickerMound(u: u, width: 40).stickerAt(28, 80, u)
            StickerMound(u: u, width: 40).stickerAt(72, 80, u)
            StickerSprout(u: u * 0.7).stickerAt(73, 56, u)
            StickerBuddy(width: 40 * u).stickerAt(28, 68, u)
            StickerBuddy(width: 40 * u, arms: .wave).stickerAt(72, 66, u)
        }
    }

    /// 第一顆地瓜：坐在竹籃裡舉手
    private var potato1: some View {
        ZStack {
            StickerSymbol(name: "sparkle", u: u, size: 12, color: P.gold).stickerAt(84, 22, u)
            StickerBasketBack(u: u, width: 62).stickerAt(50, 60, u)
            StickerBuddy(width: 54 * u, arms: .up).stickerAt(50, 50, u)
            StickerBasketFront(u: u, width: 66, height: 32).stickerAt(50, 76, u)
        }
    }

    /// 一籃地瓜：竹籃裡疊三顆
    private var potato3: some View {
        ZStack {
            StickerBasketBack(u: u, width: 62).stickerAt(50, 60, u)
            StickerBuddy(width: 36 * u, arms: .still, tilt: -14).stickerAt(34, 56, u)
            StickerBuddy(width: 36 * u, arms: .still, tilt: 12).stickerAt(66, 56, u)
            StickerBuddy(width: 38 * u, arms: .still).stickerAt(50, 46, u)
            StickerBasketFront(u: u, width: 66, height: 32).stickerAt(50, 76, u)
        }
    }

    /// 不認得的代號：只有地瓜
    private var plain: some View {
        ZStack {
            StickerBuddy(width: 66 * u).stickerAt(50, 58, u)
        }
    }
}

// MARK: - 地瓜（PotatoFace 加上眼珠、腮紅、笑嘴、手）

private enum StickerArms {
    case still, down, up, wave, hold, holdLeft, hug

    // 每一條：起點 x, y、控制點 x, y、終點 x, y（PotatoArt 的畫布座標，地瓜身體中心約在 (194, 222)）
    private static let leftDown: [CGFloat] = [104, 230, 86, 248, 92, 266]
    private static let rightDown: [CGFloat] = [252, 236, 270, 252, 268, 270]
    private static let leftUp: [CGFloat] = [104, 226, 86, 212, 78, 160]
    private static let rightUp: [CGFloat] = [252, 230, 282, 206, 290, 160]
    private static let rightHold: [CGFloat] = [252, 232, 284, 230, 300, 204]
    private static let leftHold: [CGFloat] = [104, 228, 84, 222, 74, 204]
    private static let leftHug: [CGFloat] = [108, 232, 122, 268, 160, 262]
    private static let rightHug: [CGFloat] = [254, 236, 248, 270, 210, 262]

    var strokes: [[CGFloat]] {
        switch self {
        case .still: return []
        case .down: return [Self.leftDown, Self.rightDown]
        case .up: return [Self.leftUp, Self.rightUp]
        case .wave: return [Self.leftDown, Self.rightUp]
        case .hold: return [Self.leftDown, Self.rightHold]
        case .holdLeft: return [Self.leftHold, Self.rightDown]
        case .hug: return [Self.leftHug, Self.rightHug]
        }
    }
}

/// 畫哪幾層：全部、只有身體（手要蓋在道具上面時分兩次畫）、只有手
private enum StickerBuddyPart {
    case all, body, arms
}

/// 一顆地瓜：寬 width，整塊比地瓜大一圈（手伸得出去）
private struct StickerBuddy: View {
    let width: CGFloat
    var arms: StickerArms = .down
    var part: StickerBuddyPart = .all
    /// 歪幾度
    var tilt: Double = 0

    var body: some View {
        let face = CGSize(width: width, height: width * 0.68)
        ZStack {
            if part != .arms {
                PotatoFace()
                    .frame(width: face.width, height: face.height)
            }
            Canvas { ctx, size in
                StickerBuddyInk(face: face, arms: arms, part: part).draw(in: &ctx, size: size)
            }
        }
        .frame(width: width * 1.3, height: width)
        .rotationEffect(.degrees(tilt))
    }
}

/// 地瓜身上加的筆畫。座標換算照 PotatoFace（PotatoArt.fit 塞滿置中），兩個 view 中心對齊
private struct StickerBuddyInk {
    let face: CGSize
    let arms: StickerArms
    let part: StickerBuddyPart

    func draw(in ctx: inout GraphicsContext, size: CGSize) {
        let fit = PotatoArt.fit(face, scale: nil)
        let mid = CGPoint(x: size.width / 2, y: size.height / 2)
        let s = fit.s
        let anchor = fit.anchor
        let map: (CGFloat, CGFloat) -> CGPoint = { x, y in
            CGPoint(x: mid.x + (x - anchor.x) * s, y: mid.y + (y - anchor.y) * s)
        }
        if part != .arms {
            drawFace(&ctx, s: s, map: map)
        }
        if part != .body {
            drawArms(&ctx, s: s, map: map)
        }
    }

    private func dot(_ c: CGPoint, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - rx, y: c.y - ry, width: rx * 2, height: ry * 2))
    }

    private func drawFace(_ ctx: inout GraphicsContext, s: CGFloat, map: (CGFloat, CGFloat) -> CGPoint) {
        // 腮紅
        ctx.fill(dot(map(134, 234), 11 * s, 6.5 * s), with: .color(AchievementPalette.blush.opacity(0.8)))
        ctx.fill(dot(map(228, 230), 11 * s, 6.5 * s), with: .color(AchievementPalette.blush.opacity(0.8)))
        // 眼珠：PotatoFace 的白眼睛在 (158, 218)、(204, 216)，上面再點黑眼珠和一點反光
        for c in [map(159, 219), map(205, 217)] {
            ctx.fill(dot(c, 5.5 * s, 5.5 * s), with: .color(AchievementPalette.ink))
            let shine = CGPoint(x: c.x - 1.8 * s, y: c.y - 2 * s)
            ctx.fill(dot(shine, 1.9 * s, 1.9 * s), with: .color(AchievementPalette.paper))
        }
        // 笑嘴
        var mouth = Path()
        mouth.move(to: map(172, 233))
        mouth.addQuadCurve(to: map(192, 232), control: map(182, 245))
        ctx.stroke(mouth, with: .color(AchievementPalette.ink), style: StrokeStyle(lineWidth: 4 * s, lineCap: .round))
    }

    private func drawArms(_ ctx: inout GraphicsContext, s: CGFloat, map: (CGFloat, CGFloat) -> CGPoint) {
        let outline = StrokeStyle(lineWidth: 15 * s, lineCap: .round)
        let fill = StrokeStyle(lineWidth: 9 * s, lineCap: .round)
        for q in arms.strokes where q.count == 6 {
            var p = Path()
            p.move(to: map(q[0], q[1]))
            p.addQuadCurve(to: map(q[4], q[5]), control: map(q[2], q[3]))
            ctx.stroke(p, with: .color(AchievementPalette.ink), style: outline)
            // 手跟身體同色（PotatoFace 的身體是 Theme.accent，貼紙固定淺色）
            ctx.stroke(p, with: .color(Theme.accent), style: fill)
            let hand = map(q[4], q[5])
            ctx.fill(dot(hand, 8.5 * s, 8.5 * s), with: .color(AchievementPalette.ink))
            ctx.fill(dot(hand, 5.5 * s, 5.5 * s), with: .color(Theme.accent))
        }
    }
}

// MARK: - 小道具

/// SF Symbol 當道具，外面一圈黑線
private struct StickerSymbol: View {
    let name: String
    let u: CGFloat
    /// 幾格大（正方形）
    let size: CGFloat
    let color: Color

    var body: some View {
        StickerInkOutline(width: size * u, height: size * u, line: 1.6 * u) {
            Image(systemName: name)
                .resizable()
                .scaledToFit()
                .foregroundStyle(color)
        }
    }
}

/// 葉子：兩頭尖，bulge 是鼓多胖（對長度的比例）
private enum StickerPaths {
    static func leaf(from a: CGPoint, to b: CGPoint, bulge: CGFloat) -> Path {
        let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let n = CGPoint(x: -(b.y - a.y) * bulge, y: (b.x - a.x) * bulge)
        var p = Path()
        p.move(to: a)
        p.addQuadCurve(to: b, control: CGPoint(x: mid.x + n.x, y: mid.y + n.y))
        p.addQuadCurve(to: a, control: CGPoint(x: mid.x - n.x, y: mid.y - n.y))
        p.closeSubpath()
        return p
    }
}

/// 一株芽：一根莖、兩片葉（30×22 格）
private struct StickerSprout: View {
    let u: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            var stem = Path()
            stem.move(to: CGPoint(x: w * 0.5, y: h - 1.6 * u))
            stem.addQuadCurve(to: CGPoint(x: w * 0.5, y: h * 0.48), control: CGPoint(x: w * 0.58, y: h * 0.75))
            ctx.stroke(stem, with: .color(AchievementPalette.ink), style: StrokeStyle(lineWidth: 4.4 * u, lineCap: .round))
            ctx.stroke(stem, with: .color(AchievementPalette.leafDark), style: StrokeStyle(lineWidth: 2 * u, lineCap: .round))
            let base = CGPoint(x: w * 0.5, y: h * 0.5)
            let left = StickerPaths.leaf(from: base, to: CGPoint(x: w * 0.1, y: h * 0.16), bulge: 0.32)
            let right = StickerPaths.leaf(from: base, to: CGPoint(x: w * 0.92, y: h * 0.08), bulge: 0.32)
            let edge = StrokeStyle(lineWidth: 1.6 * u, lineJoin: .round)
            ctx.fill(left, with: .color(AchievementPalette.leaf))
            ctx.stroke(left, with: .color(AchievementPalette.ink), style: edge)
            ctx.fill(right, with: .color(AchievementPalette.leafDark))
            ctx.stroke(right, with: .color(AchievementPalette.ink), style: edge)
        }
        .frame(width: 30 * u, height: 22 * u) // domy-ignore: 插畫
    }
}

/// 木牌：數字寫在上面，底下一根棍子（stick 是棍子幾格長，0 不畫）
private struct StickerSign: View {
    let text: String
    let u: CGFloat
    var stick: CGFloat = 14

    var body: some View {
        let corner = 3 * u
        VStack(spacing: -1.6 * u) {
            Text(verbatim: text)
                .font(.system(size: 11 * u, weight: .heavy, design: .rounded)) // domy-ignore: 插畫
                .foregroundStyle(AchievementPalette.ink)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 3.5 * u)
                .frame(minWidth: 22 * u, minHeight: 16 * u) // domy-ignore: 插畫
                .background(AchievementPalette.wood, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(AchievementPalette.ink, lineWidth: 1.6 * u))
                .zIndex(1)
            if stick > 0 {
                Rectangle()
                    .fill(AchievementPalette.woodDark)
                    .overlay(Rectangle().strokeBorder(AchievementPalette.ink, lineWidth: 1.2 * u))
                    .frame(width: 3.6 * u, height: stick * u) // domy-ignore: 插畫
            }
        }
    }
}

/// 圓章：中間一個數字或符號
private struct StickerBadge: View {
    let text: String
    let u: CGFloat
    var diameter: CGFloat = 24
    var fill: Color = AchievementPalette.gold

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: diameter * 0.42 * u, weight: .heavy, design: .rounded)) // domy-ignore: 插畫
            .foregroundStyle(AchievementPalette.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: diameter * u, height: diameter * u)
            .background(Circle().fill(fill))
            .overlay(Circle().strokeBorder(AchievementPalette.ink, lineWidth: 1.6 * u))
    }
}

/// 氣球：上面寫數字，底下一條線（string 是線幾格長）
private struct StickerBalloon: View {
    let text: String
    let u: CGFloat
    var string: CGFloat = 24

    var body: some View {
        let length = string * u
        VStack(spacing: 0) {
            Text(verbatim: text)
                .font(.system(size: 11 * u, weight: .heavy, design: .rounded)) // domy-ignore: 插畫
                .foregroundStyle(AchievementPalette.ink)
                .frame(width: 26 * u, height: 30 * u) // domy-ignore: 插畫
                .background(Ellipse().fill(AchievementPalette.pink))
                .overlay(alignment: .topLeading) {
                    Ellipse()
                        .fill(AchievementPalette.paper.opacity(0.7))
                        .frame(width: 5 * u, height: 8 * u) // domy-ignore: 插畫
                        .offset(x: 5 * u, y: 5 * u)
                }
                .overlay(Ellipse().strokeBorder(AchievementPalette.ink, lineWidth: 1.6 * u))
            Path { p in
                p.move(to: CGPoint(x: 4 * u, y: 0))
                p.addQuadCurve(to: CGPoint(x: 4 * u, y: length), control: CGPoint(x: 8 * u, y: length * 0.5))
            }
            .stroke(AchievementPalette.ink, lineWidth: 1.2 * u)
            .frame(width: 8 * u, height: length) // domy-ignore: 插畫
        }
    }
}

/// 彩帶：紅底奶油字
private struct StickerRibbon: View {
    let text: String
    let u: CGFloat

    var body: some View {
        Text(verbatim: text)
            .font(.system(size: 9 * u, weight: .heavy, design: .rounded)) // domy-ignore: 插畫
            .foregroundStyle(AchievementPalette.paper)
            .fixedSize()
            .padding(.horizontal, 6 * u)
            .padding(.vertical, 1.5 * u)
            .background(Capsule().fill(AchievementPalette.red))
            .overlay(Capsule().strokeBorder(AchievementPalette.ink, lineWidth: 1.6 * u))
    }
}

/// 一小塊土
private struct StickerMound: View {
    let u: CGFloat
    let width: CGFloat

    var body: some View {
        Ellipse()
            .fill(AchievementPalette.soil)
            .overlay(Ellipse().strokeBorder(AchievementPalette.ink, lineWidth: 1.6 * u))
            .frame(width: width * u, height: width * 0.3 * u)
    }
}

/// 走了一半的路：前半段亮金色，後半段點點
private struct StickerTrail: View {
    let u: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let y = size.height / 2
            var done = Path()
            done.move(to: CGPoint(x: 4 * u, y: y))
            done.addLine(to: CGPoint(x: size.width / 2, y: y))
            var left = Path()
            left.move(to: CGPoint(x: size.width / 2 + 5 * u, y: y))
            left.addLine(to: CGPoint(x: size.width - 4 * u, y: y))
            ctx.stroke(done, with: .color(AchievementPalette.ink), style: StrokeStyle(lineWidth: 6.4 * u, lineCap: .round))
            ctx.stroke(done, with: .color(AchievementPalette.gold), style: StrokeStyle(lineWidth: 3.4 * u, lineCap: .round))
            ctx.stroke(left, with: .color(AchievementPalette.ink.opacity(0.6)),
                       style: StrokeStyle(lineWidth: 2.6 * u, lineCap: .round, dash: [0.1 * u, 5 * u]))
        }
        .frame(width: 80 * u, height: 10 * u) // domy-ignore: 插畫
    }
}

/// 竹籃的裡面（深色的口），擺在籃子裡的東西後面
private struct StickerBasketBack: View {
    let u: CGFloat
    let width: CGFloat

    var body: some View {
        Ellipse()
            .fill(AchievementPalette.basketInside)
            .overlay(Ellipse().strokeBorder(AchievementPalette.ink, lineWidth: 1.6 * u))
            .frame(width: width * u, height: width * 0.22 * u)
    }
}

/// 竹籃的前面：上寬下窄、編織紋、一圈口緣
private struct StickerBasketFront: View {
    let u: CGFloat
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let line = 1.8 * u
            let w = size.width
            let h = size.height
            var shape = Path()
            shape.move(to: CGPoint(x: line, y: line))
            shape.addLine(to: CGPoint(x: w - line, y: line))
            shape.addLine(to: CGPoint(x: w * 0.86, y: h - line))
            shape.addLine(to: CGPoint(x: w * 0.14, y: h - line))
            shape.closeSubpath()
            ctx.fill(shape, with: .color(AchievementPalette.basket))
            // 編織：三條橫的、幾條斜的，只畫在籃子裡
            var weave = Path()
            for i in 1...3 {
                let y = line + (h - line * 2) * CGFloat(i) / 4
                weave.move(to: CGPoint(x: 0, y: y))
                weave.addLine(to: CGPoint(x: w, y: y))
            }
            for i in 0...8 {
                let x = w * CGFloat(i) / 8
                weave.move(to: CGPoint(x: x, y: 0))
                weave.addLine(to: CGPoint(x: x + (w * 0.5 - x) * 0.25, y: h))
            }
            var inside = ctx
            inside.clip(to: shape)
            inside.stroke(weave, with: .color(AchievementPalette.basketDark), lineWidth: 1.4 * u)
            ctx.stroke(shape, with: .color(AchievementPalette.ink), style: StrokeStyle(lineWidth: line, lineJoin: .round))
            // 口緣
            let rim = Path(roundedRect: CGRect(x: line, y: line, width: w - line * 2, height: 6 * u), cornerRadius: 3 * u) // domy-ignore: 插畫
            ctx.fill(rim, with: .color(AchievementPalette.basketDark))
            ctx.stroke(rim, with: .color(AchievementPalette.ink), lineWidth: line)
        }
        .frame(width: width * u, height: height * u)
    }
}

/// 板子：夾子、一張紙、四格都打勾
private struct StickerClipboard: View {
    let u: CGFloat

    var body: some View {
        Canvas { ctx, size in
            let line = 1.6 * u
            let w = size.width
            let h = size.height
            let board = Path(roundedRect: CGRect(x: line, y: 3 * u, width: w - line * 2, height: h - 3 * u - line),
                             cornerRadius: 3 * u) // domy-ignore: 插畫
            ctx.fill(board, with: .color(AchievementPalette.woodDark))
            ctx.stroke(board, with: .color(AchievementPalette.ink), lineWidth: line)
            let paper = Path(roundedRect: CGRect(x: 4 * u, y: 8 * u, width: w - 8 * u, height: h - 12 * u),
                             cornerRadius: 1.5 * u) // domy-ignore: 插畫
            ctx.fill(paper, with: .color(AchievementPalette.paper))
            ctx.stroke(paper, with: .color(AchievementPalette.ink), lineWidth: line * 0.7)
            let clip = Path(roundedRect: CGRect(x: w * 0.3, y: line * 0.6, width: w * 0.4, height: 6 * u), cornerRadius: 2 * u) // domy-ignore: 插畫
            ctx.fill(clip, with: .color(AchievementPalette.gold))
            ctx.stroke(clip, with: .color(AchievementPalette.ink), lineWidth: line)
            // 四列：小方框打勾＋一條線
            let top = 11 * u
            let row = (h - 11 * u - 6 * u) / 4
            for i in 0..<4 {
                let y = top + row * (CGFloat(i) + 0.5)
                let box = Path(CGRect(x: 7 * u, y: y - 2.2 * u, width: 4.4 * u, height: 4.4 * u))
                ctx.stroke(box, with: .color(AchievementPalette.ink), lineWidth: line * 0.6)
                var tick = Path()
                tick.move(to: CGPoint(x: 7.6 * u, y: y))
                tick.addLine(to: CGPoint(x: 9.2 * u, y: y + 1.8 * u))
                tick.addLine(to: CGPoint(x: 12.6 * u, y: y - 3 * u))
                ctx.stroke(tick, with: .color(AchievementPalette.leafDark),
                           style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
                var text = Path()
                text.move(to: CGPoint(x: 15 * u, y: y))
                text.addLine(to: CGPoint(x: w - 7 * u, y: y))
                ctx.stroke(text, with: .color(AchievementPalette.ink.opacity(0.45)),
                           style: StrokeStyle(lineWidth: line * 0.8, lineCap: .round))
            }
        }
        .frame(width: 28 * u, height: 36 * u) // domy-ignore: 插畫
    }
}
