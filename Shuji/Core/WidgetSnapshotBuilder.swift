import Foundation

extension WidgetSnapshot {
    /// 把狀態縮成給小工具看的快照。照主畫面狀態機的順序：挖出來了 → 放手測試 → 今天做了 → 今天請假 → 還沒做
    /// 節數用跟今天頁同一個算法（M2），四處同一個數字。
    /// 好幾個在養時（5-01）：現在看的那個今天還沒記就是它，不然挑今天還沒記的那一個，全記了就現在這個。
    /// pets 是在養的每一隻（照種下去的先後），小工具的按鈕、中尺寸一隻一列用（完整版第 1 項）
    static func make(state all: AppState, today t: DayKey, full: Bool = false, now: Date = Date()) -> WidgetSnapshot {
        let open = all.loggable(today: t)
        let pick = open.contains(where: { $0.id == all.habit?.id }) ? all.habit?.id : open.first?.id
        let state = pick.map { all.viewing($0) } ?? all
        guard let h = state.habit else {
            return WidgetSnapshot(trigger: "", floor: "", nodes: 0, status: .empty, day: t.string, updated: now, full: full)
        }
        let nodes = state.stats(today: t).nodes
        let status: WidgetSnapshot.Status = statusNow(of: state, today: t)
        // 畫牠要的：哪一隻、是不是蛋、叫什麼。算不出來就留 nil，小工具照舊只有字
        let slime: SlimeProfile? = state.slimeProfile(h.id, today: t)
        let egg: Bool? = slime.map { $0.look.stage == .egg }
        let pets: [Pet] = all.growing.map { pet($0, in: all, today: t, full: full) }
        return WidgetSnapshot(trigger: h.trigger, floor: state.activeFloor, nodes: nodes,
                              status: status, day: t.string, updated: now, full: full,
                              slimeKind: slime?.look.kind.rawValue, slimeEgg: egg,
                              slimeName: slime?.name, title: h.title,
                              habit: h.id, pets: pets)
    }

    /// state 現在看的那個習慣今天是什麼狀態
    private static func statusNow(of state: AppState, today t: DayKey) -> WidgetSnapshot.Status {
        if state.justDug != nil { return .dug }
        if state.letgo != nil { return .letgo }
        if let log = state.log(on: t) { return log.t == .leave ? .leave : .done }
        return .none
    }

    /// 在養的某一隻
    /// full：完整版買了沒。沒買的不帶穿戴（存檔裡的留著，小工具不畫）
    private static func pet(_ h: Habit, in all: AppState, today t: DayKey, full: Bool) -> Pet {
        let v: AppState = all.viewing(h.id)
        let slime: SlimeProfile? = v.slimeProfile(h.id, today: t)
        let egg: Bool? = slime.map { $0.look.stage == .egg }
        let wear: SlimeOutfit? = slime?.look.worn(full: full)
        let light: Bool = slime.map { Wardrobe.lightInk($0.look.kind) } ?? false
        return Pet(id: h.id, title: h.title, trigger: h.trigger, floor: v.activeFloor,
                   nodes: v.stats(today: t).nodes, status: statusNow(of: v, today: t),
                   slimeKind: slime?.look.kind.rawValue, slimeEgg: egg, slimeName: slime?.name,
                   wearHat: Wardrobe.image(wear?.hat, slot: .hat),
                   wearHead: Wardrobe.image(wear?.head, slot: .head),
                   wearFace: Wardrobe.image(wear?.face, slot: .face, light: light))
    }
}
