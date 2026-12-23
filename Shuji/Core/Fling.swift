import Foundation

// 彈出窗外（2026-12-23，網頁粗版 .uiux/彈出窗外-粗版-2026-12-22）：按住往下拉、放手，牠飛出窗外落在五個地方之一。
// 全部是純算式，一放手整條路就算好，畫面照時間去問「現在在哪」。
// 座標：x 是窗景圖寬的倍數、y 是窗景圖高的倍數，原點在圖的左上角。時間是秒。
// 2026-12-23 介面重新規劃：要先按「出去玩」才是彈弓（平常牠身上只有捏）；彈出去玩 FlingRule.playSeconds 就回窗台。

/// 彈出窗外的規則（要真機調的值都放這裡）
enum FlingRule {
    /// 彈弓門檻：往下要拉超過幾點才算（而且往下的量要大於橫向的量），不到就當成捏一下
    static let pullDown: Double = 80
    /// 彈出去之後在窗外玩幾秒就回窗台
    static let playSeconds: Double = 180
}

/// 手指拉了多少
struct FlingPull: Equatable {
    /// 拉多遠算拉滿（點）
    static let full: Double = 150
    /// 最多歪幾弧度
    static let widest: Double = 1.05

    /// 拉了多遠，最多 full
    var length: Double
    /// 往哪邊飛（弧度，0 是正上方，正的往右）。往左拉就往右飛
    var angle: Double
    /// 是不是往下拉
    var down: Bool
    /// 放手會不會飛：往下拉超過 FlingRule.pullDown，而且往下的量大於橫向的量
    var armed: Bool

    init(dx: Double, dy: Double) {
        length = min(FlingPull.full, (dx * dx + dy * dy).squareRoot())
        down = dy > 0
        angle = max(-FlingPull.widest, min(FlingPull.widest, atan2(-dx, max(dy, 0.001))))
        armed = dy > FlingRule.pullDown && dy > abs(dx)
    }

    /// 出多少力，0 到 1
    var force: Double { down ? length * cos(angle) / FlingPull.full : 0 }

    /// 拉著的時候身體幾倍高、頭往手指那邊偏幾點
    var tall: Double {
        let far = length / FlingPull.full
        return down ? 0.94 - 0.46 * pow(far, 0.8) : 1 + 0.3 * far
    }
}

struct FlingPath: Equatable {
    /// 重力（圖高／秒平方）
    static let gravity: Double = 3.333
    /// 左右飛多遠的倍率
    static let side: Double = 0.85
    /// 圖的寬高比
    static let aspect: Double = 816.0 / 994.0
    /// 牠飛到窗外看起來多寬（圖寬的倍數）
    static let far: Double = 0.17
    private static let step: Double = 1.0 / 240

    struct Frame: Equatable {
        var x: Double
        var y: Double
        /// 身體多寬（圖寬的倍數）
        var width: Double
        /// 歪幾弧度
        var turn: Double
        /// 直的伸長幾倍（1 是原形）
        var tall: Double
        /// 往上飛
        var rising: Bool
    }

    enum Bump: Equatable {
        /// 撞到窗框、撞到風鈴、落地（數字是多重，0 到 1）
        case wall, bell, land(Double)
    }

    struct Event: Equatable {
        var time: Double
        var bump: Bump
        var x: Double
        var y: Double
    }

    /// 風鈴在哪、多大算碰到（圖寬、圖高的倍數）。窗戶矮沒掛風鈴就是 nil
    struct Bell: Equatable {
        var x: Double
        var y: Double
        var reach: Double
    }

    private(set) var frames: [Frame] = []
    private(set) var events: [Event] = []
    private(set) var spot: HomeSpot
    var duration: Double { Double(frames.count - 1) * FlingPath.step }

    /// 一放手的速度：往上（負的）、往右、幾秒到最高點。拉滿剛好飛到圖的最上面
    static func launch(_ pull: FlingPull, from y0: Double) -> (vx: Double, vy: Double, up: Double) {
        let high = max(0.01, pull.force * (y0 + 0.023))
        let vy = (2 * gravity * high).squareRoot()
        let up = vy / gravity
        return (vx: tan(pull.angle) * high * side / aspect / up, vy: -vy, up: up)
    }

    /// 拉著的時候的預告：飛到最高點前六成的九個點
    static func preview(_ pull: FlingPull, from y0: Double) -> [(x: Double, y: Double)] {
        let go = launch(pull, from: y0)
        return (1...9).map { i in
            let t = go.up * 0.62 * Double(i) / 9
            return (x: 0.5 + go.vx * t, y: y0 + go.vy * t + gravity * t * t / 2)
        }
    }

