import SwiftUI

/// B 的地瓜（橫躺、長條彎身、一根細根往上）。open：縱切攤開。
/// 成就貼紙（PotatoFace、StickerArt.swift）在畫。
/// 插畫座標照畫布（寬 380 高 400），地瓜身體中心在 (194, 222)。
struct PotatoArt: View {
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
    /// 往上那根細根的根尖（畫布座標），整顆、剝開都一樣
    static let rootTip = CGPoint(x: 150, y: 106)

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
    }

    private func drawOpen(_ g: inout GraphicsContext) {
        // 熱氣不畫在這裡。剝開了根還在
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

/// 牠吃的地瓜（2026-12-26 多米：果凍看不出是什麼，換回地瓜）。長按鈕、飛向牠的那一顆、罐子、便當、週報共用。
/// 不用上面那顆 PotatoArt：它太扁太尖，縮小了像杏仁。這顆是左邊圓、右邊一條小尾巴、紅皮。
/// heat 0 到 1：皮從左邊剝到一半，露出黃色的肉；open 就是剝好的（等於 heat 1）。
/// 位子是 寬 size、高 size × 0.7。純裝飾，讀屏不唸
struct FeedPotato: View {
    var size: CGFloat = HomeSize.dropInButton
    var open: Bool = false
    var heat: CGFloat = 0

    /// 高是寬的幾成
    static let squat: CGFloat = 0.7

    var body: some View {
        let peel: CGFloat = open ? 1 : min(1, max(0, heat))
        Canvas { ctx, box in
            var g: GraphicsContext = ctx
            g.scaleBy(x: box.width / 100, y: box.width / 100)
            var inside: GraphicsContext = g
            inside.clip(to: FeedShape.body)
            inside.fill(FeedShape.body, with: .color(Theme.feedSkin))
            inside.fill(FeedShape.shade, with: .color(.black.opacity(0.16)))
            inside.stroke(FeedShape.shine, with: .color(.white.opacity(0.45)),
                          style: StrokeStyle(lineWidth: 4, lineCap: .round))
            inside.stroke(FeedShape.marks, with: .color(Theme.feedLine),
                          style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            if peel > 0.001 {
                let x: CGFloat = 56 * peel - 10
                inside.fill(FeedShape.peeled(to: x + 4), with: .color(Theme.bakedRim))
                inside.fill(FeedShape.peeled(to: x), with: .color(Theme.bakedFlesh))
                var core: GraphicsContext = inside
                core.clip(to: FeedShape.peeled(to: x - 5))
                core.fill(FeedShape.core, with: .color(Theme.bakedCore))
            }
            g.stroke(FeedShape.body, with: .color(Theme.feedLine),
                     style: StrokeStyle(lineWidth: 3.4, lineJoin: .round))
        }
        .frame(width: size, height: size * FeedPotato.squat)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// FeedPotato 的外形，畫布是 100 × 70
private enum FeedShape {
    static let body: Path = BShape.curves([
        (4, 42), (3, 24), (15, 9), (33, 10), (43, 10.5), (47, 14), (57, 13), (71, 12), (79, 17), (86, 14),
        (91, 12), (97, 12), (97, 16), (97, 22), (91, 25), (88, 33), (83, 49), (70, 59), (53, 60),
        (45, 60.5), (40, 64), (29, 63), (13, 62), (5, 55), (4, 42),
    ])
    /// 下緣的陰影
    static let shade: Path = BShape.curves([
        (0, 52), (25, 62), (60, 60), (100, 24), (100, 60), (60, 75), (0, 70), (0, 65), (0, 60), (0, 52),
    ])
    static let shine: Path = BShape.curves([(58, 21), (66, 20), (72, 23), (79, 22)], close: false)
    /// 皮上三道短紋
    static let marks: Path = {
        var p = Path()
        let lines: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(68, 35, 74, 36), (76, 28, 81, 27), (62, 47, 68, 46)]
        for l in lines {
            p.move(to: CGPoint(x: l.0, y: l.1))
            p.addLine(to: CGPoint(x: l.2, y: l.3))
        }
        return p
    }()
    static let core: Path = BShape.curves([
        (11, 40), (11, 26), (20, 17), (33, 18), (60, 18), (60, 48), (40, 50), (22, 54), (11, 52), (11, 40),
    ])

    /// 剝到 x 為止的那一塊，右邊是撕開的鋸齒
    static func peeled(to x: CGFloat) -> Path {
        let teeth: [(CGFloat, CGFloat)] = [(8, -2), (0, 10), (7, 21), (-2, 32), (6, 43), (-3, 54), (4, 72)]
        var p = Path()
        p.move(to: CGPoint(x: -20, y: -5))
        for t in teeth { p.addLine(to: CGPoint(x: x + t.0, y: t.1)) }
        p.addLine(to: CGPoint(x: -20, y: 75))
        p.closeSubpath()
        return p
    }
}

/// 有眼睛的 B：成就貼紙的主角（StickerArt.swift）在用。照位子塞滿置中，位子由呼叫的地方給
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

/// 木櫃上的長按鈕：按住一秒半，進度從左往右填滿就記今天做了；提早放開就縮回去。
/// 這是整個 app 唯一的核心動作，刻意要「按住」而不是「點一下」。
/// 外觀是 HoldPill（HomeKit.swift）；這裡接手勢、計時、三段震動、讀屏，和聚到地瓜上的光（HoldFX.swift）。
/// 按滿之後地瓜飛進牠嘴裡、炸開那一下、換成「今天做了」都由 TodayStage 接手（這顆按鈕那時已經換掉了）。
/// 2026-12-23 介面重新規劃：原本的圓盤和地瓜今天頁不用了，型別也拿掉了。
struct HoldButton: View {
    /// 按鈕上的字
    var title: String
    /// 聚過來的光的顏色、亮面色：這隻史萊姆的（蛋就是蛋殼色）
    var jelly: Color
    var lite: Color
    /// 只給讀屏
    var hint: String
    /// 地瓜在螢幕上的哪裡（.global）。按滿那一刻 TodayStage 讓它從這裡飛到牠嘴邊
    var onDrop: ((CGRect) -> Void)? = nil
    var onComplete: () -> Void

    /// 三段震動的前兩下；第三下在記好那一刻
    @State private var beatTask: Task<Void, Never>? = nil
    /// 截圖用：固定停在按到一半的樣子
    @Environment(\.holdPreview) private var preview

    @GestureState private var pressing = false
    @State private var startTime: Date? = nil
    @State private var releaseTime: Date? = nil
    @State private var releaseProgress: CGFloat = 0
    /// 按滿了：換成「今天做了」之前進度停在滿的，不閃回空的
    @State private var full = false
    @State private var resetTask: Task<Void, Never>? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let duration: TimeInterval = FeelMath.holdSeconds
    private static let resetDuration: TimeInterval = 0.25
    private var duration: TimeInterval { HoldButton.duration }
    private var resetDuration: TimeInterval { HoldButton.resetDuration }

    /// 特效整個縮一點：中心在按鈕左邊的地瓜上，照原本的大小光條會射到螢幕外面。真機看了再調
    static let fxScale: CGFloat = 0.75

    var body: some View {
        TimelineView(.animation(paused: startTime == nil && releaseTime == nil)) { timeline in
            let p = progress(at: timeline.date)
            // 粒子照這個時間動。取餘數讓數字保持小，三角函數才準
            let clock = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1000)
            HoldPill(title: title, progress: p)
                .overlay { marks(p: p, clock: clock) }
        }
        .frame(width: HomeSize.holdWidth, height: Theme.mainButton)
        .contentShape(Capsule())
        .gesture(
            LongPressGesture(minimumDuration: duration, maximumDistance: 40)
                .updating($pressing) { value, state, _ in state = value }
                .onEnded { _ in complete() }
        )
        .onChange(of: pressing) { _, isPressing in
            if isPressing {
                resetTask?.cancel()
                full = false
                releaseTime = nil
                startTime = Date()
                startBeats()
                SoundPlayer.shared.prime()
            } else if let s = startTime {
                // 放開（沒按滿）：進度從現在的位置縮回去
                releaseProgress = min(1, CGFloat(Date().timeIntervalSince(s) / duration))
                releaseTime = Date()
                startTime = nil
                beatTask?.cancel()
                scheduleResetEnd()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("按住一秒半，記今天做了")
        .accessibilityHint(hint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { complete() }
    }

    /// 跟 HoldPill 裡面同一種排法（地瓜、字，置中），只為了知道地瓜在哪：
    /// 聚過來的光對準它，脹大、發抖的那一顆也疊在它上面。字只佔位子不畫
    private func marks(p: CGFloat, clock: Double) -> some View {
        let moving: Bool = !reduceMotion && p > 0
        let shake: CGSize = moving ? HoldFX.tremble(p: Double(p), clock: clock) : CGSize.zero
        let swell: CGFloat = moving ? CGFloat(HoldFX.swell(Double(p))) : 1
        return HStack(spacing: Sp.s3) {
            FeedPotato(heat: p)
                .scaleEffect(swell)
                .offset(shake)
                .opacity(moving ? 1 : 0)
                .background {
                    if moving {
                        HoldFXCanvas(layer: .charge, p: Double(p), clock: clock, tb: nil, reduceMotion: false,
                                     jelly: jelly, lite: lite)
                            .scaleEffect(HoldButton.fxScale)
                    }
                }
                .background {
                    GeometryReader { geo in
                        let frame: CGRect = geo.frame(in: .global)
                        Color.clear
                            .onAppear { onDrop?(frame) }
                            .onChange(of: frame) { _, now in onDrop?(now) }
                    }
                }
            Text(title)
                .domyType(Ty.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .hidden()
        }
        .padding(.horizontal, Sp.s4)
        .frame(width: HomeSize.holdWidth, height: Theme.mainButton)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

    private func progress(at date: Date) -> CGFloat {
        if let preview { return CGFloat(preview) }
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
        beatTask?.cancel()
        resetTask?.cancel()
        startTime = nil
        releaseTime = nil
        releaseProgress = 0
        full = true
        onComplete()
        // 沒記成（按鈕還在）就放回去
        scheduleResetEnd()
    }
}

private struct HoldPreviewKey: EnvironmentKey {
    static let defaultValue: Double? = nil
}

extension EnvironmentValues {
    /// 截圖測試用：長按鈕固定停在按到這麼多（0 到 1）的樣子；nil 照平常
    var holdPreview: Double? {
        get { self[HoldPreviewKey.self] }
        set { self[HoldPreviewKey.self] = newValue }
    }
}
