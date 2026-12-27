import Foundation

/// 給小工具看的一小份快照，放在 App Group 容器裡。
/// app 每次存檔順手寫一份；小工具只讀這個，不碰 state.json。
/// 2026-12-25 起小工具是完整版才有的（full 不是 true 就畫鎖卡），主畫面小、中兩種有「做了」按鈕：
/// 按了先記在 WidgetPending（Shared/WidgetPending.swift），app 回前景讀走、記進存檔。
struct WidgetSnapshot: Codable, Equatable {
    enum Status: String, Codable {
        /// 還沒種東西
        case empty
        /// 今天還沒記
        case none
        case done
        case leave
        /// 放手測試中，不用記
        case letgo
        /// 剛挖出來，還沒種下一個
        case dug
    }

    var trigger: String
    var floor: String
    var nodes: Int
    var status: Status
    /// 這份快照算的是哪一天（YYYY-MM-DD，凌晨四點換日）
    var day: String
    var updated: Date
    /// 買了完整版沒。不是 true（沒買、舊快照沒有這欄）小工具就畫鎖卡，見 WidgetPending.swift 的 locked
    var full: Bool? = nil
    // 下面四個是畫牠要的（docs/史萊姆-不無聊五樣-規格.md 第三節）。舊快照沒有，讀成 nil，小工具就照舊只有字。
    // 今天做了沒看 status，第幾天看 nodes
    /// 哪一隻：SlimeKind 的 rawValue（honey、taro…）
    var slimeKind: String? = nil
    /// 還是一顆蛋
    var slimeEgg: Bool? = nil
    /// 畫面上叫牠什麼：取過的名字，沒取是角色名
    var slimeName: String? = nil
    /// 習慣名（Habit.title）
    var title: String? = nil
    // 下面兩個是按鈕要的（docs/完整版買斷-規格.md 第 1 項）。舊快照沒有，小工具就不放按鈕
    /// 上面那幾欄講的是哪個習慣（Habit.id）
    var habit: String? = nil
    /// 在養的每一隻，照種下去的先後
    var pets: [Pet]? = nil

    /// 在養的一隻：中尺寸一隻一列，小尺寸挑今天還沒做的第一隻
    struct Pet: Codable, Equatable, Identifiable {
        /// Habit.id
        var id: String
        var title: String
        var trigger: String
        var floor: String
        var nodes: Int
        var status: Status
        var slimeKind: String? = nil
        var slimeEgg: Bool? = nil
        var slimeName: String? = nil
        // 牠戴的（完整版第 4 項）：要畫的圖名（Outfit-<id>），app 已經看過完整版、挑好深淺色。沒戴、沒買、舊快照都是 nil
        var wearHat: String? = nil
        var wearHead: String? = nil
        var wearFace: String? = nil
    }

    static let groupID = "group.org.domyweb.shuji"
    static let fileName = "widget.json"

    static func url() -> URL? {
        #if os(Linux)
        return nil // 只有在 Linux 上跑核心測試時才走這裡
        #else
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: groupID)?
            .appendingPathComponent(fileName)
        #endif
    }

    static func read(from url: URL? = WidgetSnapshot.url()) -> WidgetSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    @discardableResult
    func write(to url: URL? = WidgetSnapshot.url()) -> Bool {
        guard let url, let data = try? JSONEncoder().encode(self) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    /// 小工具畫面上現在該顯示什麼。快照寫的那天過了（換日），記了或請假都要變回「還沒記」。
    func display(today: DayKey) -> Status {
        if (status == .done || status == .leave) && day != today.string { return .none }
        return status
    }

    /// 預覽、還沒拿到資料時用
    static let sample = WidgetSnapshot(trigger: "起床喝完第一杯水", floor: "打開檔案寫一句", nodes: 12,
                                       status: .none, day: DayKey.today().string, updated: Date(), full: true,
                                       slimeKind: "taro", slimeEgg: false, slimeName: "紫水晶", title: "寫一句",
                                       habit: "sample",
                                       pets: [Pet(id: "sample", title: "寫一句", trigger: "起床喝完第一杯水",
                                                  floor: "打開檔案寫一句", nodes: 12, status: .none,
                                                  slimeKind: "taro", slimeEgg: false, slimeName: "紫水晶")])
}