    /// y0 牠的腳在哪、home 牠現在多寬。spots 不能是空的，空的回 nil
    init?(_ pull: FlingPull, from y0: Double, home: Double, spots: [HomeSpot], bell: Bell? = nil) {
        guard let any = spots.first else { return nil }
        spot = any
        let dt = FlingPath.step
        let go = FlingPath.launch(pull, from: y0)
        let floor = min(0.88, y0)
        var x = 0.5
        var y = y0
        var vx = go.vx
        var vy = go.vy
        var t = 0.0
        var turn = 0.0
        var width = home
        var rung = false
        var caught: HomeSpot? = nil
        frames.append(Frame(x: x, y: y, width: width, turn: 0, tall: pull.tall, rising: true))
        // 一定會落地；上限只是保險
        while t < 6 {
            t += dt
            let before = y
            vy += FlingPath.gravity * dt
            x += vx * dt
            y += vy * dt
            let grown = min(1, t / (go.up * 1.15))
            width = home + (FlingPath.far - home) * (1 - pow(1 - grown, 3))
            let half = width * 0.4
            if t > 0.12, (x < half && vx < 0) || (x > 1 - half && vx > 0) {
                vx *= -0.62
                x = max(half, min(1 - half, x))
                events.append(Event(time: t, bump: .wall, x: x, y: y))
            }
            if let bell, !rung {
                let dy = (y - width * 0.35 * FlingPath.aspect - bell.y) / FlingPath.aspect
                if ((x - bell.x) * (x - bell.x) + dy * dy).squareRoot() < half + bell.reach {
                    rung = true
                    vx = -abs(vx) * 0.6 - 0.13
                    events.append(Event(time: t, bump: .bell, x: x, y: y))
                }
            }
            let lean = max(-0.6, min(0.6, vx / 2.9)) * (vy < 0 ? 1 : -1)
            turn += (lean - turn) * min(1, dt * 8)
            let stretch = 1 + min(0.3, abs(vy) / 4.3)
            // 剛放手從壓扁彈開
            let tall = stretch + (pull.tall - stretch) * exp(-t * 28)
            if vy > 0 {
                if let hit = spots.first(where: { before <= $0.y && y >= $0.y && abs(x - $0.x) < $0.reach }) {
                    caught = hit
                    y = hit.y
                } else if y >= floor {
                    y = floor
                }
            }
            frames.append(Frame(x: x, y: y, width: width, turn: turn, tall: tall, rising: vy < 0))
            if caught != nil || (vy > 0 && y >= floor) { break }
        }
        events.append(Event(time: t, bump: .land(1), x: x, y: y))

        // 落地之後跳到落腳處：抓到的原地彈兩下，沒抓到的跳去最近的那個
        var hops: [(x: Double, y: Double, high: Double, time: Double)] = []
        if let caught {
            spot = caught
        } else {
            spot = spots.min { FlingPath.gap($0, x, y) < FlingPath.gap($1, x, y) } ?? any
            let count = max(1, min(4, Int((FlingPath.gap(spot, x, y) / 0.2).rounded())))
            for i in 1...count {
                let q = Double(i) / Double(count)
                hops.append((x: x + (spot.x - x) * q, y: y + (spot.y - y) * q, high: 0.09, time: 0.36))
            }
        }
        if caught != nil { hops.append((x: spot.x, y: spot.y, high: 0.05, time: 0.3)) }
        hops.append((x: spot.x, y: spot.y, high: 0.022, time: 0.2))
        let small = width
        let landed = t
        let whole = hops.reduce(0) { $0 + $1.time }
        for (i, hop) in hops.enumerated() {
            let fromX = x
            let fromY = y
            let n = max(1, Int((hop.time / dt).rounded()))
            for k in 1...n {
                t += dt
                let q = Double(k) / Double(n)
                let along = min(1, (t - landed) / whole)
                x = fromX + (hop.x - fromX) * q
                y = fromY + (hop.y - fromY) * q
                frames.append(Frame(x: x, y: y - sin(q * Double.pi) * hop.high, width: small + (spot.size - small) * along,
                                    turn: turn * (1 - along) + spot.tilt * Double.pi / 180 * along,
                                    tall: FlingPath.squash(since: Double(k) * dt, power: i == 0 ? 1 : 0.6), rising: false))
            }
            events.append(Event(time: t, bump: .land(i == hops.count - 1 ? 0.35 : 0.6), x: x, y: y))
        }
    }

