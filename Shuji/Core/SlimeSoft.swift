import Foundation

// 一碰就陷、可以拎（2026-12-25）。手感的數字從捏捏史萊姆搬來（FeelParams：果凍 3.2Hz、阻尼比 0.16，窗台重力 14R）。
// 那邊是一整團粒子，這邊只留整隻的位置、高矮、歪、凹四樣，全部是純算式，畫面照 pose 去畫。
// 座標：點，x 往右、y 往下是正的；位置是離「家」（墊子上原本的位子）多遠。

/// 軟身體的規則（要真機調的值都放這裡）。長度都是身體寬的倍數
enum SlimeSoftRule {
    /// 一小步多久、一次最多算多久（畫面卡住回來不會爆）
    static let substep: Double = 1.0 / 240
    static let maxDt: Double = 1.0 / 30
    /// 手指一碰，高馬上變幾倍
    static let pressDip: Double = 0.84
    /// 按住沒拖的時候，當成往下壓了多少
    static let pressPush: Double = 0.17
    /// 往上拉超過多少才離開窗台（之前只是被拉高）
    static let stick: Double = 0.16
    /// 重力（每秒平方）
    static let gravity: Double = 5.6
    /// 落地彈回幾成；比這個慢就不彈了（每秒）
    static let bounce: Double = 0.32
    static let bounceMin: Double = 0.9
    /// 落地多快才出聲、多快算最重（每秒）
    static let landLoud: Double = 0.5
    static let landFull: Double = 4
    /// 落地那一下壓扁多少
    static let squashKick: Double = 3
    /// 被拎在半空垂著，高幾倍
    static let hang: Double = 1.1
    /// 跟手：一秒晃幾下、阻尼比（0.55 會衝過頭一點點）
    static let followHz: Double = 2.6
    static let followZeta: Double = 0.55
    /// 放開後滑回家
    static let homeHz: Double = 1.8
    static let homeZeta: Double = 0.8
    /// 高矮：捏著的時候跟得緊，放開像果凍晃幾下
    static let holdHz: Double = 5
    static let holdZeta: Double = 0.5
    static let wobbleHz: Double = 3.2
    static let wobbleZeta: Double = 0.16
    /// 歪
    static let leanHz: Double = 2.8
    static let leanZeta: Double = 0.25
    /// 每秒移一個身體寬，頭偏多少；最多偏多少
    static let leanPerSpeed: Double = 0.05
    static let leanMost: Double = 0.18
    /// 移動時順著方向拉長：速度到多少算滿、最多拉多少（高的對數）
    static let speedFull: Double = 10
    static let speedStretch: Double = 0.2
    /// 凹：按下去多快到底、放開多快回來（秒）、一碰先凹幾成
    static let dentIn: Double = 0.05
    static let dentOut: Double = 0.14
    static let dentTouch: Double = 0.6
    /// 放手時留幾成速度
    static let carry: Double = 0.6
    /// 撞到左右邊彈回幾成
    static let wallBounce: Double = 0.3
}

struct SlimeSoft: Equatable {
    /// 能離家多遠（點，都是正的）。腳不能比窗台低
    struct Bounds: Equatable {
        var left: Double
        var right: Double
        var up: Double

        /// 哪裡都不能去：只捏不拎
        static let none = Bounds(left: 0, right: 0, up: 0)
    }

    /// 畫面照這個畫
    struct Pose: Equatable {
        /// 離家多遠（點）
        var dx: Double = 0
        var dy: Double = 0
        /// 寬、高各幾倍，支點在腳底
        var wide: Double = 1
        var tall: Double = 1
        /// 頭往旁邊偏幾點（腳不動）
        var lean: Double = 0
        /// 凹在位子的哪裡（寬、高的比例）、多深（0 到 1）
        var dentX: Double = 0.5
        var dentY: Double = 0.5
        var dent: Double = 0
        /// 離開窗台了
        var lifted: Bool = false

        static let rest = Pose()
    }

    enum Event: Equatable {
        /// 從窗台被拎起來那一下
        case unstick
        /// 落地，多重（0 到 1）
        case land(Double)
    }

    /// 截圖用的兩個樣子
    enum Sample: Equatable {
        case pinch
        case lift
    }

    // 位子多寬多高（點）、腳底在高的哪裡、身體畫成位子的幾倍
    private(set) var width: Double = 1
    private(set) var height: Double = 1
    private(set) var foot: Double = 1
    private(set) var scale: Double = 1

