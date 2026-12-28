import Foundation

// 把捏捏史萊姆的物理（SlimeRig.swift）接到窗台那隻身上要用的純算式：
// 從牠那張圖的透明度量出外形、把物理的原形對到圖上、要不要回家。全部不用畫面，測試在 SlimeRigTests.swift。

/// 接上去要調的值
enum SlimeRigTune {
    /// 外形量幾個方向
    static let rays: Int = 180
    /// 透明度多少以上算身體（0 到 255）
    static let solid: UInt8 = 128
    /// 外形先抹平幾格（一格是 360 ÷ rays 度）。帽緣那種尖角抹掉，物理才不會打結
    static let smoothSpan: Int = 3
    /// 捏捏史萊姆的外形是平均半徑 0.98 個 R
    static let shapeMean: Double = 0.98
    /// 外形每個方向最短、最長幾個 R（物理最遠只找到 2.6 個 R）
    static let shapeLeast: Double = 0.4
    static let shapeMost: Double = 2.2
    /// 身體外面多畫一圈（R 的倍數、最少幾點）：邊緣的柔邊、影子、帽緣才不會被切掉
    static let skirt: Double = 0.3
    static let skirtMin: Double = 14
    /// 放開之後，停穩多久就回家（秒）；沒停穩最久等多久；分成兩隻的時候最久等多久（等牠們自己合回去）
    /// 2026-12-28 多米真機：放手太快被收走，0.7 → 1.8，讓牠自己晃完
    static let calmSeconds: Double = 1.8
    static let idleMost: Double = 6
    static let twinMost: Double = 14
    /// 每秒動不到這麼多個 R 才算停穩
    static let calmSpeed: Double = 0.25
    /// 回家那一段多快（秒，時間常數，越大越慢）。2026-12-28：0.11 → 0.25，慢慢滑回去
    static let homeEase: Double = 0.25
    /// 手指碰到身體外面這麼近也算碰到（點）：最少這麼多，身體大的照半徑的 0.22（物理自己認「在身體旁邊」也是 0.22 個 R）
    static let touchSlop: Double = 12
    static let touchSlopR: Double = 0.22
    static func slop(radius: Double) -> Double { max(touchSlop, radius * touchSlopR) }
    /// 一開始先空跑幾格、一格幾秒：讓牠在窗台上壓實，第一次碰才不會先往下沉一下
    static let settleSteps: Int = 60
    static let settleStep: Double = 1.0 / 120
    /// 按下去的凹最多畫幾個。Rig/SlimeRigSkin.metal 的 RigSkinDents 寫死同一個數字，要改兩邊一起改
    static let dentMost: Int = 8
    /// 凹畫多大：物理的凹（R × dentSize × 深度）再乘這個（小雲朵 SlimeView.drawJelly 的 1.2）
    static let dentWide: Double = 1.2
    /// 點一下：手指走不到這麼遠、按不到這麼久
    static let tapTravel: Double = 8
    static let tapSeconds: Double = 0.25
    /// 瞄準的時候第二根手指放上來：第一根還沒拉超過這麼遠（點）就改成兩指捏
    static let slingSwitch: Double = 24
    /// 掰成兩隻：1 開、0 關（捏捏史萊姆 2026-12-15 之後預設是關的，這裡開著，多米要的是掰得開）
    static let split: Double = 0   // 多米 2026-12-27：掰成兩隻再合回拿掉
    /// 拉到極限要撐幾秒才斷（捏捏史萊姆是 12，等於幾乎不會斷）
    static let splitHold: Double = 1.2

    /// 物理的數字：跟小雲朵同一種材質（麻糬，SlimeController 的 material），拿掉牠自己會做的事（走路、睡覺、張望、找你），只留手碰得到的。
    /// 2026-12-28 之前用果凍，多米真機說手感差
    static func params() -> FeelParams {
        var p: FeelParams = SlimeMaterial.mochi.defaults
        // 窗台：有重力、有窗台線、有左右牆；沒有碗、沒有擺飾
        p.scene = 1; p.bowl = 0; p.props = 0; p.deco = 0
        p.decoReal = 0; p.decoBody = 0; p.decoPush = 0; p.decoReact = 0; p.decoCat = 0; p.decoScare = 0
        // 牠自己不走、不睡、不變形：平常的樣子是習慣史萊姆自己畫的
        p.wander = 0; p.envRoam = 0; p.walkShow = 0; p.intro = 0; p.introSwim = 0
        p.camFollow = 0; p.camGrip = 0
        // 生命感只開兩樣：握著的時候還在呼吸（lifeHeld）、碰到晚一拍縮一下和大力拉完放手甩一甩（lifeFlinch）。
        // 其他的（自己休息張望、蠕動著走、喘、朝手指離開的地方探）照關；wander 是 0，開了 life2 牠也不會自己走
        p.life2 = 1; p.lifeHeld = 1; p.lifeFlinch = 1
        p.lifeRest = 0; p.lifeGait = 0; p.lifeBreath = 0; p.lifeAttend = 0
        p.sleep = 0; p.brain = 0; p.nap = 0; p.e4 = 0; p.echo = 0; p.imp = 0
        p.flee = 0; p.signature = 0; p.greetLook = 0; p.catAsk = 0; p.lookTarget = 0; p.peekaboo = 0
        p.pods = 0; p.morph = 0; p.jelly = 0; p.moodColor = 0; p.shake = 0
        // 不黏牆、不黏螢幕邊：放手就掉回窗台，不會掛在旁邊等很久才回家
        p.cling = 0; p.edgeCling = 0
        // 掰開
        p.split = split; p.splitHold = splitHold
        return p
    }
}

