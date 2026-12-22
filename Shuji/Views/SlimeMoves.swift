import SwiftUI

// 牠會的七個動作（docs/史萊姆-不無聊五樣-規格.md「學會動作」）。
// 只用縮放、旋轉、位移和幾顆圓泡泡，不加新圖；曲線都從 Feel 取。
// 一個動作拆成幾步，每一步換一個樣子、等一下再換下一步，整段 0.6 到 1.2 秒。
// 打開「減少動態效果」時不做。

/// 動作做到某一刻的樣子。位移是「身體寬」的倍數，掛上去的時候再乘體型
struct SlimeMovePose: Equatable {
    var wide: CGFloat = 1
    var tall: CGFloat = 1
    /// 在平面上轉幾度（打滾、裝睡歪一下）
    var turn: Double = 0
    /// 繞著直的軸轉幾度（轉圈）
    var flip: Double = 0
    /// 往右滑多少、離地多少
    var slide: CGFloat = 0
    var lift: CGFloat = 0
    /// 泡泡飄到哪（0 剛冒出來、1 飄到頂）、看不看得到
    var puff: CGFloat = 0
    var puffOn: Double = 0
    /// 頭上頂的那一顆：拋多高、看不看得到
    var toss: CGFloat = 0
    var propOn: Double = 0

    static let rest = SlimeMovePose()

    /// 動作做到一半的樣子（截圖用，畫板 Fun-Learn 是滾到 160 度）
    static func peak(_ move: SlimeMove?) -> SlimeMovePose {
        var p = SlimeMovePose()
        guard let move else { return p }
        switch move {
        case .bubble:
            p.puff = 0.6
            p.puffOn = 0.9
        case .flat:
            p.wide = 1.45
            p.tall = 0.5
        case .roll:
            p.turn = 160
        case .hop:
            p.lift = SlimeMoveScript.hopLift
            p.wide = 0.92
            p.tall = 1.1
        case .spin:
            p.flip = 140
        case .nap:
            p.wide = 1.08
            p.tall = 0.86
            p.turn = 7
            p.puff = 0.5
            p.puffOn = 0.9
        case .carry:
            p.toss = SlimeMoveScript.tossLift
            p.propOn = 1
        }
        return p
    }
}

/// 一步：換成什麼樣子、用哪條曲線（nil 是直接換）、換完等幾秒
struct SlimeMoveStep {
    var wait: Double
    var curve: Animation?
    var change: (inout SlimeMovePose) -> Void
}

enum SlimeMoveScript {
    /// 彈高離地多少、頭上那顆拋多高（身體寬的倍數）
    static let hopLift: CGFloat = 0.3
    static let tossLift: CGFloat = 0.3
    /// 泡泡慢慢飄：比換頁那條慢
    private static var drift: Animation { Feel.transition.speed(0.6) }

    private static func step(_ wait: Double, _ curve: Animation?,
                             _ change: @escaping (inout SlimeMovePose) -> Void) -> SlimeMoveStep {
        SlimeMoveStep(wait: wait, curve: curve, change: change)
    }