    private(set) var x: Double = 0
    private(set) var y: Double = 0
    private(set) var vx: Double = 0
    private(set) var vy: Double = 0
    /// 高的對數（0 是原形）
    private(set) var stretch: Double = 0
    private(set) var stretchV: Double = 0
    private(set) var lean: Double = 0
    private(set) var leanV: Double = 0
    private(set) var dent: Double = 0
    private(set) var dentX: Double = 0.5
    private(set) var dentY: Double = 0.5
    private(set) var held: Bool = false
    private(set) var canLift: Bool = false
    private(set) var airborne: Bool = false
    /// 全部回到原形、沒人碰：畫面可以停
    private(set) var isResting: Bool = true

    /// 手指按下去的地方（家的座標）、之後拖了多少、按下時身體在哪
    private var fingerX: Double = 0
    private var fingerY: Double = 0
    private var moveX: Double = 0
    private var moveY: Double = 0
    private var fromX: Double = 0
    private var fromY: Double = 0

    init() {}

    init(width: Double, height: Double, foot: Double, scale: Double = 1) {
        fit(width: width, height: height, foot: foot, scale: scale)
    }

    /// 身體實際多寬（點）
    var size: Double { max(1, width * scale) }

    /// 位子換大小了（換一隻、畫面轉向）
    mutating func fit(width: Double, height: Double, foot: Double, scale: Double = 1) {
        guard width.isFinite, height.isFinite, foot.isFinite, scale.isFinite else { return }
        self.width = max(1, width)
        self.height = max(1, height)
        self.foot = min(1, max(0.1, foot))
        self.scale = min(1, max(0.1, scale))
    }

    // MARK: 手指

    /// 按下去。px、py 是手指在牠現在那個位子裡的哪裡（點，原點在位子左上角）
    mutating func grab(x px: Double, y py: Double, canLift: Bool) {
        guard px.isFinite, py.isFinite else { return }
        held = true
        self.canLift = canLift
        fingerX = px + x
        fingerY = py + y
        moveX = 0
        moveY = 0
        fromX = x
        fromY = y
        isResting = false
        // 一碰就陷，不等下一格
        stretch = min(stretch, log(SlimeSoftRule.pressDip))
        stretchV = 0
        dent = max(dent, SlimeSoftRule.dentTouch)
        placeDent()
    }

    /// 手指從按下去的地方拖了多少（點）
    mutating func drag(dx: Double, dy: Double) {
        guard held, dx.isFinite, dy.isFinite else { return }
        moveX = dx
        moveY = dy
    }

    /// 放開（被打斷也算）
    mutating func release() {
        guard held else { return }
        held = false
        if airborne {
            vx *= SlimeSoftRule.carry
            vy *= SlimeSoftRule.carry
        }
    }

    // MARK: 往前算

    /// 往前算 dt 秒。太久沒算只算 maxDt；dt 是 0、負的、不是數字就不動
    @discardableResult
    mutating func step(_ dt: Double, bounds: Bounds) -> [Event] {
        guard dt.isFinite, dt > 0, !isResting else { return [] }
        let span: Double = min(dt, SlimeSoftRule.maxDt)
        let count: Int = max(1, Int((span / SlimeSoftRule.substep).rounded(.up)))
        let h: Double = span / Double(count)
        var events: [Event] = []
        for _ in 0..<count {
            substep(h, bounds: bounds, events: &events)
        }
        if !isSane {
            // 不該發生；真的算壞了就回原形，不讓畫面飛走
            let keep: SlimeSoft = SlimeSoft(width: width, height: height, foot: foot, scale: scale)
            self = keep
            return events
        }
        settle()
        return events
    }

    private var isSane: Bool {
        x.isFinite && y.isFinite && vx.isFinite && vy.isFinite && stretch.isFinite && stretchV.isFinite
            && lean.isFinite && leanV.isFinite && dent.isFinite
    }

