import Foundation

extension WidgetSnapshot {
    /// 把狀態縮成給小工具看的快照。照主畫面狀態機的順序：挖出來了 → 放手測試 → 今天做了 → 今天請假 → 還沒做
    /// 節數用跟今天頁同一個算法（M2），四處同一個數字。
    /// 好幾個在養時（5-01）：現在看的那個今天還沒記就是它，不然挑今天還沒記的那一個，全記了就現在這個。
    static func make(state all: AppState, today t: DayKey, full: Bool = false, now: Date = Date()) -> WidgetSnapshot {
        let open = all.loggable(today: t)
        let pick = open.contains(where: { $0.id == all.habit?.id }) ? all.habit?.id : open.first?.id
        let state = pick.map { all.viewing($0) } ?? all
        guard let h = state.habit else {
            return WidgetSnapshot(trigger: "", floor: "", nodes: 0, status: .empty, day: t.string, updated: now, full: full)
        }
        let nodes = state.stats(today: t).nodes
        let status: WidgetSnapshot.Status
        if state.justDug != nil {
            status = .dug
        } else if state.letgo != nil {
            status = .letgo
        } else if let log = state.log(on: t) {
            status = log.t == .leave ? .leave : .done
        } else {
            status = .none
        }
        // 畫牠要的：哪一隻、是不是蛋、叫什麼。算不出來就留 nil，小工具照舊只有字
        let slime: SlimeProfile? = state.slimeProfile(h.id, today: t)
        let egg: Bool? = slime.map { $0.look.stage == .egg }
        return WidgetSnapshot(trigger: h.trigger, floor: state.activeFloor, nodes: nodes,
                              status: status, day: t.string, updated: now, full: full,
                              slimeKind: slime?.look.kind.rawValue, slimeEgg: egg,
                              slimeName: slime?.name, title: h.title)
    }
}
