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

    // MARK: 慢慢開的花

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
