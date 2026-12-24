import AppIntents
import Foundation

/// 「記今天做了」捷徑：接 Siri、捷徑 app、iPhone 15 Pro 以後的動作按鈕。
/// 動作按鈕要按住才觸發，手感跟 app 裡的按住一秒半接近，所以這是唯一准許從 app 外面記的入口。
/// 不開 app、不跳畫面，只回一句話。
/// 好幾個在養時（5-01）：今天只剩一個沒記就直接記那個；兩個以上照系統的方式問要記哪個。
struct LogNodeIntent: AppIntent {
    static let title: LocalizedStringResource = "記今天做了"
    static let description = IntentDescription("做完最小的一步之後記一次。今天記過、跳過，或正在放手試試，都不會重複記。")
    static let openAppWhenRun = false

    @Parameter(title: "習慣")
    var habit: HabitEntity?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        // app 正在跑就用它的 Store，畫面才會馬上更新；沒在跑就開一個接好小工具與提醒的
        let store = Store.live ?? Store.makeLive()
        var id = habit?.id
        if id == nil {
            let open = store.loggableHabits.map(HabitEntity.init)
            if open.count > 1 {
                // 參數是可選的：系統的簽名不管是收 [HabitEntity?] 還是 [HabitEntity]，這樣寫都對得上
                let picked: HabitEntity? = try await $habit.requestDisambiguation(among: open,
                                                                                  dialog: IntentDialog("要記哪個？"))
                id = picked?.id
            }
        }
        let reply = Self.log(into: store, habitID: id)
        return .result(dialog: IntentDialog(stringLiteral: reply))
    }

    /// 回一句給 Siri 唸的話。跟畫面上的狀態機同一個順序（Store.shortcutLog）。
    @MainActor
    static func log(into store: Store, habitID: String? = nil) -> String { store.shortcutLog(habitID: habitID) }
}

/// 在養的一個習慣（Siri 問「要記哪個」時列出來）
struct HabitEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "習慣"
    static let defaultQuery = HabitQuery()

    var id: String
    var name: String

    init(_ h: Habit) {
        id = h.id
        name = h.title
    }

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(stringLiteral: name) }
}

struct HabitQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [HabitEntity] {
        let store = Store.live ?? Store.makeLive()
        return store.state.growing.filter { identifiers.contains($0.id) }.map(HabitEntity.init)
    }

    /// 給系統列選項：今天還沒記的
    @MainActor
    func suggestedEntities() async throws -> [HabitEntity] {
        let store = Store.live ?? Store.makeLive()
        return store.loggableHabits.map(HabitEntity.init)
    }
}

/// 讓 Siri 聽得懂「習慣史萊姆記今天做了」，捷徑 app 也會自動列出來
struct ShujiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogNodeIntent(),
            phrases: [
                "\(.applicationName)記今天做了",
                "在\(.applicationName)記今天做了",
                "用\(.applicationName)記今天做了",
            ],
            shortTitle: "記今天做了",
            systemImageName: "drop.fill"
        )
    }
}
