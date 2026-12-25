import Foundation
import Observation

/// 跟蛋對答的狀態：五步，題目與選項都寫死在 app 裡，完全不連網（2026-12-25 拿掉 AI，docs/完整版-文字草稿.md 第四節）。
/// 選類別 → 選範本（或自己打一個最小的）→ 確認時間 → 確認備案 → 開始養。畫面在 TalkView。
/// 原本的對手、擋開、犒賞三步拿掉了，那三格種下去時由 HabitPresets 自動補（Store.plant）。
/// 選過的只在這裡，換頁就沒了。
@MainActor
@Observable
final class TalkModel {
    enum Step: Int {
        case kind = 1, floor, trigger, backup, plan

        /// 這一步是從幾個選項裡挑一個（也可以自己打）
        var picks: Bool { self == .floor || self == .trigger || self == .backup }
        /// 可以按「先不用」跳過
        var skippable: Bool { self == .backup }
    }

    /// 全部的範本。正式版是 HabitTemplates.all；測試可以換一份
    let templates: [HabitTemplate]

    private(set) var step: Step = .kind
    private(set) var category: TemplateCategory?
    /// 挑的那個範本；自己打最小一步的話是 nil
    private(set) var template: HabitTemplate?
    /// 習慣那一句（範本帶的）。自己打的是空的，顯示時用最小一步
    private(set) var name = ""
    private(set) var floor = ""
    private(set) var trigger = ""
    /// 不順的時候；按「先不用」是空的，種下去時補預設
    private(set) var backup = ""

    var draft = ""
    /// 按了「都不是，自己填」：這一步自己打
    var typing = false

    init(templates: [HabitTemplate] = HabitTemplates.all) {
        self.templates = templates
    }

    // MARK: 畫面要的

    /// 預估幾天：沒有 AI 判難度了，一律中等
    var days: Int { HabitDifficulty.medium.days }

    /// 第 2 步的選項：這一類的範本
    var templateOptions: [HabitTemplate] {
        guard let category else { return [] }
        return HabitTemplates.list(category, in: templates)
    }

    /// 第 3 步的選項：範本帶的那個時機排第一個，後面接常用的
    var triggerOptions: [String] {
        TalkModel.merged(first: template?.trigger ?? "", rest: Phrases.triggerExamples)
    }

    /// 第 4 步的選項：範本帶的那個備案排第一個，後面接通用的三個
    var backupOptions: [String] {
        TalkModel.merged(first: template?.backup ?? "", rest: Array(HabitPresets.general.backup.prefix(3)))
    }

    /// 第 3、4 步現在這一步的選項（第 2 步的選項是範本，看 templateOptions）
    var options: [String] {
        switch step {
        case .trigger: return triggerOptions
        case .backup: return backupOptions
        case .kind, .floor, .plan: return []
        }
    }

    private static func merged(first: String, rest: [String]) -> [String] {
        var list: [String] = []
        for s in [first] + rest where !s.isEmpty && !list.contains(s) { list.append(s) }
        return list
    }

    /// 這個範本要完整版才能用
    func isLocked(_ t: HabitTemplate, full: Bool) -> Bool {
        HabitTemplates.isLocked(t, full: full, in: templates)
    }

    var draftValue: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var draftLimit: Int { TalkModel.limit(step) }

    /// 最小一步不能是「不做某件事」
    var draftNegative: Bool { step == .floor && Wording.isNegative(draftValue) }

    var canSend: Bool { !draftValue.isEmpty && !draftNegative }

    /// 這一步現在是輸入框（不是選項）
    var showsInput: Bool {
        switch step {
        case .kind, .plan: return false
        // 這一類沒有範本（或沒選類別就進來）：只能自己打
        case .floor: return typing || templateOptions.isEmpty
        case .trigger, .backup: return typing
        }
    }

    /// 答過任何一題：按取消要先問「不養了」還是「繼續回答」
    var hasAnswers: Bool { category != nil || !floor.isEmpty }

    // MARK: 進度（一點一步）

    static let path: [Step] = [.kind, .floor, .trigger, .backup, .plan]

    /// 現在是第幾步（第 1 題就是 1）
    var position: Int { step.rawValue }

    /// 一共幾步。開始養那頁 position == total，全亮
    var total: Int { TalkModel.path.count }

    // MARK: 改成自己填，帶過去的東西

    /// 自己填那兩格一開始的樣子：答過的都帶過去
    struct ManualSeed: Equatable {
        var name = ""
        var floor = ""
        var trigger = ""
        var backup = ""
    }

    var manualSeed: ManualSeed {
        var s = ManualSeed(name: name, floor: floor, trigger: trigger, backup: backup)
        let typed: String = draftValue
        // 打到一半的字也帶過去
        if step == .floor, s.floor.isEmpty { s.floor = TalkModel.clip(typed, HabitTemplates.floorLimit) }
        if step == .trigger, s.trigger.isEmpty { s.trigger = TalkModel.clip(typed, HabitTemplates.triggerLimit) }
        return s
    }

    /// 最後那頁的小字：照這樣做大概哪一天，連年份
    static func dueLine(today: DayKey, days: Int) -> String {
        let d = today.adding(days)
        return "順利的話，大約 \(d.year) 年 \(d.month) 月 \(d.day) 日養成。快慢每個人不同，我每週會跟你說走到哪。"
    }

    /// 上一步選的那句，靠右的泡泡
    var bubble: String? {
        let s: String
        switch step {
        case .kind: s = ""
        case .floor: s = category?.title ?? ""
        case .trigger: s = floor
        case .backup: s = trigger
        case .plan: s = backup.isEmpty ? trigger : backup
        }
        return s.isEmpty ? nil : s
    }

