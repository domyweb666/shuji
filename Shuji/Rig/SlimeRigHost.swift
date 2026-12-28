import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass
import VeggieKit

// 窗台那隻接上捏捏史萊姆的物理（2026-12-27，多米真機：不能用兩隻手指掰開）。
// 物理本體是整檔搬來的 SlimeRig.swift；這個檔是接的那一層，照捏捏史萊姆的 SlimeView.swift 寫：
// 多指觸控（每根手指各自送進物理）、每格往前算、把結果畫出來、事件轉成聲音和震動。
// 跟那邊不一樣的只有畫法：那邊畫一團果凍，這邊把牠平常那張圖貼在物理的網格上（SlimeRigSkin.swift），顏色、臉、穿戴都照舊。
//
// 平常（沒人碰）畫面上是 SwiftUI 的 SlimeView，這一層是空的、也不算物理。手指一碰才換成這一層；
// 放開、停穩之後滑回原位，再換回 SlimeView。分成兩隻的時候等牠們自己合回去，等太久就直接收掉，不存檔。
//
// 2026-12-28 多米真機說手感很爛，照小雲朵（情感安慰小雲朵 ios/NieNie）把接的這一層補齊：
// 震動改用 Core Haptics（SlimeRigHaptics，每種事件各自的強度、放手連震、跟著拉力的連續震動）、拉絲和搓揉兩條循環音、
// 按下去的凹有明暗、物理在畫的時候整塊都收手指、建好先空跑讓牠壓實、放手之後晚一點才收走。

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