    /// 每個動作的幾步。最後一步做完，看起來要跟站著一樣（轉滿 360 度也算）
    static func steps(_ move: SlimeMove) -> [SlimeMoveStep] {
        switch move {
        case .bubble:
            // 鼓一下，三顆泡泡從嘴邊飄上去。約 1 秒
            return [
                step(0.12, Feel.press) { $0.wide = 1.06; $0.tall = 0.94 },
                step(0, nil) { $0.puff = 0; $0.puffOn = 1 },
                step(0.85, drift) { $0.wide = 1; $0.tall = 1; $0.puff = 1; $0.puffOn = 0 },
            ]
        case .flat:
            // 攤成一片，停一下彈回來。約 0.9 秒
            return [
                step(0.45, Feel.press) { $0.wide = 1.45; $0.tall = 0.5 },
                step(0.45, Feel.open) { $0.wide = 1; $0.tall = 1 },
            ]
        case .roll:
            // 往旁邊滾半圈、再滾回來，剛好一圈。約 1.1 秒
            return [
                step(0.45, Feel.transition) { $0.turn = 180; $0.slide = 0.22 },
                step(0.65, Feel.transition) { $0.turn = 360; $0.slide = 0 },
            ]
        case .hop:
            // 蹲、彈起來、落地壓一下。約 0.9 秒
            return [
                step(0.14, Feel.press) { $0.wide = 1.12; $0.tall = 0.82 },
                step(0.26, Feel.change) { $0.lift = hopLift; $0.wide = 0.92; $0.tall = 1.1 },
                step(0.2, Feel.press) { $0.lift = 0; $0.wide = 1.1; $0.tall = 0.86 },
                step(0.3, Feel.open) { $0.wide = 1; $0.tall = 1 },
            ]
        case .spin:
            // 原地轉一圈，轉的時候腳離地一點。約 0.9 秒
            return [
                step(0.4, Feel.transition) { $0.flip = 180; $0.lift = 0.05 },
                step(0.5, Feel.transition) { $0.flip = 360; $0.lift = 0 },
            ]
        case .nap:
            // 歪一邊癱下去，頭上飄幾顆小泡泡，再坐起來。約 1.2 秒
            return [
                step(0.2, Feel.transition) { $0.wide = 1.08; $0.tall = 0.86; $0.turn = 7 },
                step(0, nil) { $0.puff = 0; $0.puffOn = 1 },
                step(0.7, drift) { $0.puff = 1; $0.puffOn = 0 },
                step(0.3, Feel.open) { $0.wide = 1; $0.tall = 1; $0.turn = 0 },
            ]
        case .carry:
            // 頭上多一顆，蹲一下把它頂起來、接住。約 1.1 秒
            return [
                step(0, nil) { $0.toss = 0; $0.propOn = 1 },
                step(0.16, Feel.press) { $0.wide = 1.08; $0.tall = 0.86 },
                step(0.3, Feel.open) { $0.wide = 0.96; $0.tall = 1.06; $0.toss = tossLift },
                step(0.3, Feel.change) { $0.wide = 1; $0.tall = 1; $0.toss = 0 },
                step(0.3, Feel.change) { $0.propOn = 0 },
            ]
        }
    }
}