    private mutating func substep(_ h: Double, bounds: Bounds, events: inout [Event]) {
        let size: Double = self.size
        let left: Double = max(0, bounds.left)
        let right: Double = max(0, bounds.right)
        let up: Double = max(0, bounds.up)
        // 高矮、歪要往哪去
        var wantStretch: Double = 0
        var wantLean: Double = 0

        if held {
            let wantX: Double = fromX + moveX
            let wantY: Double = fromY + moveY
            if canLift {
                // 往上拉過頭就離開窗台；手指回到窗台高度就放回去
                if !airborne, -wantY > SlimeSoftRule.stick * size, up > 0 {
                    airborne = true
                    events.append(Event.unstick)
                } else if airborne, wantY >= 0, y > -1 {
                    airborne = false
                    touchDown(vy, size: size, events: &events)
                    vy = 0
                }
                let tx: Double = wantX >= 0 ? SlimeSoft.soften(wantX, limit: right) : -SlimeSoft.soften(-wantX, limit: left)
                let ty: Double = airborne ? -SlimeSoft.soften(-wantY, limit: up) : 0
                SlimeSoft.spring(&x, &vx, to: tx, hz: SlimeSoftRule.followHz, zeta: SlimeSoftRule.followZeta, h: h)
                SlimeSoft.spring(&y, &vy, to: ty, hz: SlimeSoftRule.followHz, zeta: SlimeSoftRule.followZeta, h: h)
                if airborne {
                    wantStretch = log(SlimeSoftRule.hang) + speedPull(size)
                } else {
                    // 還黏在窗台：往下是壓扁，往上先被拉高
                    let push: Double = max(wantY, -SlimeSoftRule.stick * size) + SlimeSoftRule.pressPush * size
                    wantStretch = log(FeelMath.squishSoft(dx: 0, dy: push, size: size).tall)
                }
                wantLean = SlimeSoft.clamp(vx * SlimeSoftRule.leanPerSpeed, most: SlimeSoftRule.leanMost * size)
            } else {
                // 只捏：身體不走，跟手指壓扁、拉高、歪過去
                let push: Double = wantY + SlimeSoftRule.pressPush * size
                wantStretch = log(FeelMath.squishSoft(dx: wantX, dy: push, size: size).tall)
                let most: Double = SlimeSoftRule.leanMost * size
                wantLean = wantX >= 0 ? SlimeSoft.soften(wantX, limit: most) : -SlimeSoft.soften(-wantX, limit: most)
                x = 0
                y = 0
                vx = 0
                vy = 0
            }
            SlimeSoft.spring(&stretch, &stretchV, to: wantStretch, hz: SlimeSoftRule.holdHz, zeta: SlimeSoftRule.holdZeta, h: h)
            SlimeSoft.spring(&lean, &leanV, to: wantLean, hz: SlimeSoftRule.leanHz, zeta: SlimeSoftRule.holdZeta, h: h)
            dent += (1 - dent) * (1 - exp(-h / SlimeSoftRule.dentIn))
            placeDent()
        } else {
            if airborne {
                // 掉下來：半空中不往家拉，只有重力
                vy += SlimeSoftRule.gravity * size * h
                x += vx * h
                y += vy * h
                if y >= 0, vy >= 0 {
                    let hit: Double = vy
                    y = 0
                    touchDown(hit, size: size, events: &events)
                    if hit > SlimeSoftRule.bounceMin * size {
                        vy = -hit * SlimeSoftRule.bounce
                    } else {
                        vy = 0
                        airborne = false
                    }
                }
                wantStretch = speedPull(size)
                wantLean = SlimeSoft.clamp(vx * SlimeSoftRule.leanPerSpeed, most: SlimeSoftRule.leanMost * size)
            } else {
                // 在窗台上：滑回家
                SlimeSoft.spring(&x, &vx, to: 0, hz: SlimeSoftRule.homeHz, zeta: SlimeSoftRule.homeZeta, h: h)
                y = 0
                vy = 0
            }
            SlimeSoft.spring(&stretch, &stretchV, to: wantStretch, hz: SlimeSoftRule.wobbleHz, zeta: SlimeSoftRule.wobbleZeta, h: h)
            SlimeSoft.spring(&lean, &leanV, to: wantLean, hz: SlimeSoftRule.leanHz, zeta: SlimeSoftRule.leanZeta, h: h)
            dent += (0 - dent) * (1 - exp(-h / SlimeSoftRule.dentOut))
        }

        // 不出界：左右、上面、窗台
        if x > right {
            x = right
            vx = held ? min(0, vx) : -abs(vx) * SlimeSoftRule.wallBounce
        } else if x < -left {
            x = -left
            vx = held ? max(0, vx) : abs(vx) * SlimeSoftRule.wallBounce
        }
        if y < -up {
            y = -up
            vy = max(0, vy)
        } else if y > 0 {
            y = 0
            vy = min(0, vy)
        }
        // 高矮不超過上下限
        let low: Double = log(FeelMath.softFlat)
        let high: Double = log(FeelMath.softTall)
        if stretch < low {
            stretch = low
            stretchV = max(0, stretchV)
        } else if stretch > high {
            stretch = high
            stretchV = min(0, stretchV)
        }
        dent = min(1, max(0, dent))
    }