    /// 離落腳處多遠（圖寬的倍數，上下算輕一點）
    private static func gap(_ s: HomeSpot, _ x: Double, _ y: Double) -> Double {
        let dx = s.x - x
        let dy = (s.y - y) * 0.6 / aspect
        return (dx * dx + dy * dy).squareRoot()
    }

    /// 落地壓一下再晃回來
    static func squash(since t: Double, power: Double) -> Double {
        1 - 0.42 * power * exp(-t * 9) * cos(t * 22)
    }

    func frame(at t: Double) -> Frame {
        frames[max(0, min(frames.count - 1, Int((t / FlingPath.step).rounded())))]
    }
}

// MARK: - 出門的紀錄與明信片

/// 彈出去一次。明信片從這裡算，不另外存
struct Outing: Codable, Equatable {
    var habit: String
    var day: DayKey
    /// HomeSpot.id
    var spot: String
    /// 帶回來的明信片看過了沒。nil 當成還沒
    var seen: Bool? = nil
    /// 幾點彈出去的（1970 起算的秒數）。選填：舊存檔沒有，當成已經回窗台了
    var leftAt: Double? = nil
}

/// 收到的一張
struct Postcard: Identifiable, Equatable {
    var spot: HomeSpot
    var habit: String
    /// 去的那天
    var day: DayKey
    var id: String { spot.id }
}

extension AppState {
    /// 今天牠彈去了哪裡（玩完回窗台了也算，窗外那一扇今天照這個畫）；今天沒出去是 nil
    func outSpot(_ habitID: String, today: DayKey) -> HomeSpot? {
        outings.last { $0.habit == habitID && $0.day == today }.flatMap { HomeSpot.find($0.spot) }
    }

    /// 今天彈出去過了沒（回來了也算）
    func wentOut(_ habitID: String, today: DayKey) -> Bool {
        outings.contains { $0.habit == habitID && $0.day == today }
    }

    /// 牠還要在窗外玩幾秒。今天沒出去、已經回窗台、沒記出門時間（舊存檔）都是 nil
    func playLeft(_ habitID: String, today: DayKey, now: Date) -> Double? {
        guard let o = outings.last(where: { $0.habit == habitID && $0.day == today }), let leftAt = o.leftAt else { return nil }
        let gone: Double = now.timeIntervalSince1970 - leftAt
        // 手機時間被往回調很多的也當成回來了，不會卡在外面
        guard abs(gone) < FlingRule.playSeconds else { return nil }
        return FlingRule.playSeconds - max(0, gone)
    }

    /// 牠現在在窗外的哪裡玩；回窗台了、今天沒出去都是 nil
    func playingSpot(_ habitID: String, today: DayKey, now: Date) -> HomeSpot? {
        guard playLeft(habitID, today: today, now: now) != nil else { return nil }
        return outSpot(habitID, today: today)
    }

    /// 今天可不可以出門：做過了、今天還沒出去過（回來了也不能再去）、還沒畢業、沒在出遠門。蛋做了就孵出來，不用另外擋
    func canFling(_ habitID: String, today: DayKey) -> Bool {
        guard didLog(habitID, on: today), !basket.contains(where: { $0.habit == habitID }) else { return false }
        return !isTraveling(habitID, today: today) && !outings.contains { $0.habit == habitID && $0.day == today }
    }

    /// 收到的明信片：一個地方一張，留第一次去的那次。今天去的明天才有
    func postcards(today: DayKey) -> [Postcard] {
        var got = Set<String>()
        return outings.compactMap { o -> Postcard? in
            guard o.day < today, let spot = HomeSpot.find(o.spot), got.insert(o.spot).inserted else { return nil }
            return Postcard(spot: spot, habit: o.habit, day: o.day)
        }
    }

    /// 剛帶回來、還沒看過的那張：最近一次出門是第一次去的地方才有
    func newPostcard(_ habitID: String, today: DayKey) -> Postcard? {
        guard let o = outings.last(where: { $0.habit == habitID && $0.day < today }), o.seen != true else { return nil }
        return postcards(today: today).first { $0.id == o.spot && $0.habit == habitID && $0.day == o.day }
    }

    /// 又去了同一個地方：隔天還沒做之前講這一句。去過很久的不講
    func homecomingLine(_ habitID: String, today: DayKey) -> String? {
        guard let i = outings.lastIndex(where: { $0.habit == habitID && $0.day < today }) else { return nil }
        let o = outings[i]
        guard DayKey.days(from: o.day, to: today) <= 7, outings[..<i].contains(where: { $0.spot == o.spot }) else { return nil }
        return HomeSpot.find(o.spot)?.again
    }
}