/// 收手指的那一塊：透明。平常只有牠身上（和分出去的那一隻）才算碰到；物理那一層在畫的時候整塊都算（SlimeRigView.claims）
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
    /// 第一根手指是不是落在牠身上（落在旁邊的只是推牠，不算點一下、也不拉彈弓）
    private var firstOnBody: Bool = true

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
        // 先空跑一下讓牠在窗台上壓實（小雲朵一打開就一直在跑，手碰到的時候早就站穩了）。這時候還沒接 onEvent，落地不會出聲、不會震
        for _ in 0..<SlimeRigTune.settleSteps { made.update(SlimeRigTune.settleStep) }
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
        made.onEvent = { [weak self, weak made] event in
            guard let self, let made else { return }
            self.fx.play(event, rig: made)
        }
        fx.warm()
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

    /// 這一點收不收（這一層的座標）。
    /// 物理那一層正在畫、還沒開始滑回家：整塊都收，落在身體外面的手指物理會當成推牠（小雲朵 SlimeView 整個畫面都收、全部送進物理）。
    /// 平常只收牠身上的：外面是左右翻頁的頁面，整塊都收的話頁面就翻不動了。瞄準中（彈弓）也只收身上的
    func claims(_ point: CGPoint) -> Bool {
        if active, !homing, rig != nil, mode != Mode.sling { return bounds.contains(point) }
        return onBody(point)
    }

    /// 這一點算不算碰到牠身上
    private func onBody(_ point: CGPoint) -> Bool {
        let x: Double = Double(point.x)
        let y: Double = Double(point.y)
        guard let rig, active || physicsOn else { return bodyRect.contains(point) }
        let ring = outline(rig)
        if SlimeRigMath.inside(x, y, ring) { return true }
        let slop: Double = SlimeRigTune.slop(radius: rig.R * rig.drawZ)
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
            firstOnBody = !active || onBody(firstFrom)
            onGrip?(true)
            if slingOn, firstOnBody {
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
            let tap: Bool = !cancelled && firstOnBody && SlimeRigMath.isTap(seconds: stamp - firstAt, travel: firstFar, fingers: most)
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
            ended(tap: !cancelled && firstOnBody && SlimeRigMath.isTap(seconds: stamp - firstAt, travel: firstFar, fingers: most))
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
        fx.stop()
        if !down.isEmpty {
            down.removeAll()
            ended(tap: false)
        }
    }

    // MARK: 每格

    /// 換成這一層：先畫一格再叫 SwiftUI 那隻藏起來，中間不會空一格
    private func wake() {
        guard !active, rig != nil, let skin else { return }
        fx.wake()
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
        // 連續震動、拉絲和搓揉的循環音：每一格跟著物理走（小雲朵 SlimeController.frame）
        fx.frame(dt: dt, rig: rig)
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
        fx.stop()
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
        fx.stop()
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

        // 手指按下去的凹：位置、大小照小雲朵（SlimeView.drawJelly：半徑 R × dentSize × 深度 × 1.2），明暗在著色器裡畫。回家的路上跟著淡掉
        var bowls: [SIMD4<Float>] = []
        if k > 0.05 {
            let z: Double = rig.drawZ
            for dent in rig.dents {
                let r: Double = rig.R * rig.params.dentSize * dent.d * z * SlimeRigTune.dentWide
                guard r >= 0.5 else { continue }
                let s = rig.toScreen(dent.x, dent.y)
                bowls.append(SIMD4<Float>(Float(s.x + shiftX), Float(s.y + shiftY), Float(r), Float(min(1, dent.d) * k)))
                if bowls.count >= SlimeRigTune.dentMost { break }
            }
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        skin.draw(verts: verts, index: index, slot: down.isEmpty ? 0 : 1, dents: bowls)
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

/// 物理說「現在該出什麼」，這裡轉成聲音和震動。2026-12-28 照小雲朵的 SlimeController 重寫：
/// play 是 handle（每種事件各自的強度和銳利度、放手一串連震），frame 是 frame（每一格的連續震動、拉絲和搓揉的循環音）。數字都是那邊的。
/// 震動走 Core Haptics（SlimeRigHaptics），不再全部塞成同一種輕震、也不限流。
/// 聲音還是習慣史萊姆自己那幾段錄音（SoundPlayer 只有一條播放軌，同一種太密會排隊，所以聲音留著間隔）。
/// 牠自己的叫聲（voice）、擺飾被撞（knock）、搖晃沉澱（ding）習慣史萊姆沒有，不接
final class SlimeRigFX {
    /// 第一次用到才開震動引擎（整個 app 共用一顆）
    private var haptics: SlimeRigHaptics { SlimeRigHaptics.shared }
    private var last: [String: CFTimeInterval] = [:]
    // 連續震動要記的（SlimeController 同名的那幾個）
    private var lastDeformation: Double = 0
    private var pullFloor: Double = 0
    private var rateSmoothed: Double = 0
    private var purrClock: Double = 0.5
    private var purrSecond: Double = 0
    private var purrPhase: Double = 0
    private var splitPhase: Double = 0
    private var lastBreathBeat: Int = 0

    /// 同一種聲音多久內不再出一次
    private func due(_ key: String, every gap: Double) -> Bool {
        let now: CFTimeInterval = CACurrentMediaTime()
        if let before = last[key], now - before < gap { return false }
        last[key] = now
        return true
    }

    /// 物理建好了：先把震動引擎開起來，第一次碰才不會慢半拍。排到下一輪，不卡排版
    func warm() {
        DispatchQueue.main.async { _ = SlimeRigHaptics.shared }
    }

    /// 物理那一層開始畫：照 app 的震動開關
    func wake() {
        haptics.enabled = VeggieHaptics.isEnabled
    }

    /// 物理那一層收掉、手指被系統收走：連續震動和循環音馬上停
    func stop() {
        haptics.stopContinuous()
        SoundPlayer.shared.rigLoopsStop()
        lastDeformation = 0
        pullFloor = 0
        rateSmoothed = 0
        purrClock = 0.5
        purrSecond = 0
        splitPhase = 0
    }

    /// 一個事件：聲音和震動同一格出（SlimeController.handle）
    func play(_ event: SlimeEvent, rig: SlimeRig) {
        let p: FeelParams = rig.params
        switch event {
        case .press(let gain):
            if due("press", every: 0.12) { SoundPlayer.shared.squeeze() }
            haptics.transient(intensity: 0.25 + 0.35 * gain, sharpness: p.pressSharp)
        case .squish(let gain):
            // 兩根手指往中間捏
            if due("press", every: 0.12) { SoundPlayer.shared.squeeze() }
            haptics.transient(intensity: 0.3 + 0.4 * gain, sharpness: 0.3)
        case .pull(let gain, _):
            if due("pull", every: 0.09) { SoundPlayer.shared.stretch() }
            // 有顆粒震動的時候，拉長已經摸得到了
            if p.tickSpacing <= 0 { haptics.transient(intensity: 0.15 + 0.2 * gain, sharpness: 0.5) }
        case .release(let gain, _, let special):
            // 剛縮過一下（0.3 秒前出過聲）就只震不出聲
            if !rig.relQuiet, due("release", every: 0.15) { SoundPlayer.shared.unsqueeze() }
            let s: Double = max(0, min(1, (gain - 0.35) / 0.65))
            // 輕輕放一下、用力放一串；有慣性晃動的時候每一下跟著牠晃（半個週期）
            let extra: Int = Int((max(0, p.popCount - 1) * s).rounded())
            let popGap: Double = p.inertiaHz > 0 ? 1 / (2 * p.inertiaHz) : p.popGap
            haptics.pop(strength: s, count: 1 + extra + (special ? 1 : 0), gap: popGap, decay: p.popDecay,
                        sharpness: p.popSharp, minIntensity: p.popMin, maxIntensity: p.popMax, audioVolume: nil)
        case .tick(let gain):
            haptics.tick(intensity: p.tickMin + (p.tickMax - p.tickMin) * gain,
                         sharpness: p.tickSharp + p.hapSharpStretch * rig.stretchLevel)
        case .grain(let gain):
            haptics.tick(intensity: p.grainMin + (p.grainMax - p.grainMin) * gain, sharpness: p.grainSharp)
        case .tap:
            if due("press", every: 0.12) { SoundPlayer.shared.squeeze() }
            haptics.transient(intensity: 0.45, sharpness: 0.35)
        case .land(let gain):
            if due("land", every: 0.25) { SoundPlayer.shared.land() }
            haptics.transient(intensity: 0.15 + 0.3 * gain, sharpness: 0.2)
        case .fx(let kind, let gain, _):
            if kind == "land" {
                if due("land", every: 0.25) { SoundPlayer.shared.land() }
                haptics.transient(intensity: 0.15 + 0.3 * gain, sharpness: 0.2)
            } else if kind == "unstick" {
                if due("unstick", every: 0.4) { SoundPlayer.shared.unstick() }
            } else if kind == "cling" {
                if due("cling", every: 0.6) { SoundPlayer.shared.cling() }
            }
        case .beat:
            haptics.transient(intensity: 0.3, sharpness: 0.2)
        case .flinch(_, let hap):
            // 碰到晚一拍縮一下：輕輕圓圓的一下（那邊還有一小聲，習慣史萊姆沒有那段錄音）
            haptics.transient(intensity: hap, sharpness: 0.2)
        case .splitTick(let gain, _):
            if due("pull", every: 0.09) { SoundPlayer.shared.stretch() }
            haptics.tick(intensity: p.tickMin + (p.tickMax - p.tickMin) * gain,
                         sharpness: p.tickSharp + p.hapSharpStretch * rig.stretchLevel)
        case .hap(let intensity, let sharpness):
            haptics.transient(intensity: max(0, min(1, intensity)), sharpness: max(0, min(1, sharpness)))
        case .sfx(let kind, _, _):
            // 只有聲音，不震
            guard due("sfx", every: 0.12) else { return }
            if kind == "release" {
                SoundPlayer.shared.unsqueeze()
            } else {
                SoundPlayer.shared.squeeze()
            }
        case .wall:
            // 撞到左右牆：只有聲音，不震
            if due("land", every: 0.25) { SoundPlayer.shared.land() }
        case .nudge:
            if due("press", every: 0.12) { SoundPlayer.shared.squeeze() }
            haptics.transient(intensity: 0.2, sharpness: 0.15)
        case .voice, .knock, .ding:
            break
        }
    }

    /// 每一格，物理算完之後叫（SlimeController.frame）：拉絲和搓揉的循環音、連續震動
    func frame(dt: Double, rig: SlimeRig) {
        let p: FeelParams = rig.params
        SoundPlayer.shared.rigLoops(dt: dt, rub: rig.rubLevel() * p.rubMax, stretch: rig.pullStretch,
                                    open: p.pullFx >= 0.5 ? rig.pullOpen : 0, grabbing: rig.isGrabbing,
                                    pullMax: p.sndPullMax, rubMax: p.rubMax, share: p.sndGrain >= 0.5 ? 0.5 : 1)
        // 連續震動：照變形多少、變得多快
        let deformation: Double = (p.hapStatic > 0 || p.hapRate > 0) && rig.isTouched ? rig.deformation : 0
        let rate: Double = abs(deformation - lastDeformation) / max(1e-4, dt)
        lastDeformation = deformation
        rateSmoothed += (rate - rateSmoothed) * (1 - exp(-dt / 0.04))
        let level: Double = p.hapStatic * pow(deformation, 1.5) + p.hapRate * min(1, rateSmoothed / max(0.01, p.hapRateNorm))
        // 拉長比較銳利，壓扁鈍一點
        var contLevel: Double = min(1, level) * p.hapMax
        var contSharp: Double = p.hapSharp + p.hapSharpStretch * rig.stretchLevel - p.hapSharpSquash * rig.squashLevel
        // 震動跟著拉力走：拉得越緊越強、越銳利
        if p.hapPull > 0 {
            let tn: Double = rig.pullTension
            if tn > 0.02 {
                let lv: Double = p.hapPull * (0.18 + 0.82 * tn)
                if lv > contLevel {
                    contLevel = lv
                    contSharp = 0.15 + 0.55 * tn
                }
            }
        }
        // 手指拉開新的地方：先有一層很輕的底，上面的算式夠大了再接手
        if p.pullFx >= 0.5 {
            let tg: Double = rig.isGrabbing && rig.pullOpen >= PullFxSet.v0 ? PullFxSet.hap : 0
            pullFloor += (tg - pullFloor) * (1 - exp(-dt / (tg > pullFloor ? PullFxSet.ta : PullFxSet.tr)))
            contLevel = max(contLevel, pullFloor)
        } else {
            pullFloor = 0
        }
        // 快撐不住了：越來越強、起伏越來越密（掰成兩隻關著的時候 splitP 一直是 0）
        let spP: Double = rig.splitP
        if spP > 0 && p.splitHold > 0 && rig.isGrabbing {
            let e: Double = spP * spP
            splitPhase = (splitPhase + dt * (2 + 10 * e)).truncatingRemainder(dividingBy: 1)
            contLevel = max(contLevel, min(1, (0.15 + 0.55 * e) * (0.6 + 0.4 * sin(2 * Double.pi * splitPhase))))
        } else {
            splitPhase = 0
        }
        // 被輕輕摸得很舒服：低低的呼嚕，一秒起伏三次
        let pk: Double = rig.purr * p.purr
        let raBuzz: Double = rig.raHapLevel
        if p.purrRoll >= 0.5 && (pk > 0.05 || raBuzz > 0) {
            purrPhase = (purrPhase + dt * 3).truncatingRemainder(dividingBy: 1)
            let am: Double = 0.65 + 0.35 * sin(2 * Double.pi * purrPhase)
            contLevel = max(contLevel, max(pk > 0.05 ? 0.12 + 0.28 * min(1, pk) : 0, raBuzz) * am)
            contSharp = 0.05
        }
        haptics.updateContinuous(level: contLevel, sharpness: contSharp)
        if p.purrRoll < 0.5 && pk > 0.05 {
            purrClock += dt
            if purrClock >= 0.5 {
                purrClock = 0
                purrSecond = 0.09
                haptics.transient(intensity: 0.12 + 0.25 * min(1, pk), sharpness: 0.05)
            }
            if purrSecond > 0 {
                purrSecond -= dt
                if purrSecond <= 0 { haptics.transient(intensity: 0.07 + 0.15 * min(1, pk), sharpness: 0.05) }
            }
        } else {
            purrClock = 0.5
            purrSecond = 0
        }
        // 按住不動 0.8 秒：每吸一口氣，手指上很輕的一下
        if p.life2 >= 0.5 && p.lifeHeld >= 0.5 && pk <= 0.05 && rig.heldStill > 0.8 && rig.breathBeat != lastBreathBeat {
            haptics.transient(intensity: 0.11, sharpness: 0.05)
        }
        lastBreathBeat = rig.breathBeat
        haptics.flush()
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