    /// 碰到窗台那一下：壓扁，夠重才出聲
    private mutating func touchDown(_ speed: Double, size: Double, events: inout [Event]) {
        guard speed > 0 else { return }
        stretchV -= speed / size * SlimeSoftRule.squashKick
        if speed > SlimeSoftRule.landLoud * size {
            events.append(Event.land(min(1, speed / (SlimeSoftRule.landFull * size))))
        }
    }

    /// 移動時順著方向拉長：上下快就高，左右快就扁
    private func speedPull(_ size: Double) -> Double {
        let along: Double = (abs(vy) - abs(vx)) / (SlimeSoftRule.speedFull * size)
        return SlimeSoft.clamp(along, most: 1) * SlimeSoftRule.speedStretch
    }

    /// 手指現在在身體的哪裡：扣掉身體走掉的、再照壓扁的倍率換回去，夾在畫出來的那一塊裡
    private mutating func placeDent() {
        let tall: Double = exp(stretch)
        let wide: Double = 1 / tall
        let footX: Double = width / 2
        let footY: Double = height * foot
        let bx: Double = footX + (fingerX + moveX - x - footX) / wide
        let by: Double = footY + (fingerY + moveY - y - footY) / tall
        let half: Double = 0.5 * scale * 0.8
        let top: Double = foot - foot * scale * 0.92
        let bottom: Double = foot - foot * scale * 0.08
        dentX = min(0.5 + half, max(0.5 - half, bx / width))
        dentY = min(bottom, max(top, by / height))
    }

    /// 沒人碰、都差不多回原形了：整個歸零，畫面跟沒碰過一樣
    private mutating func settle() {
        guard !held, !airborne else { return }
        // 拆成三句：一長串比較容易讓編譯器算太久
        let home: Bool = abs(x) < 0.5 && abs(vx) < 4
        let shaped: Bool = abs(stretch) < 0.003 && abs(stretchV) < 0.03
        let upright: Bool = abs(lean) < 0.3 && abs(leanV) < 2
        guard home, shaped, upright, dent < 0.01 else { return }
        x = 0
        y = 0
        vx = 0
        vy = 0
        stretch = 0
        stretchV = 0
        lean = 0
        leanV = 0
        dent = 0
        isResting = true
    }

    // MARK: 給畫面

    var pose: Pose {
        if isResting { return Pose.rest }
        let tall: Double = min(FeelMath.softTall, max(FeelMath.softFlat, exp(stretch)))
        return Pose(dx: x, dy: y, wide: 1 / tall, tall: tall, lean: lean,
                    dentX: dentX, dentY: dentY, dent: dent, lifted: airborne)
    }

    /// 截圖用：按在身體左上、或拎到半空，各算到穩下來的樣子
    static func sample(_ kind: Sample, width: Double, height: Double, foot: Double, scale: Double, bounds: Bounds) -> Pose {
        var soft: SlimeSoft = SlimeSoft(width: width, height: height, foot: foot, scale: scale)
        let top: Double = soft.height * soft.foot * (1 - soft.scale)
        let body: Double = soft.height * soft.foot * soft.scale
        soft.grab(x: soft.width * (0.5 - 0.18 * soft.scale), y: top + body * 0.3, canLift: kind == Sample.lift)
        if kind == Sample.lift { soft.drag(dx: 0, dy: -bounds.up * 0.7) }
        for _ in 0..<60 { soft.step(1.0 / 60, bounds: bounds) }
        return soft.pose
    }

    // MARK: 小工具

    /// 越遠越拉不動，永遠到不了 limit。一開始幾乎一比一跟手
    static func soften(_ distance: Double, limit: Double) -> Double {
        guard distance > 0, limit > 0 else { return 0 }
        return limit * (1 - exp(-distance / limit))
    }

    private static func clamp(_ value: Double, most: Double) -> Double {
        max(-most, min(most, value))
    }

    /// 彈簧往 target 走一小步（先算速度再算位置，小步長下不會發散）
    private static func spring(_ value: inout Double, _ speed: inout Double, to target: Double,
                               hz: Double, zeta: Double, h: Double) {
        let w: Double = 2 * Double.pi * hz
        speed += (-w * w * (value - target) - 2 * zeta * w * speed) * h
        value += speed * h
    }
}
