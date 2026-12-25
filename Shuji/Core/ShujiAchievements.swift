import Foundation

/// 習慣史萊姆的成就（多米 2026-12-10「加入成就」）。只數做了的、回來的、挖出來的，不數連續天數（完整版例外，見 完整版買斷-規格 第 7 項；成就照舊不數）。
/// 算法都從存檔算得出來，所以重裝、還原備份也拿得回來。元件在 Achievements/VeggieAchievements.swift（蔬菜家族共用）。
enum ShujiAchievements {
    static let all: [VeggieAchievement] = [
        // 一天一天：所有習慣加起來做了幾天
        .init(id: "node1", title: "第一天", detail: "做了第一次", icon: "leaf", group: "一天一天"),
        .init(id: "node7", title: "七天", detail: "累積做了 7 天", icon: "leaf.fill", group: "一天一天"),
        .init(id: "node30", title: "三十天", detail: "累積做了 30 天", icon: "camera.macro", group: "一天一天"),
        .init(id: "node66", title: "六十六天", detail: "累積做了 66 天", icon: "tree", group: "一天一天"),
        .init(id: "node100", title: "一百天", detail: "累積做了 100 天", icon: "tree.fill", group: "一天一天"),
        .init(id: "node365", title: "一整年的份", detail: "累積做了 365 天", icon: "sun.max.fill", group: "一天一天"),
        // 回來：斷了又接上
        .init(id: "return1", title: "接回來了", detail: "斷了之後又回來做", icon: "arrow.uturn.backward", group: "回來"),
        .init(id: "return5", title: "常回來的人", detail: "回來過 5 次", icon: "arrow.triangle.2.circlepath", group: "回來"),
        .init(id: "skipReason", title: "照顧自己", detail: "跳過一天，說了理由", icon: "hand.raised", group: "回來"),
        // 田：習慣長得怎樣
        .init(id: "halfway", title: "走了一半", detail: "做到預計天數的一半", icon: "flag", group: "長大"),
        .init(id: "estimate", title: "走完預計", detail: "做滿預計的天數", icon: "flag.checkered", group: "長大"),
        .init(id: "review1", title: "開始四問", detail: "做完一次開始四問", icon: "checklist", group: "長大"),
        .init(id: "letgoPass", title: "放手也會做", detail: "放手測試那幾天照樣做了", icon: "hand.thumbsup", group: "長大"),
        .init(id: "twoHabits", title: "兩隻一起養", detail: "同時養兩個習慣", icon: "square.split.2x1", group: "長大"),
        // 養成了：挖出來的地瓜（2026-12-13 竹籃改名全部習慣，分組跟著改）
        .init(id: "potato1", title: "第一隻畢業", detail: "第一隻史萊姆畢業了", icon: "basket", group: "養成了"),
        .init(id: "potato3", title: "三隻畢業", detail: "養成 3 個習慣", icon: "basket.fill", group: "養成了"),
    ]

    /// 成就頁分組標題旁邊的小字
    static let groupNotes: [String: String] = [
        "一天一天": "做了幾天",
        "回來": "斷了又回來",
        "長大": "養得怎樣",
        "養成了": "畢業的習慣",
    ]

    /// 一節一節那六張要幾節（達成和進度環共用這一張表）
    static let nodeGoals: [(id: String, goal: Int)] = [
        ("node1", 1), ("node7", 7), ("node30", 30), ("node66", 66), ("node100", 100), ("node365", 365),
    ]
    static let returnGoal = 5
    static let basketGoal = 3

    /// 現在已經達成的成就
    static func earned(_ s: AppState, today t: DayKey) -> Set<String> {
        var e = Set<String>()
        let nodes = totalNodes(s)
        for g in nodeGoals where nodes >= g.goal {
            e.insert(g.id)
        }
        let returns = totalReturns(s, today: t)
        if returns >= 1 { e.insert("return1") }
        if returns >= returnGoal { e.insert("return5") }
        if s.records.contains(where: { $0.isActive && $0.kind == .leave && !($0.reason ?? "").isEmpty }) { e.insert("skipReason") }
        // 預計天數：現在在養的任何一個走到一半、走完
        for h in s.growing {
            var one = s
            one.habit = h
            guard let p = one.estimateProgress(today: t), p.total > 0 else { continue }
            if p.done * 2 >= p.total { e.insert("halfway") }
            if p.done >= p.total { e.insert("estimate") }
        }
        if !s.reviews.isEmpty { e.insert("review1") }
        if s.marks.contains(where: { $0.kind == .letgoEnd && $0.pass == true }) { e.insert("letgoPass") }
        if s.growing.count >= 2 { e.insert("twoHabits") }
        if s.basket.count >= 1 { e.insert("potato1") }
        if s.basket.count >= basketGoal { e.insert("potato3") }
        return e
    }

    /// 累積型的成就數到哪（成就貼紙的進度環）：代號 → 數到多少／目標多少。
    /// 做過一次就算的（第一節、接回來了、第一顆地瓜…）和看有沒有的（兩塊田、開始四問…）不在裡面。
    /// 走了一半、走完預計看在養的裡面走最遠的那一個；沒有預計天數就沒有這兩張的進度。純計算
    static func progress(_ s: AppState, today t: DayKey) -> [String: VeggieProgress] {
        var p: [String: VeggieProgress] = [:]
        let nodes = totalNodes(s)
        for g in nodeGoals where g.goal > 1 {
            p[g.id] = VeggieProgress(value: nodes, goal: g.goal)
        }
        p["return5"] = VeggieProgress(value: totalReturns(s, today: t), goal: returnGoal)
        p["potato3"] = VeggieProgress(value: s.basket.count, goal: basketGoal)
        if let best = furthestEstimate(s, today: t) {
            // 走了一半：記的天數兩倍到預計天數，跟 earned 的 done * 2 >= total 同一條
            p["halfway"] = VeggieProgress(value: best.done, goal: (best.total + 1) / 2)
            p["estimate"] = VeggieProgress(value: best.done, goal: best.total)
        }
        return p
    }

    /// 在養的裡面走最遠的（記了幾天／預計幾天的比例最高）
    static func furthestEstimate(_ s: AppState, today t: DayKey) -> (done: Int, total: Int)? {
        var best: (done: Int, total: Int)? = nil
        for h in s.growing {
            var one = s
            one.habit = h
            guard let p = one.estimateProgress(today: t), p.total > 0 else { continue }
            if let b = best, b.done * p.total >= p.done * b.total { continue }
            best = p
        }
        return best
    }

    /// 所有習慣加起來記了幾節：同一個習慣同一天只算一次，看那天最後一筆
    static func totalNodes(_ s: AppState) -> Int {
        var last: [String: LogKind] = [:]
        for r in s.records where r.isActive { last["\(r.habit)|\(r.day.string)"] = r.kind }
        let fromRecords = last.values.filter { $0 == .done }.count
        // 竹籃裡舊版（沒有逐日紀錄）的地瓜也算進去
        let legacy = s.basket.filter { p in p.habit.map { id in !s.records.contains { $0.habit == id } } ?? true }
            .reduce(0) { $0 + $1.nodes }
        return fromRecords + legacy
    }

    /// 回來過幾次：在養的每一個加上竹籃裡地瓜記的
    static func totalReturns(_ s: AppState, today t: DayKey) -> Int {
        var n = 0
        for h in s.growing {
            var one = s
            one.habit = h
            n += one.stats(today: t).ret
        }
        return n + s.basket.reduce(0) { $0 + $1.ret }
    }
}
