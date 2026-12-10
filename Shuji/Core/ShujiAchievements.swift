import Foundation

/// 薯記的成就（多米 2026-12-10「加入成就」）。只數做了的、回來的、挖出來的，不數連續天數。
/// 算法都從存檔算得出來，所以重裝、還原備份也拿得回來。元件在 Achievements/VeggieAchievements.swift（蔬菜家族共用）。
enum ShujiAchievements {
    static let all: [VeggieAchievement] = [
        // 一節一節：所有習慣加起來記了幾節
        .init(id: "node1", title: "第一節", detail: "記下第一節", icon: "leaf", group: "一節一節"),
        .init(id: "node7", title: "七節", detail: "累積記 7 節", icon: "leaf.fill", group: "一節一節"),
        .init(id: "node30", title: "三十節", detail: "累積記 30 節", icon: "camera.macro", group: "一節一節"),
        .init(id: "node66", title: "六十六節", detail: "累積記 66 節", icon: "tree", group: "一節一節"),
        .init(id: "node100", title: "一百節", detail: "累積記 100 節", icon: "tree.fill", group: "一節一節"),
        .init(id: "node365", title: "一整年的份", detail: "累積記 365 節", icon: "sun.max.fill", group: "一節一節"),
        // 回來：斷了又接上
        .init(id: "return1", title: "接回來了", detail: "斷了之後回來記一節", icon: "arrow.uturn.backward", group: "回來"),
        .init(id: "return5", title: "常回來的人", detail: "回來過 5 次", icon: "arrow.triangle.2.circlepath", group: "回來"),
        .init(id: "skipReason", title: "照顧自己", detail: "跳過一天，說了理由", icon: "hand.raised", group: "回來"),
        // 田：習慣長得怎樣
        .init(id: "halfway", title: "走了一半", detail: "記到預計天數的一半", icon: "flag", group: "田"),
        .init(id: "estimate", title: "走完預計", detail: "記滿預計的天數", icon: "flag.checkered", group: "田"),
        .init(id: "review1", title: "開始四問", detail: "做完一次開始四問", icon: "checklist", group: "田"),
        .init(id: "letgoPass", title: "放手也會做", detail: "放手測試那幾天照樣做了", icon: "hand.thumbsup", group: "田"),
        .init(id: "twoHabits", title: "兩塊田", detail: "同時養兩個習慣", icon: "square.split.2x1", group: "田"),
        // 竹籃：挖出來的地瓜
        .init(id: "potato1", title: "第一顆地瓜", detail: "挖出第一顆地瓜", icon: "basket", group: "竹籃"),
        .init(id: "potato3", title: "一籃地瓜", detail: "竹籃裡有 3 顆地瓜", icon: "basket.fill", group: "竹籃"),
    ]

    /// 現在已經達成的成就
    static func earned(_ s: AppState, today t: DayKey) -> Set<String> {
        var e = Set<String>()
        let nodes = totalNodes(s)
        for (id, n) in [("node1", 1), ("node7", 7), ("node30", 30), ("node66", 66), ("node100", 100), ("node365", 365)] where nodes >= n {
            e.insert(id)
        }
        let returns = totalReturns(s, today: t)
        if returns >= 1 { e.insert("return1") }
        if returns >= 5 { e.insert("return5") }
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
        if s.basket.count >= 3 { e.insert("potato3") }
        return e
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
