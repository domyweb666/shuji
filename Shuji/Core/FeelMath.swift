import Foundation

/// 手感用到的算式（docs/handoff/gamified-changes.md「手感」，2026-12-20）。純算式、沒有狀態，單元測試測得到。
enum FeelMath {
    /// 按住一節要幾秒
    static let holdSeconds: Double = 1.5
    /// 按住分三段，每段結束震一下、越來越強；第 3 下就是按滿那一刻
    static let holdBeats = 3

    /// 第幾下在按住後幾秒
    static func beatTime(_ stage: Int) -> Double { holdSeconds * Double(stage) / Double(holdBeats) }

    /// 記好之後地瓜沉下去幾點
    static let sink: Double = 10

    /// 橡皮筋：拉得越遠越重，永遠拉不到 limit
    static func rubber(_ distance: Double, limit: Double) -> Double {
        guard distance > 0, limit > 0 else { return 0 }
        return limit * (1 - 1 / (distance * 0.55 / limit + 1))
    }

    // MARK: 拔地瓜

    /// 手指往上拖多遠才拔得出來
    static let pullDistance: Double = 150
    /// 拔的時候地瓜最多跟上來多少（越往上越重）
    static func lift(_ up: Double) -> Double { rubber(up, limit: 90) }

    // MARK: 開始四問的量表

    /// 手指在整排的 x（0 到 width）對到第幾格（1 到 count）。超出兩端算最邊那格
    static func cell(at x: Double, width: Double, count: Int) -> Int {
        guard width > 0, count > 0 else { return 1 }
        return max(1, min(count, Int(x / width * Double(count)) + 1))
    }

    /// 超出兩端多遠：左邊是負的、右邊是正的，中間是 0。edge 是最邊那格的半寬
    static func overshoot(_ x: Double, width: Double, edge: Double) -> Double {
        if x < edge { return x - edge }
        if x > width - edge { return x - (width - edge) }
        return 0
    }

    /// 拉過頭時第 n 格跟著移多少：靠拉的那頭移最多，另一頭不動，中間的間隔一起被拉開
    static func cellShift(_ n: Int, count: Int, over: Double) -> Double {
        guard count > 1, over != 0 else { return 0 }
        let pulled = rubber(abs(over), limit: 18)
        let along = Double(n - 1) / Double(count - 1)
        return over > 0 ? pulled * along : -pulled * (1 - along)
    }

    // MARK: 捏史萊姆（docs/史萊姆-農場-規格.md 第三批）

    /// 最扁、最高各到幾倍（高的倍率）。拖再遠也到不了
    static let squishFlat: Double = 0.68
    static let squishTall: Double = 1.3
    /// 按住還沒拖的時候，先陷下去幾點
    static let squishPress: Double = 14

    /// 手指拖了 (dx, dy)，身體寬 size → 寬、高各幾倍。
    /// 往下是壓扁、往上是拉高，左右算一半的壓；越遠越重。寬是高的倒數，看起來一樣大一團
    static func squish(dx: Double, dy: Double, size: Double) -> (wide: Double, tall: Double) {
        guard size > 0 else { return (wide: 1, tall: 1) }
        // 正的是壓、負的是拉
        let push = dy + abs(dx) * 0.5
        // 拖到身體寬的三分之一左右就走了一半
        let reach = size * 0.35
        let far = 1 - 1 / (1 + abs(push) / reach)
        let tall = push >= 0 ? 1 - (1 - squishFlat) * far : 1 + (squishTall - 1) * far
        return (wide: 1 / tall, tall: tall)
    }

    // MARK: 一碰就陷、可以拎（2026-12-25，SlimeSoft）

    /// 軟身體最扁、最高各到幾倍（比上面那組寬）
    static let softFlat: Double = 0.5
    static let softTall: Double = 1.6

    /// 跟 squish 同一條算式，上下限換成 softFlat、softTall。上面那個留給彈弓以外的舊路，值不動
    static func squishSoft(dx: Double, dy: Double, size: Double) -> (wide: Double, tall: Double) {
        guard size > 0, dx.isFinite, dy.isFinite else { return (wide: 1, tall: 1) }
        let push: Double = dy + abs(dx) * 0.5
        let reach: Double = size * 0.35
        let far: Double = 1 - 1 / (1 + abs(push) / reach)
        let tall: Double = push >= 0 ? 1 - (1 - softFlat) * far : 1 + (softTall - 1) * far
        return (wide: 1 / tall, tall: tall)
    }

    // MARK: 慢慢開的花

    /// 記好之後幾秒花開始開（原本在舊的藤 VineModel 裡，等葉子長出來的時間；值沒變）
    static let bloomDelay: Double = 0.8
    /// 花瓣幾秒開完
    static let bloomSeconds: Double = 0.8

    /// 第 k 片花瓣開到哪（0 到 1）。一片接一片，全部在 bloomSeconds 內開完
    static func petal(_ k: Int, of count: Int, at t: Double) -> Double {
        let each = 0.6
        let start = count > 1 ? (1 - each) * Double(k) / Double(count - 1) : 0
        let x = max(0, min(1, (t / bloomSeconds - start) / each))
        return x * x * (3 - 2 * x)
    }
}