    // MARK: 使用者的動作

    /// 第 1 步：選了類別。換了一類，後面答的都清掉
    func pickCategory(_ c: TemplateCategory) {
        if c != category {
            category = c
            clearPlan()
        }
        go(.floor)
    }

    /// 第 2 步：挑了一個範本，整份帶進來。時機、備案在後面兩步還可以改。
    /// 鎖著的範本不會走到這裡（畫面先開付費頁）
    func pickTemplate(_ t: HabitTemplate) {
        if template?.id != t.id {
            trigger = ""
            backup = ""
        }
        template = t
        category = t.category
        name = TalkModel.clip(t.name, HabitTemplates.nameLimit)
        floor = TalkModel.clip(t.floor, HabitTemplates.floorLimit)
        go(.trigger)
    }

    /// 第 2 步：自己打了一個最小的。不是範本，習慣那一句空著
    func pickFloor(_ text: String) {
        let v: String = TalkModel.clip(text, HabitTemplates.floorLimit)
        guard !v.isEmpty, !Wording.isNegative(v) else { return }
        if template != nil || v != floor {
            template = nil
            name = ""
        }
        floor = v
        go(.trigger)
    }

    func pickTrigger(_ text: String) {
        let v: String = TalkModel.clip(text, HabitTemplates.triggerLimit)
        guard !v.isEmpty else { return }
        trigger = v
        go(.backup)
    }

    func pickBackup(_ text: String) {
        let v: String = TalkModel.clip(text, HabitTemplates.backupLimit)
        guard !v.isEmpty else { return }
        backup = v
        go(.plan)
    }

    /// 目前這一步挑了或打了這句（第 2 到 4 步）
    func pick(_ text: String) {
        switch step {
        case .floor: pickFloor(text)
        case .trigger: pickTrigger(text)
        case .backup: pickBackup(text)
        case .kind, .plan: break
        }
    }

    /// 備案按「先不用」：空著往下走，種下去時照這類習慣補一個
    func skip() {
        guard step.skippable else { return }
        backup = ""
        go(.plan)
    }

    /// 「都不是，自己填」：留在這一步自己打
    func typeOwn() {
        draft = ""
        typing = true
    }

    /// 排隊的「自己填」：不挑類別，直接打一個最小的
    func ownFloor() {
        go(.floor)
        typing = true
    }

    /// 排隊的那一句拿來養：最小一步先帶好，從確認時間開始。那一句剛好是範本的，整份一起帶
    func start(floor text: String) {
        let v: String = TalkModel.clip(text, HabitTemplates.floorLimit)
        guard !v.isEmpty else { return }
        clearPlan()
        if let t = templates.first(where: { $0.floor == v }) {
            template = t
            category = t.category
            name = t.name
        } else {
            category = nil
        }
        floor = v
        go(.trigger)
    }

    /// 回上一步。沒有上一步可以回是 false
    @discardableResult
    func back() -> Bool {
        // 正在自己打：先收起輸入框，回到選項（這一步有選項才收）
        if typing, hasOptions {
            go(step)
            return true
        }
        switch step {
        case .kind:
            return false
        case .floor:
            go(.kind)
        case .trigger:
            go(.floor)
            // 自己打的那一句放回輸入框，可以接著改
            if template == nil, !floor.isEmpty {
                typing = true
                draft = floor
            }
        case .backup:
            go(.trigger)
        case .plan:
            go(.backup)
        }
        return true
    }

    /// 這一步有選項可以挑
    private var hasOptions: Bool {
        switch step {
        case .kind, .plan: return false
        case .floor: return !templateOptions.isEmpty
        case .trigger, .backup: return true
        }
    }

    /// 畫面關掉。以前要取消還在等的那一次 AI，現在沒有東西要停，留著讓舊呼叫照樣能編
    func cancel() {}

    /// 全部清掉，回第 1 步
    func restart() {
        category = nil
        clearPlan()
        go(.kind)
    }

    private func clearPlan() {
        template = nil
        name = ""
        floor = ""
        trigger = ""
        backup = ""
    }

    private static func limit(_ s: Step) -> Int {
        switch s {
        case .kind, .floor: return HabitTemplates.floorLimit
        case .trigger, .plan: return HabitTemplates.triggerLimit
        case .backup: return HabitTemplates.backupLimit
        }
    }

    /// 換到某一步
    private func go(_ s: Step) {
        step = s
        draft = ""
        typing = false
    }

    /// 去頭尾空白，截到那一格收的長度（用 UTF-16 數，表情符號一個算兩個以上，跟存檔的算法一樣）
    static func clip(_ text: String, _ limit: Int) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.utf16.count > limit { s.removeLast() }
        return s
    }
}

#if DEBUG
extension TalkModel {
    /// 模擬器拍圖用：啟動參數 -talkDemo N。1 選類別、2 選範本、3 確認時間、4 確認備案、5 開始養、6 自己打最小的一步
    static func demo(_ n: Int, templates: [HabitTemplate] = HabitTemplates.all) -> TalkModel {
        let m = TalkModel(templates: templates)
        guard n > 1 else { return m }
        m.pickCategory(.learn)
        if n == 6 {
            m.typeOwn()
            return m
        }
        guard n > 2, let first = m.templateOptions.first else { return m }
        m.pickTemplate(first)
        guard n > 3 else { return m }
        m.pickTrigger(first.trigger)
        guard n > 4 else { return m }
        m.pickBackup(first.backup)
        return m
    }
}
#endif
