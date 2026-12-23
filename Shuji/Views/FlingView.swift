import SwiftUI

// 彈出窗外的畫面（2026-12-23）：虛線預告、飛的那一隻。路怎麼飛在 Core/Fling.swift，這裡只照時間畫。

/// 正在飛的那一趟
struct SlimeFlight: Equatable {
    var path: FlingPath
    var start: Date
}

/// 拉著的時候的虛線預告：越遠越小、越淡
struct FlingDots: View {
    var pull: FlingPull
    /// 牠的腳在窗景圖的哪裡
    var from: Double
    var place: HomeWindow
    /// 畫在身體中間那麼高
    var lift: CGFloat

    private static let dot: CGFloat = 10 // domy-ignore: 插畫尺寸

    var body: some View {
        let points: [(x: Double, y: Double)] = FlingPath.preview(pull, from: from)
        Canvas { ctx, _ in
            for (i, p) in points.enumerated() {
                let at: CGPoint = place.point(p.x, p.y)
                let r: CGFloat = FlingDots.dot / 2 * (1 - 0.06 * CGFloat(i))
                let circle = Path(ellipseIn: CGRect(x: at.x - r, y: at.y - lift - r, width: r * 2, height: r * 2))
                ctx.fill(circle, with: .color(.white.opacity(0.95 - 0.06 * Double(i))))
                ctx.stroke(circle, with: .color(.black.opacity(0.18)), lineWidth: 1)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 在飛的那一隻：從窗台變小飛出去，落地跳兩下。後面拖一小段尾巴，落地一圈白
struct SlimeFlightView: View {
    var flight: SlimeFlight
    var look: SlimeLook
    /// 牠在窗台上的位子多大
    var size: CGSize
    var place: HomeWindow

    private static let tailSeconds: Double = 0.24
    private static let ringSeconds: Double = 0.4

    var body: some View {
        let foot = CGFloat(SlimeShape.of(look.kind).bottom)
        let feet = UnitPoint(x: 0.5, y: foot)
        let drawn: CGFloat = size.width * SlimeView.bodyScale(look.stage)
        TimelineView(.animation) { timeline in
            let t: Double = max(0, timeline.date.timeIntervalSince(flight.start))
            let f: FlingPath.Frame = flight.path.frame(at: t)
            let at: CGPoint = place.point(f.x, f.y)
            let scale: CGFloat = CGFloat(f.width) * place.picture.width / max(1, drawn)
            let landed: Bool = t > (flight.path.events.first { $0.bump == .land(1) }?.time ?? 0)
            ZStack {
                Canvas { ctx, _ in
                    tail(&ctx, t)
                    rings(&ctx, t)
                }
                SlimeView(look: look, width: size.width, moving: false)
                    .environment(\.slimeMood, f.rising ? .squeeze : (landed ? .happy : nil))
                    .scaleEffect(x: scale / CGFloat(f.tall.squareRoot()), y: scale * CGFloat(f.tall), anchor: feet)
                    .rotationEffect(.radians(f.turn), anchor: feet)
                    .position(x: at.x, y: at.y + size.height * (0.5 - foot))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tail(_ ctx: inout GraphicsContext, _ now: Double) {
        let tint: Color = SlimeShape.of(look.kind).lite
        for i in 1...8 {
            let age: Double = SlimeFlightView.tailSeconds * Double(i) / 8
            guard now > age else { return }
            let f: FlingPath.Frame = flight.path.frame(at: now - age)
            let w: CGFloat = CGFloat(f.width) * place.picture.width
            let at: CGPoint = place.point(f.x, f.y)
            let fade: Double = 1 - Double(i) / 9
            let r: CGFloat = w * 0.28 * CGFloat(fade)
            ctx.fill(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - w * 0.35 - r, width: r * 2, height: r * 2)),
                     with: .color(tint.opacity(0.4 * fade)))
        }
    }

    private func rings(_ ctx: inout GraphicsContext, _ now: Double) {
        for event in flight.path.events {
            guard case .land(let power) = event.bump else { continue }
            let age: Double = now - event.time
            guard age >= 0, age < SlimeFlightView.ringSeconds else { continue }
            let q = CGFloat(age / SlimeFlightView.ringSeconds)
            let w: CGFloat = CGFloat(FlingPath.far) * place.picture.width
            let at: CGPoint = place.point(event.x, event.y)
            let rx: CGFloat = w * (0.4 + 0.6 * q)
            let ry: CGFloat = w * (0.12 + 0.2 * q)
            ctx.stroke(Path(ellipseIn: CGRect(x: at.x - rx, y: at.y - ry, width: rx * 2, height: ry * 2)),
                       with: .color(.white.opacity(0.8 * power * Double(1 - q))), lineWidth: 2)
        }
    }
}