/// 掛在 SlimeView 外面：play 每加一，就把 move 那個動作做一次。
/// 今天頁學會那一刻做一次（TodayStage），捏完放開做一個（SlimeSqueeze）
struct SlimeMoveFX: ViewModifier {
    var look: SlimeLook
    /// 位子多寬（點），跟 SlimeView 的 width 一樣
    var width: CGFloat
    var move: SlimeMove?
    var play: Int
    /// 截圖用：停在做到一半的樣子，不動
    var frozen: Bool = false
    @State private var pose: SlimeMovePose = SlimeMovePose.rest
    @State private var task: Task<Void, Never>? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shape: SlimeShape = SlimeShape.of(look.kind)
        let scale: CGFloat = SlimeView.bodyScale(look.stage)
        let bottom: CGFloat = CGFloat(shape.bottom)
        // 壓扁、拉高的支點在腳底；滾和轉繞著身體正中間
        let feet: UnitPoint = UnitPoint(x: 0.5, y: bottom)
        let core: UnitPoint = UnitPoint(x: 0.5, y: bottom * (1 - scale / 2))
        let shown: SlimeMovePose = frozen ? SlimeMovePose.peak(move) : pose
        let girth: CGFloat = width * scale
        return content
            .scaleEffect(x: shown.wide, y: shown.tall, anchor: feet)
            .rotationEffect(Angle.degrees(shown.turn), anchor: core)
            .rotation3DEffect(Angle.degrees(shown.flip), axis: (x: 0, y: 1, z: 0), anchor: core, perspective: 0)
            .offset(x: shown.slide * girth, y: -shown.lift * girth)
            .overlay(alignment: .topLeading) { extras(shown, shape: shape, scale: scale) }
            .onChange(of: play) { _, _ in start() }
            .onDisappear { stop() }
    }

    // MARK: 泡泡、頭上那一顆

    /// 三顆泡泡各自往哪偏、飄多高、多大（都是身體寬的倍數）
    private static let puffs: [(dx: CGFloat, rise: CGFloat, r: CGFloat)] = [
        (dx: -0.10, rise: 0.34, r: 0.05), (dx: 0.04, rise: 0.46, r: 0.035), (dx: 0.14, rise: 0.30, r: 0.045),
    ]

    @ViewBuilder
    private func extras(_ p: SlimeMovePose, shape: SlimeShape, scale: CGFloat) -> some View {
        let girth: CGFloat = width * scale
        // 頭頂在位子裡的哪裡
        let head: CGPoint = SlimeView.spot(shape.head, look: look, width: width)
        ZStack(alignment: .topLeading) {
            if move == .bubble || move == .nap {
                // 吐泡泡從嘴邊冒，裝睡從頭頂往右上飄
                let from: CGPoint = move == .bubble
                    ? SlimeView.mouth(look, width: width)
                    : CGPoint(x: head.x + girth * 0.2, y: head.y + girth * 0.06)
                ForEach(0..<SlimeMoveFX.puffs.count, id: \.self) { i in
                    let puff = SlimeMoveFX.puffs[i]
                    let side: CGFloat = puff.r * 2 * girth
                    Circle()
                        .fill(shape.lite.opacity(0.75))
                        .overlay { Circle().strokeBorder(shape.spot, lineWidth: max(1, girth * 0.008)) }
                        .frame(width: side, height: side)
                        .scaleEffect(0.4 + 0.6 * p.puff)
                        .position(x: from.x + puff.dx * girth * (0.3 + p.puff),
                                  y: from.y - puff.rise * girth * p.puff)
                }
                .opacity(p.puffOn)
            }
            if move == .carry {
                // 頭低下去的時候這一顆跟著下去
                let feet: CGFloat = width * CGFloat(shape.ratio) * CGFloat(shape.bottom)
                let top: CGFloat = feet - (feet - head.y) * p.tall
                let side: CGFloat = girth * 0.2
                Circle()
                    .fill(shape.spot)
                    .overlay(alignment: .topLeading) {
                        Circle()
                            .fill(Color.white.opacity(0.55))
                            .frame(width: side * 0.26, height: side * 0.26)
                            .offset(x: side * 0.22, y: side * 0.18)
                    }
                    .frame(width: side, height: side)
                    .position(x: head.x, y: top - side * 0.4 - p.toss * girth)
                    .opacity(p.propOn)
            }
        }
        .frame(width: width, height: width * CGFloat(shape.ratio), alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: 一步一步做

    private func start() {
        stop()
        guard let move, !reduceMotion, !frozen else { return }
        let steps: [SlimeMoveStep] = SlimeMoveScript.steps(move)
        task = Task { @MainActor in
            for step in steps {
                guard !Task.isCancelled else { return }
                var next: SlimeMovePose = pose
                step.change(&next)
                if let curve: Animation = step.curve {
                    withAnimation(curve) { pose = next }
                } else {
                    snap(next)
                }
                if step.wait > 0 {
                    try? await Task.sleep(for: .seconds(step.wait))
                }
            }
            guard !Task.isCancelled else { return }
            // 轉滿一圈的收回 0 度，看起來一樣，不用動畫
            snap(SlimeMovePose.rest)
        }
    }

    private func stop() {
        task?.cancel()
        task = nil
        snap(SlimeMovePose.rest)
    }

    /// 直接換，不要動畫
    private func snap(_ p: SlimeMovePose) {
        var quiet = Transaction()
        quiet.disablesAnimations = true
        withTransaction(quiet) { pose = p }
    }
}
