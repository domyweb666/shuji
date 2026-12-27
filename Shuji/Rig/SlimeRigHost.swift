import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

// 窗台那隻接上捏捏史萊姆的物理（2026-12-27，多米真機：不能用兩隻手指掰開）。
// 物理本體是整檔搬來的 SlimeRig.swift；這個檔是接的那一層，照捏捏史萊姆的 SlimeView.swift 寫：
// 多指觸控（每根手指各自送進物理）、每格往前算、把結果畫出來、事件轉成聲音和震動。
// 跟那邊不一樣的只有畫法：那邊畫一團果凍，這邊把牠平常那張圖貼在物理的網格上（SlimeRigSkin.swift），顏色、臉、穿戴都照舊。
//
// 平常（沒人碰）畫面上是 SwiftUI 的 SlimeView，這一層是空的、也不算物理。手指一碰才換成這一層；
// 放開、停穩之後滑回原位，再換回 SlimeView。分成兩隻的時候等牠們自己合回去，等太久就直接收掉，不存檔。

/// 兩塊畫面（畫的那一塊、收手指的那一塊）靠這個找到對方
final class SlimeRigLink {
    weak var host: SlimeRigView?
}

// MARK: - 手指

/// 手指的事全部從這裡進來。用手勢辨識器不用 touchesBegan：外面是可以捲的頁面，辨識器一開始就成立，捲動和翻頁就不會搶走。
/// 每根手指都留著（多指），按下、移動、放開各自轉給畫的那一塊
final class SlimeTouchRecognizer: UIGestureRecognizer {
    var link: SlimeRigLink?
    private var live: Set<UITouch> = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        live.formUnion(touches)
        if state == .possible {
            state = .began
        } else {
            state = .changed
        }
        link?.host?.fingersDown(touches, event: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        if state == .began || state == .changed { state = .changed }
        link?.host?.fingersMoved(touches, event: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        live.subtract(touches)
        link?.host?.fingersUp(touches, cancelled: false)
        if live.isEmpty {
            state = .ended
        } else {
            state = .changed
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        live.subtract(touches)
        link?.host?.fingersUp(touches, cancelled: true)
        if live.isEmpty {
            state = .cancelled
        } else {
            state = .changed
        }
    }

    override func reset() {
        super.reset()
        if !live.isEmpty {
            live.removeAll()
            link?.host?.fingersLost()
        }
    }

    /// 我成立了，外面的捲動、翻頁就不成立；外面的也擋不掉我
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { true }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

/// 收手指的那一塊：透明，只有牠身上（和分出去的那一隻）才算碰到
final class SlimeRigPad: UIView {
    let link: SlimeRigLink
    private let recognizer = SlimeTouchRecognizer()

    init(link: SlimeRigLink) {
        self.link = link
        super.init(frame: CGRect.zero)
        backgroundColor = UIColor.clear
        isMultipleTouchEnabled = true
        recognizer.link = link
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        addGestureRecognizer(recognizer)
    }

    required init?(coder: NSCoder) { return nil }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard bounds.contains(point), let host = link.host else { return false }
        return host.claims(convert(point, to: host))
    }
}

// MARK: - 畫的那一塊

final class SlimeRigView: UIView {
    /// 換成這一層了沒（true：SwiftUI 那隻先藏起來）
    var onActive: ((Bool) -> Void)?
    /// 有沒有手指按著（鎖捲動）
    var onGrip: ((Bool) -> Void)?
    var onTap: (() -> Void)?
    /// 瞄準中拉到哪（nil 是不拉了）、放手
    var onSling: ((CGSize?) -> Void)?
    var onSlingEnd: ((CGSize) -> Void)?
    /// 瞄準中：一根手指是拉彈弓
    var slingOn: Bool = false
    /// 接不接物理（減少動態時不接，只剩點一下和彈弓）
    var physicsOn: Bool = true {
        didSet { if physicsOn != oldValue { dirty = true; setNeedsLayout() } }
    }
    /// 牠的位子在這一層的哪裡、圖四周多留多少
    var seat: CGRect = CGRect.zero {
        didSet { if seat != oldValue { dirty = true; setNeedsLayout() } }
    }
    var pad: CGFloat = 0 {
        didSet { if pad != oldValue { dirty = true; setNeedsLayout() } }
    }
    /// 分出去那一隻的顏色、眼睛的顏色
    var tint: UIColor = UIColor.white { didSet { applyColors() } }
    var ink: UIColor = UIColor.black { didSet { applyColors() } }

    private let skin: SlimeRigSkin? = SlimeRigSkin()
    private let fx = SlimeRigFX()
    private var art: SlimeRigArt?
    private var artKey: String = ""
    private var rig: SlimeRig?
    private var dirty: Bool = true
    private var laidOut: CGSize = CGSize.zero

    // 物理的原形對到圖上：原形外框（物理的座標）、圖的左上角在這一層的哪裡、物理的座標要平移多少才對到圖
    private var restBox: (x0: Double, x1: Double, y0: Double, y1: Double) = (0, 1, 0, 1)
    private var mapN: Int = -1
    private var texOrigin: CGPoint = CGPoint.zero
    private var shiftX: Double = 0
    private var shiftY: Double = 0

    // 這一層正在畫（active）、離原位多遠（k：1 照物理、0 在原位）、要回家了、停穩多久、放開多久
    private var active: Bool = false
    private var k: Double = 1
    private var homing: Bool = false
    private var calm: Double = 0
    private var idle: Double = 0
    private var lastX: Double = 0
    private var lastY: Double = 0
    private var link: CADisplayLink?
    private var lastStamp: CFTimeInterval = 0

    // 手指
    private enum Mode { case none, physics, sling }
    private var mode: Mode = Mode.none
    private var down: Set<UITouch> = []
    private var fed: Set<UITouch> = []
    private var slingTouch: UITouch?
    private var slingFrom: CGPoint = CGPoint.zero
    private var firstAt: CFTimeInterval = 0
    private var firstFrom: CGPoint = CGPoint.zero
    private var firstFar: Double = 0
    private var most: Int = 0

    private let gooLayer = CAShapeLayer()
    private let twinLayer = CAShapeLayer()
    private let twinEyeFill = CAShapeLayer()
    private let twinEyeLine = CAShapeLayer()
    private let twinEyeLight = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.clear
        isOpaque = false
        isUserInteractionEnabled = false
        if let skin {
            skin.layer.isHidden = true
            layer.addSublayer(skin.layer)
        }
        for l in [gooLayer, twinLayer, twinEyeFill, twinEyeLine, twinEyeLight] {
            l.isHidden = true
            l.lineCap = CAShapeLayerLineCap.round
            l.lineJoin = CAShapeLayerLineJoin.round
            layer.addSublayer(l)
        }
        twinEyeLine.fillColor = nil
        applyColors()
    }

    required init?(coder: NSCoder) { return nil }

    /// 這台手機畫不畫得出來（不能用 Metal 就不接物理）
    var canDraw: Bool { skin != nil }

    private func applyColors() {
        gooLayer.fillColor = tint.cgColor
        twinLayer.fillColor = tint.cgColor
        twinEyeFill.fillColor = ink.cgColor
        twinEyeLine.strokeColor = ink.cgColor
        twinEyeLight.fillColor = UIColor.white.cgColor
    }

    /// 換圖：平常的臉、被捏著的臉。key 沒變就不重讀
    func setArt(normal: CGImage?, squeezed: CGImage?, scale: Double, key: String) {
        guard key != artKey else { return }
        artKey = key
        art = normal.flatMap { SlimeRigArt.make($0, scale: scale) }
        skin?.setArt(art, slot: 0)
        skin?.setArt(squeezed.flatMap { SlimeRigArt.make($0, scale: scale, measure: false) }, slot: 1)
        dirty = true
        setNeedsLayout()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { shutDown() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let size: CGSize = bounds.size
        guard size.width > 0, size.height > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        skin?.layer.frame = bounds
        skin?.resize(width: Double(size.width), height: Double(size.height), scale: window?.screen.scale ?? UIScreen.main.scale)
        for l in [gooLayer, twinLayer, twinEyeFill, twinEyeLine, twinEyeLight] { l.frame = bounds }
        CATransaction.commit()
        if size != laidOut { dirty = true }
        laidOut = size
        // 正在捏的時候不重建，等牠回家
        if dirty, !active { build() }
    }

    // MARK: 建物理

    private func build() {
        dirty = false
        rig = nil
        mapN = -1
        guard physicsOn, skin != nil, let art, art.radius > 4, art.shape.count > 2,
              bounds.width > 20, bounds.height > 20, seat.width > 1, seat.height > 1 else { return }
        let made = SlimeRig(params: SlimeRigTune.params())
        made.labNoSave = true
        made.hostShape = art.shape
        made.hostR = art.radius
        texOrigin = CGPoint(x: seat.minX - pad, y: seat.minY - pad)
        let floor: Double = min(Double(bounds.height) - 1, Double(texOrigin.y) + art.bottom)
        made.hostSill = (floor: floor, left: 2, right: Double(bounds.width) - 2)
        made.setup(width: Double(bounds.width), height: Double(bounds.height))
        guard made.N > 2, made.bnd.count > 2 else { return }
        rig = made
        remap(made)
        // 物理一開始站的地方，對到圖上牠原本的地方
        let p = made.labParticles()
        let rest = made.skinRest
        var sx: Double = 0
        var sy: Double = 0
        var n: Double = 0
        for i in made.bnd where i < p.x.count && i < rest.x.count {
            let home = homePoint(rest.x[i], rest.y[i], art)
            let now = made.toScreen(p.x[i], p.y[i])
            sx += home.x - now.x
            sy += home.y - now.y
            n += 1
        }
        shiftX = n > 0 ? sx / n : 0
        shiftY = n > 0 ? sy / n : 0
        made.onEvent = { [weak self] event in self?.fx.play(event) }
    }

    /// 物理的原形外框（補點、分裂之後粒子數會變，變了就重量）
    private func remap(_ rig: SlimeRig) {
        let rest = rig.skinRest
        var x0: Double = Double.greatestFiniteMagnitude
        var x1: Double = -Double.greatestFiniteMagnitude
        var y0: Double = Double.greatestFiniteMagnitude
        var y1: Double = -Double.greatestFiniteMagnitude
        for i in rig.bnd where i < rest.x.count && i < rest.y.count {
            x0 = min(x0, rest.x[i]); x1 = max(x1, rest.x[i])
            y0 = min(y0, rest.y[i]); y1 = max(y1, rest.y[i])
        }
        if x1 > x0, y1 > y0 { restBox = (x0, x1, y0, y1) }
        mapN = rig.N
    }

    /// 原形裡的一點在圖的哪裡（點，原點在圖的左上角）
    private func artPoint(_ qx: Double, _ qy: Double, _ art: SlimeRigArt) -> (x: Double, y: Double) {
        (x: SlimeRigMath.fit(qx, from: restBox.x0, restBox.x1, to: Double(art.box.minX), Double(art.box.maxX)),
         y: SlimeRigMath.fit(qy, from: restBox.y0, restBox.y1, to: Double(art.box.minY), Double(art.box.maxY)))
    }

    /// 原形裡的一點平常畫在這一層的哪裡
    private func homePoint(_ qx: Double, _ qy: Double, _ art: SlimeRigArt) -> (x: Double, y: Double) {
        let a = artPoint(qx, qy, art)
        return (x: Double(texOrigin.x) + a.x, y: Double(texOrigin.y) + a.y)
    }

    // MARK: 碰不碰得到

    /// 這一點算不算碰到牠（這一層的座標）
    func claims(_ point: CGPoint) -> Bool {
        let x: Double = Double(point.x)
        let y: Double = Double(point.y)
        guard let rig, active || physicsOn else { return bodyRect.contains(point) }
        let ring = outline(rig)
        if SlimeRigMath.inside(x, y, ring) { return true }
        let slop: Double = SlimeRigTune.touchSlop
        for p in ring where abs(p.x - x) < slop && abs(p.y - y) < slop { return true }
        if let twin = rig.gooView.twin {
            let other: [(x: Double, y: Double)] = twin.outline.map { q in
                let s = rig.toScreen(q.x, q.y)
                return (x: s.x + shiftX, y: s.y + shiftY)
            }
            if SlimeRigMath.inside(x, y, other) { return true }
        }
        return false
    }

    /// 沒有物理的時候：牠身體那一塊
    private var bodyRect: CGRect {
        guard let art else { return seat }
        return art.box.offsetBy(dx: seat.minX - pad, dy: seat.minY - pad).insetBy(dx: -4, dy: -4)
    }

    /// 身體外緣現在在這一層的哪裡
    private func outline(_ rig: SlimeRig) -> [(x: Double, y: Double)] {
        let p = rig.labParticles()
        var out: [(x: Double, y: Double)] = []
        out.reserveCapacity(rig.bnd.count)
        for i in rig.bnd where i < p.x.count && i < p.y.count {
            let s = rig.toScreen(p.x[i], p.y[i])
            out.append((x: s.x + shiftX, y: s.y + shiftY))
        }
        return out
    }

    // MARK: 手指（SlimeTouchRecognizer 轉過來的）

    func fingersDown(_ touches: Set<UITouch>, event: UIEvent) {
        let first: Bool = down.isEmpty
        down.formUnion(touches)
        most = first ? down.count : max(most, down.count)
        if first, let t = touches.first {
            firstAt = t.timestamp
            firstFrom = t.location(in: self)
            firstFar = 0
            onGrip?(true)
            if slingOn {
                mode = Mode.sling
                slingTouch = t
                slingFrom = firstFrom
                onSling?(CGSize.zero)
                return
            }
            mode = (rig != nil && physicsOn) ? Mode.physics : Mode.none
        } else if mode == Mode.sling {
            // 瞄準中第二根手指放上來：第一根還沒拉遠就改成兩指捏，拉遠了就不理第二根
            guard rig != nil, physicsOn, let lead = slingTouch else { return }
            let now: CGPoint = lead.location(in: self)
            guard Double(hypot(now.x - slingFrom.x, now.y - slingFrom.y)) < SlimeRigTune.slingSwitch else { return }
            slingTouch = nil
            onSling?(nil)
            mode = Mode.physics
            feedBegan(down)
            return
        }
        if mode == Mode.physics { feedBegan(touches) }
    }

    private func feedBegan(_ touches: Set<UITouch>) {
        guard let rig else { return }
        wake()
        for t in touches where !fed.contains(t) {
            fed.insert(t)
            let p: CGPoint = t.location(in: self)
            let top: Double = Double(t.maximumPossibleForce)
            let force: Double = top > 0 && t.force > 0 ? min(1, Double(t.force) / top) : -1
            rig.touchBegan(ObjectIdentifier(t), x: Double(p.x) - shiftX, y: Double(p.y) - shiftY, time: t.timestamp,
                           allowed: true, radius: Double(t.majorRadius), force: force)
        }
        homing = false
        idle = 0
        calm = 0
    }

    func fingersMoved(_ touches: Set<UITouch>, event: UIEvent) {
        if let lead = touches.first, down.count == 1 {
            let p: CGPoint = lead.location(in: self)
            firstFar = max(firstFar, Double(hypot(p.x - firstFrom.x, p.y - firstFrom.y)))
        }
        if mode == Mode.sling {
            guard let lead = slingTouch, touches.contains(lead) else { return }
            let p: CGPoint = lead.location(in: self)
            onSling?(CGSize(width: p.x - slingFrom.x, height: p.y - slingFrom.y))
            return
        }
        guard mode == Mode.physics, let rig else { return }
        for t in touches where fed.contains(t) {
            // 這一格中間漏掉的取樣也算進走過的距離
            let samples: [UITouch] = event.coalescedTouches(for: t) ?? [t]
            var prev: CGPoint = t.previousLocation(in: self)
            var distance: Double = 0
            for s in samples {
                let q: CGPoint = s.location(in: self)
                distance += Double(hypot(q.x - prev.x, q.y - prev.y))
                prev = q
            }
            var px: Double? = nil
            var py: Double? = nil
            if let ahead = event.predictedTouches(for: t)?.last {
                let q: CGPoint = ahead.location(in: self)
                px = Double(q.x) - shiftX
                py = Double(q.y) - shiftY
            }
            let p: CGPoint = t.location(in: self)
            rig.touchMoved(ObjectIdentifier(t), x: Double(p.x) - shiftX, y: Double(p.y) - shiftY,
                           predictedX: px, predictedY: py, distance: distance, radius: Double(t.majorRadius))
        }
    }

    func fingersUp(_ touches: Set<UITouch>, cancelled: Bool) {
        let stamp: CFTimeInterval = touches.first?.timestamp ?? CACurrentMediaTime()
        if mode == Mode.sling, let lead = slingTouch, touches.contains(lead) {
            let p: CGPoint = lead.location(in: self)
            let pull = CGSize(width: p.x - slingFrom.x, height: p.y - slingFrom.y)
            slingTouch = nil
            let tap: Bool = !cancelled && SlimeRigMath.isTap(seconds: stamp - firstAt, travel: firstFar, fingers: most)
            if cancelled || tap {
                onSling?(nil)
            } else {
                onSlingEnd?(pull)
            }
            down.subtract(touches)
            if down.isEmpty { ended(tap: tap) }
            return
        }
        if let rig {
            for t in touches where fed.contains(t) {
                fed.remove(t)
                if cancelled {
                    rig.touchCancelled(ObjectIdentifier(t))
                } else {
                    rig.touchEnded(ObjectIdentifier(t), time: t.timestamp)
                }
            }
        }
        down.subtract(touches)
        if down.isEmpty {
            ended(tap: !cancelled && SlimeRigMath.isTap(seconds: stamp - firstAt, travel: firstFar, fingers: most))
        }
    }

    /// 手指全部離開了
    private func ended(tap: Bool) {
        mode = Mode.none
        most = 0
        idle = 0
        calm = 0
        onGrip?(false)
        if tap { onTap?() }
    }

    /// 手勢被系統收走，手指不知道去哪了
    func fingersLost() {
        if mode == Mode.sling { onSling?(nil) }
        slingTouch = nil
        rig?.cancelAllTouches()
        fed.removeAll()
        if !down.isEmpty {
            down.removeAll()
            ended(tap: false)
        }
    }

    // MARK: 每格

    /// 換成這一層：先畫一格再叫 SwiftUI 那隻藏起來，中間不會空一格
    private func wake() {
        guard !active, rig != nil, let skin else { return }
        active = true
        k = 1
        homing = false
        calm = 0
        idle = 0
        lastStamp = 0
        if let c = rig?.centroid {
            lastX = c.x
            lastY = c.y
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        skin.layer.isHidden = false
        CATransaction.commit()
        render()
        let made = CADisplayLink(target: self, selector: #selector(tick(_:)))
        made.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        made.add(to: RunLoop.main, forMode: RunLoop.Mode.common)
        link = made
        onActive?(true)
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard active, let rig else {
            sleepNow()
            return
        }
        let now: CFTimeInterval = link.timestamp
        let dt: Double = lastStamp == 0 ? 1.0 / 60 : min(1.0 / 30, now - lastStamp)
        lastStamp = now
        guard dt > 0 else { return }
        rig.update(dt)
        // 停穩了沒：沒有手指、站在窗台上、幾乎不動
        let c = rig.centroid
        let speed: Double = hypot(c.x - lastX, c.y - lastY) / dt / max(1, rig.R)
        lastX = c.x
        lastY = c.y
        if down.isEmpty {
            idle += dt
            calm = (rig.careCalm && speed < SlimeRigTune.calmSpeed) ? calm + dt : 0
            if !homing, SlimeRigMath.shouldHome(calm: calm, idle: idle, twin: rig.gooView.twin != nil) { homing = true }
        } else {
            idle = 0
            calm = 0
            homing = false
        }
        let goal: Double = homing ? 0 : 1
        k += (goal - k) * (1 - exp(-dt / SlimeRigTune.homeEase))
        render()
        if homing, k < 0.015 { sleepNow() }
    }

    /// 回到家了：換回 SwiftUI 那隻。這一層晚一點點才清掉，中間不會空一格
    private func sleepNow() {
        link?.invalidate()
        link = nil
        guard active else { return }
        active = false
        homing = false
        k = 1
        rig?.cancelAllTouches()
        fed.removeAll()
        onActive?(false)
        DispatchQueue.main.asyncAfter(deadline: DispatchTime.now() + 0.06) { [weak self] in
            guard let self, !self.active else { return }
            self.hideAll()
            // 下一次從頭來：不留分出去的那一隻、不留被捏過的形狀
            self.build()
        }
    }

    private func hideAll() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        skin?.layer.isHidden = true
        for l in [gooLayer, twinLayer, twinEyeFill, twinEyeLine, twinEyeLight] { l.isHidden = true }
        CATransaction.commit()
    }

    /// 畫面收掉：全部停下來
    func shutDown() {
        link?.invalidate()
        link = nil
        let was: Bool = active
        active = false
        homing = false
        rig?.cancelAllTouches()
        fed.removeAll()
        down.removeAll()
        slingTouch = nil
        mode = Mode.none
        hideAll()
        dirty = true
        if was { onActive?(false) }
    }

    // MARK: 畫

    private func render() {
        guard let rig, let skin, let art, bounds.width > 0, bounds.height > 0 else { return }
        if rig.N != mapN { remap(rig) }
        let p = rig.labParticles()
        let rest = rig.skinRest
        let n: Int = min(p.x.count, p.y.count, rest.x.count, rest.y.count)
        guard n > 2 else { return }
        let wide: Double = Double(bounds.width)
        let tall: Double = Double(bounds.height)
        let size: CGSize = art.size
        let uw: Double = max(1, Double(size.width))
        let uh: Double = max(1, Double(size.height))
        let ox: Double = Double(texOrigin.x)
        let oy: Double = Double(texOrigin.y)

        // 每顆粒子：圖上的位置（拿圖的哪裡）、現在畫在哪
        var ax: [Double] = [Double](repeating: 0, count: n)
        var ay: [Double] = [Double](repeating: 0, count: n)
        var sx: [Double] = [Double](repeating: 0, count: n)
        var sy: [Double] = [Double](repeating: 0, count: n)
        var verts: [SIMD4<Float>] = []
        verts.reserveCapacity(n + rig.bnd.count)
        for i in 0..<n {
            let a = artPoint(rest.x[i], rest.y[i], art)
            let s = rig.toScreen(p.x[i], p.y[i])
            let hx: Double = ox + a.x
            let hy: Double = oy + a.y
            ax[i] = a.x
            ay[i] = a.y
            sx[i] = hx + (s.x + shiftX - hx) * k
            sy[i] = hy + (s.y + shiftY - hy) * k
            verts.append(SlimeRigView.vertex(sx[i], sy[i], ax[i], ay[i], wide, tall, uw, uh))
        }
        var index: [UInt16] = []
        let tri: [Int] = rig.skinTri
        index.reserveCapacity(tri.count + rig.bnd.count * 6)
        var t: Int = 0
        while t + 2 < tri.count {
            let a: Int = tri[t]
            let b: Int = tri[t + 1]
            let c: Int = tri[t + 2]
            if a >= 0, b >= 0, c >= 0, a < n, b < n, c < n {
                index.append(UInt16(a)); index.append(UInt16(b)); index.append(UInt16(c))
            }
            t += 3
        }

        // 身體外面多一圈：柔邊、影子、帽緣跟著外緣走
        let ring: [Int] = rig.bnd.filter { $0 >= 0 && $0 < n }
        let m: Int = ring.count
        if m > 2, n + m < 65_000 {
            let skirt: Double = max(SlimeRigTune.skirtMin, SlimeRigTune.skirt * rig.R)
            let restRing: [(x: Double, y: Double)] = ring.map { (x: ax[$0], y: ay[$0]) }
            let nowRing: [(x: Double, y: Double)] = ring.map { (x: sx[$0], y: sy[$0]) }
            let sign: Double = SlimeRigMath.turning(restRing) >= 0 ? 1 : -1
            for j in 0..<m {
                let before: Int = (j + m - 1) % m
                let after: Int = (j + 1) % m
                let ra = SlimeRigView.outward(restRing[before], restRing[after], sign)
                let na = SlimeRigView.outward(nowRing[before], nowRing[after], sign)
                verts.append(SlimeRigView.vertex(nowRing[j].x + na.x * skirt, nowRing[j].y + na.y * skirt,
                                                 restRing[j].x + ra.x * skirt, restRing[j].y + ra.y * skirt,
                                                 wide, tall, uw, uh))
            }
            for j in 0..<m {
                let after: Int = (j + 1) % m
                let a: UInt16 = UInt16(ring[j])
                let b: UInt16 = UInt16(ring[after])
                let c: UInt16 = UInt16(n + j)
                let d: UInt16 = UInt16(n + after)
                index.append(a); index.append(b); index.append(d)
                index.append(a); index.append(d); index.append(c)
            }
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        skin.draw(verts: verts, index: index, slot: down.isEmpty ? 0 : 1)
        drawExtras(rig)
        CATransaction.commit()
    }

    private static func vertex(_ x: Double, _ y: Double, _ u: Double, _ v: Double,
                               _ wide: Double, _ tall: Double, _ uw: Double, _ uh: Double) -> SIMD4<Float> {
        SIMD4<Float>(Float(x / wide * 2 - 1), Float(1 - y / tall * 2), Float(u / uw), Float(v / uh))
    }

    /// 外緣上一點往外的方向（前後兩個鄰居連線的垂直方向）
    private static func outward(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double), _ sign: Double) -> (x: Double, y: Double) {
        let tx: Double = b.x - a.x
        let ty: Double = b.y - a.y
        let len: Double = max(1e-6, hypot(tx, ty))
        return (x: ty / len * sign, y: -tx / len * sign)
    }

    /// 身體以外的：合回去時的那條黏條、分出去的那一隻（照捏捏史萊姆 SlimeView 的 drawTwin，只留平塗的畫法）
    private func drawExtras(_ rig: SlimeRig) {
        let view = rig.gooView
        let fade: Float = Float(max(0, min(1, k * 1.4)))
        if view.segs.isEmpty {
            gooLayer.isHidden = true
        } else {
            let path = CGMutablePath()
            for seg in view.segs {
                let a = rig.toScreen(seg.x0, seg.y0)
                let b = rig.toScreen(seg.x1, seg.y1)
                let line = CGMutablePath()
                line.move(to: CGPoint(x: a.x + shiftX, y: a.y + shiftY))
                line.addLine(to: CGPoint(x: b.x + shiftX, y: b.y + shiftY))
                path.addPath(line.copy(strokingWithWidth: CGFloat(max(1, seg.w)), lineCap: CGLineCap.round,
                                       lineJoin: CGLineJoin.round, miterLimit: 1))
            }
            gooLayer.path = path
            gooLayer.opacity = fade
            gooLayer.isHidden = false
        }
        guard let twin = view.twin, twin.outline.count > 2 else {
            for l in [twinLayer, twinEyeFill, twinEyeLine, twinEyeLight] { l.isHidden = true }
            return
        }
        let ring: [(x: Double, y: Double)] = twin.outline.map { q in
            let s = rig.toScreen(q.x, q.y)
            return (x: s.x + shiftX, y: s.y + shiftY)
        }
        twinLayer.path = SlimeRigView.smoothPath(ring)
        twinLayer.opacity = fade
        twinLayer.isHidden = false
        let fill = CGMutablePath()
        let line = CGMutablePath()
        let light = CGMutablePath()
        if let e = twin.eyes {
            let z: Double = rig.drawZ
            let size: Double = e.size * z
            let l0 = rig.toScreen(e.lx, e.ly)
            let r0 = rig.toScreen(e.rx, e.ry)
            let ew: Double = size * 0.082 * e.spread.squareRoot()
            let eh: Double = size * 0.118
            twinEyeLine.lineWidth = CGFloat(max(2, size * 0.034))
            let sides: [(x: Double, y: Double, side: Double)] = [
                (x: l0.x + shiftX + e.ox * z, y: l0.y + shiftY + e.oy * z, side: -1),
                (x: r0.x + shiftX + e.ox * z, y: r0.y + shiftY + e.oy * z, side: 1),
            ]
            for eye in sides {
                let x: Double = eye.x
                let y: Double = eye.y
                let shut: Bool = eh * e.open * e.wide < ew * 0.35
                if e.squeeze || e.mode == SlimeRig.EyeMode.squeeze {
                    // 被捏著：> <
                    let q: Double = -eye.side
                    line.move(to: CGPoint(x: x + q * ew * 0.9, y: y - eh * 0.55))
                    line.addLine(to: CGPoint(x: x - q * ew * 0.8, y: y))
                    line.addLine(to: CGPoint(x: x + q * ew * 0.9, y: y + eh * 0.55))
                } else if e.mode == SlimeRig.EyeMode.happy {
                    let ar: Double = ew * 1.15
                    let cy: Double = y + eh * 0.45
                    line.move(to: CGPoint(x: x + ar * cos(Double.pi * 1.15), y: cy + ar * sin(Double.pi * 1.15)))
                    line.addArc(center: CGPoint(x: x, y: cy), radius: CGFloat(ar), startAngle: CGFloat(Double.pi * 1.15),
                                endAngle: CGFloat(Double.pi * 1.85), clockwise: false)
                } else if e.mode == SlimeRig.EyeMode.sleep || shut {
                    let ar: Double = ew * 1.15
                    let cy: Double = y - eh * 0.35
                    line.move(to: CGPoint(x: x + ar * cos(Double.pi * 0.15), y: cy + ar * sin(Double.pi * 0.15)))
                    line.addArc(center: CGPoint(x: x, y: cy), radius: CGFloat(ar), startAngle: CGFloat(Double.pi * 0.15),
                                endAngle: CGFloat(Double.pi * 0.85), clockwise: false)
                } else {
                    let h: Double = eh * e.open * e.wide
                    let w: Double = ew * e.wide
                    fill.addEllipse(in: CGRect(x: x - w, y: y - h, width: 2 * w, height: 2 * h))
                    if h > w * 0.7 {
                        let lr: Double = w * 0.34
                        light.addEllipse(in: CGRect(x: x - w * 0.32 - lr, y: y - h * 0.4 - lr, width: 2 * lr, height: 2 * lr))
                    }
                }
            }
        }
        twinEyeFill.path = fill
        twinEyeLine.path = line
        twinEyeLight.path = light
        for l in [twinEyeFill, twinEyeLine, twinEyeLight] {
            l.opacity = fade
            l.isHidden = false
        }
    }

    /// 通過每個點的平滑封閉曲線（捏捏史萊姆 SlimeView.bodyPath）
    private static func smoothPath(_ points: [(x: Double, y: Double)]) -> CGPath {
        let n: Int = points.count
        let path = CGMutablePath()
        guard n > 2 else { return path }
        func pt(_ i: Int) -> (x: Double, y: Double) { points[(i + n) % n] }
        path.move(to: CGPoint(x: points[0].x, y: points[0].y))
        for i in 0..<n {
            let p0 = pt(i - 1)
            let p1 = pt(i)
            let p2 = pt(i + 1)
            let p3 = pt(i + 2)
            path.addCurve(to: CGPoint(x: p2.x, y: p2.y),
                          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - 聲音和震動

/// 物理說「現在該出什麼」，這裡轉成習慣史萊姆的聲音和震動（對照捏捏史萊姆 SlimeController.handle）。
/// 牠自己的叫聲（voice）、擺飾被撞（knock）習慣史萊姆沒有，不接
final class SlimeRigFX {
    private var last: [String: CFTimeInterval] = [:]

    /// 同一種多久內不再出一次
    private func due(_ key: String, every gap: Double) -> Bool {
        let now: CFTimeInterval = CACurrentMediaTime()
        if let before = last[key], now - before < gap { return false }
        last[key] = now
        return true
    }

    func play(_ event: SlimeEvent) {
        switch event {
        case .press(let gain), .squish(let gain):
            guard due("press", every: 0.12) else { return }
            SoundPlayer.shared.squeeze()
            Haptic.grain(0.35 + 0.4 * gain)
        case .tap, .nudge:
            guard due("press", every: 0.12) else { return }
            SoundPlayer.shared.squeeze()
            Haptic.grain(0.4)
        case .pull(let gain, _), .splitTick(let gain, _):
            guard due("pull", every: 0.09) else { return }
            SoundPlayer.shared.stretch()
            Haptic.grain(0.2 + 0.3 * gain)
        case .release(let gain, _, _):
            guard due("release", every: 0.15) else { return }
            SoundPlayer.shared.unsqueeze()
            Haptic.bump(gain)
        case .tick(let gain), .grain(let gain):
            guard due("tick", every: 0.04) else { return }
            Haptic.grain(0.15 + 0.25 * gain)
        case .hap(let intensity, _):
            guard due("tick", every: 0.04) else { return }
            Haptic.grain(intensity)
        case .land(let gain):
            guard due("land", every: 0.25) else { return }
            SoundPlayer.shared.land()
            Haptic.bump(gain)
        case .wall(let gain, _):
            guard due("land", every: 0.25) else { return }
            SoundPlayer.shared.land()
            Haptic.bump(gain * 0.6)
        case .fx(let kind, let gain, _):
            if kind == "land" {
                guard due("land", every: 0.25) else { return }
                SoundPlayer.shared.land()
                Haptic.bump(gain)
            } else if kind == "unstick" {
                guard due("unstick", every: 0.4) else { return }
                SoundPlayer.shared.unstick()
                Haptic.unstick()
            } else if kind == "cling" {
                guard due("cling", every: 0.6) else { return }
                SoundPlayer.shared.cling()
            }
        case .sfx(let kind, _, _):
            guard due("sfx", every: 0.12) else { return }
            if kind == "release" {
                SoundPlayer.shared.unsqueeze()
            } else {
                SoundPlayer.shared.squeeze()
            }
        case .flinch(_, let hap):
            Haptic.grain(hap)
        case .beat:
            Haptic.grain(0.3)
        case .voice, .knock, .ding:
            break
        }
    }
}

// MARK: - SwiftUI

/// 拍好的兩張圖：平常的臉、被捏著的臉。serial 每拍一次加一，畫的那一塊看到變了才重讀
struct SlimeRigShots {
    var normal: CGImage? = nil
    var squeezed: CGImage? = nil
    var scale: Double = 2
    var serial: Int = 0
}

/// 畫的那一塊：蓋住牠能被拎到的整個範圍，不收手指
struct SlimeRigStage: UIViewRepresentable {
    var link: SlimeRigLink
    /// 牠的位子在這一塊的哪裡、圖四周多留多少
    var seat: CGRect
    var pad: CGFloat
    var normal: CGImage?
    var squeezed: CGImage?
    var artScale: Double
    var artKey: String
    var physics: Bool
    var sling: Bool
    var tint: Color
    var ink: Color
    var onActive: (Bool) -> Void
    var onGrip: (Bool) -> Void
    var onTap: () -> Void
    var onSling: (CGSize?) -> Void
    var onSlingEnd: (CGSize) -> Void

    func makeUIView(context: Context) -> SlimeRigView {
        let view = SlimeRigView(frame: CGRect.zero)
        link.host = view
        apply(view)
        return view
    }

    func updateUIView(_ view: SlimeRigView, context: Context) {
        link.host = view
        apply(view)
    }

    static func dismantleUIView(_ view: SlimeRigView, coordinator: Void) {
        view.shutDown()
    }

    private func apply(_ view: SlimeRigView) {
        view.onActive = onActive
        view.onGrip = onGrip
        view.onTap = onTap
        view.onSling = onSling
        view.onSlingEnd = onSlingEnd
        view.slingOn = sling
        view.physicsOn = physics && view.canDraw
        view.seat = seat
        view.pad = pad
        view.tint = UIColor(tint)
        view.ink = UIColor(ink)
        view.setArt(normal: normal, squeezed: squeezed, scale: artScale, key: artKey)
    }
}

/// 收手指的那一塊：平常只蓋牠身上，被捏著、被拎走的時候跟畫的那一塊一樣大
struct SlimeRigTouch: UIViewRepresentable {
    var link: SlimeRigLink

    func makeUIView(context: Context) -> SlimeRigPad {
        SlimeRigPad(link: link)
    }

    func updateUIView(_ view: SlimeRigPad, context: Context) {}
}
