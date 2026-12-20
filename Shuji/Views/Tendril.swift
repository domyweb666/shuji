import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// 從指尖長出來的那條藤（手感第 2 點，2026-12-20）：按著時從手指按的地方往上長，伸到藤上下一節的位置；
/// 按滿那一刻「啵」一聲，尾巴離開手指縮進那一節。座標原點在地瓜中心，單位是點。
enum Tendril {
    /// 按滿之後幾秒縮完
    static let snapSeconds: Double = 0.35

    /// 曲線上 u（0 是手指、1 是那一節）的位置：先往上，再從右邊彎回來接上
    static func point(_ u: Double, from a: CGPoint, to b: CGPoint) -> CGPoint {
        let rise = Double(a.y - b.y)
        let c1 = CGPoint(x: Double(a.x) + 24, y: Double(a.y) - rise * 0.45)
        let c2 = CGPoint(x: Double(b.x) + 52, y: Double(b.y) + rise * 0.25)
        let v = 1 - u
        let w0 = v * v * v
        let w1 = 3 * v * v * u
        let w2 = 3 * v * u * u
        let w3 = u * u * u
        let x = w0 * Double(a.x) + w1 * Double(c1.x) + w2 * Double(c2.x) + w3 * Double(b.x)
        let y = w0 * Double(a.y) + w1 * Double(c1.y) + w2 * Double(c2.y) + w3 * Double(b.y)
        return CGPoint(x: x, y: y)
    }

    /// 畫從 lo 到 hi 那一段。p 是按到哪，tb 是按滿後幾秒
    static func draw(_ g: inout GraphicsContext, p: Double, tb: Double?, from a: CGPoint, to b: CGPoint, garden: Theme.Garden) {
        var lo = 0.0
        var end = b
        if let tb {
            guard tb < snapSeconds else { return }
            lo = HoldFX.easeOut(tb / snapSeconds)
            // 記好那一刻藤往左捲一節，接點跟著走（跟 VineModel 的鏡頭同一個速度）
            end.x -= CGFloat(VineModel.spacing * (1 - exp(-3 * tb)))
        }
        let hi = tb == nil ? HoldFX.clamp01(p) : 1
        guard hi - lo > 0.01 else { return }
        var line = Path()
        let steps = 36
        for i in 0...steps {
            let pt = point(lo + (hi - lo) * Double(i) / Double(steps), from: a, to: end)
            if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
        }
        g.stroke(line, with: .color(garden.vine), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        // 沿路冒出來的小葉子，左右交錯
        for (k, u) in [0.3, 0.52, 0.74].enumerated() where u > lo && u < hi {
            let grown = HoldFX.clamp01((hi - u) / 0.16)
            let side = k % 2 == 0 ? 1.0 : -1.0
            leaf(&g, at: point(u, from: a, to: end), side: side, size: 15 * grown, garden: garden)
        }
        // 尖端一顆嫩芽
        let tip = point(hi, from: a, to: end)
        let r = 4.5
        g.fill(Path(ellipseIn: CGRect(x: Double(tip.x) - r, y: Double(tip.y) - r, width: r * 2, height: r * 2)),
               with: .color(garden.leaf))
    }

    private static func leaf(_ g: inout GraphicsContext, at p: CGPoint, side: Double, size: Double, garden: Theme.Garden) {
        guard size > 0.5 else { return }
        var shape = Path()
        shape.move(to: .zero)
        shape.addQuadCurve(to: CGPoint(x: size, y: 0), control: CGPoint(x: size * 0.5, y: -size * 0.6))
        shape.addQuadCurve(to: .zero, control: CGPoint(x: size * 0.5, y: size * 0.6))
        var l = g
        l.translateBy(x: p.x, y: p.y)
        l.rotate(by: .radians(side > 0 ? -0.5 : Double.pi + 0.5))
        l.fill(shape, with: .color(garden.leaf))
    }
}

/// 那條藤的畫布。疊在地瓜上面，不佔版面、不擋手指、讀屏不唸
struct TendrilCanvas: View {
    var p: Double
    var tb: Double?
    var finger: CGPoint
    var node: CGPoint
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { ctx, size in
            var g = ctx
            g.translateBy(x: size.width / 2, y: size.height / 2)
            Tendril.draw(&g, p: p, tb: tb, from: finger, to: node, garden: Theme.garden(scheme))
        }
        .frame(width: HoldFX.canvasSize.width, height: HoldFX.canvasSize.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 手指最後一次碰下去的位置（離地瓜中心多遠）
final class FingerSpot {
    var point: CGPoint = .zero
}

/// 只看手指碰在哪，不參與手勢：掛在視窗上的辨識器記下位置就馬上放棄，捲動、換頁、按住都照舊。
/// LongPressGesture 不給位置；另外加 DragGesture 會跟左右滑換頁搶手指，所以用這個
struct FingerProbe: UIViewRepresentable {
    let spot: FingerSpot

    func makeUIView(context: Context) -> FingerProbeView {
        let view = FingerProbeView()
        view.isUserInteractionEnabled = false
        view.spot = spot
        return view
    }

    func updateUIView(_ view: FingerProbeView, context: Context) {
        view.spot = spot
    }
}

final class FingerProbeView: UIView {
    var spot: FingerSpot?
    private var watcher: TouchWatcher?

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if let watcher { watcher.view?.removeGestureRecognizer(watcher) }
        watcher = nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let window else { return }
        let w = TouchWatcher(target: nil, action: nil)
        w.cancelsTouchesInView = false
        w.delaysTouchesBegan = false
        w.delaysTouchesEnded = false
        w.onTouch = { [weak self] touch in
            guard let self else { return }
            let p = touch.location(in: self)
            // 碰在別的地方（換頁、按鈕）不記
            guard self.bounds.contains(p) else { return }
            self.spot?.point = CGPoint(x: p.x - self.bounds.midX, y: p.y - self.bounds.midY)
        }
        window.addGestureRecognizer(w)
        watcher = w
    }
}

private final class TouchWatcher: UIGestureRecognizer {
    var onTouch: ((UITouch) -> Void)?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { onTouch?(touch) }
        state = .failed
    }
}