enum SlimeRigMath {
    /// 身體在圖的哪裡：重心（pixel）、最低的那一列。整張都是透明的就是 nil
    static func centre(alpha: [UInt8], wide: Int, tall: Int) -> (x: Double, y: Double, bottom: Int)? {
        guard wide > 0, tall > 0, alpha.count >= wide * tall else { return nil }
        var sx: Double = 0
        var sy: Double = 0
        var n: Double = 0
        var bottom: Int = -1
        for y in 0..<tall {
            let row: Int = y * wide
            for x in 0..<wide where alpha[row + x] >= SlimeRigTune.solid {
                sx += Double(x)
                sy += Double(y)
                n += 1
                bottom = y
            }
        }
        guard n > 0 else { return nil }
        return (x: sx / n, y: sy / n, bottom: bottom)
    }

    /// 從重心往四周量：每個方向走到第一段透明為止有多遠（pixel）。角度照 atan2(y, x)，y 往下
    static func profile(alpha: [UInt8], wide: Int, tall: Int, cx: Double, cy: Double, rays: Int) -> [Double] {
        guard wide > 0, tall > 0, rays > 2, alpha.count >= wide * tall else { return [] }
        let far: Int = Int((Double(wide * wide + tall * tall)).squareRoot()) + 1
        // 連續這麼多格透明才算出了身體（中間的小洞不算）
        let gap: Int = max(3, far / 60)
        var out: [Double] = []
        out.reserveCapacity(rays)
        for k in 0..<rays {
            let a: Double = Double(k) / Double(rays) * 2 * Double.pi
            let ux: Double = cos(a)
            let uy: Double = sin(a)
            var last: Int = 0
            var empty: Int = 0
            var step: Int = 0
            while step < far {
                let x: Int = Int((cx + ux * Double(step)).rounded())
                let y: Int = Int((cy + uy * Double(step)).rounded())
                if x < 0 || y < 0 || x >= wide || y >= tall { break }
                if alpha[y * wide + x] >= SlimeRigTune.solid {
                    last = step
                    empty = 0
                } else {
                    empty += 1
                    if empty > gap { break }
                }
                step += 1
            }
            out.append(Double(last))
        }
        return out
    }

    /// 一圈數字抹平（頭尾相接）
    static func smooth(_ ring: [Double], span: Int) -> [Double] {
        let n: Int = ring.count
        guard n > 2, span > 0 else { return ring }
        var out: [Double] = ring
        for i in 0..<n {
            var sum: Double = 0
            for d in -span...span { sum += ring[((i + d) % n + n) % n] }
            out[i] = sum / Double(span * 2 + 1)
        }
        return out
    }

    /// 這一圈當外形的話，R 是多少（跟捏捏史萊姆一樣：平均半徑是 0.98 個 R）
    static func radius(_ ring: [Double]) -> Double {
        guard !ring.isEmpty else { return 0 }
        var sum: Double = 0
        for r in ring { sum += r * r }
        return (sum / Double(ring.count)).squareRoot() / SlimeRigTune.shapeMean
    }

    /// 這一圈的外框（原點在圓心）
    static func box(_ ring: [Double]) -> (minX: Double, minY: Double, maxX: Double, maxY: Double) {
        var x0: Double = 0
        var x1: Double = 0
        var y0: Double = 0
        var y1: Double = 0
        let n: Int = ring.count
        for k in 0..<n {
            let a: Double = Double(k) / Double(n) * 2 * Double.pi
            let x: Double = cos(a) * ring[k]
            let y: Double = sin(a) * ring[k]
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        }
        return (minX: x0, minY: y0, maxX: x1, maxY: y1)
    }

    /// 把一個外框裡的點照比例搬到另一個外框裡
    static func fit(_ v: Double, from a0: Double, _ a1: Double, to b0: Double, _ b1: Double) -> Double {
        let span: Double = a1 - a0
        guard abs(span) > 1e-9 else { return (b0 + b1) / 2 }
        return b0 + (v - a0) / span * (b1 - b0)
    }

    /// 點在不在多邊形裡
    static func inside(_ x: Double, _ y: Double, _ poly: [(x: Double, y: Double)]) -> Bool {
        let n: Int = poly.count
        guard n > 2 else { return false }
        var hit: Bool = false
        var j: Int = n - 1
        for i in 0..<n {
            let a = poly[i]
            let b = poly[j]
            if (a.y > y) != (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x { hit.toggle() }
            j = i
        }
        return hit
    }

    /// 多邊形繞的方向：正的是順著 y 往下的座標順時針
    static func turning(_ poly: [(x: Double, y: Double)]) -> Double {
        let n: Int = poly.count
        guard n > 2 else { return 0 }
        var sum: Double = 0
        for i in 0..<n {
            let a = poly[i]
            let b = poly[(i + 1) % n]
            sum += a.x * b.y - b.x * a.y
        }
        return sum / 2
    }

    /// 放開之後該不該回家：停穩夠久，或是等太久了
    static func shouldHome(calm: Double, idle: Double, twin: Bool) -> Bool {
        if twin { return idle >= SlimeRigTune.twinMost }
        return calm >= SlimeRigTune.calmSeconds || idle >= SlimeRigTune.idleMost
    }

    /// 是不是點一下
    static func isTap(seconds: Double, travel: Double, fingers: Int) -> Bool {
        fingers <= 1 && seconds < SlimeRigTune.tapSeconds && travel < SlimeRigTune.tapTravel
    }
}
