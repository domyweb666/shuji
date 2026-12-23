import Foundation

/// 給小工具看的一小份快照，放在 App Group 容器裡。
/// app 每次存檔順手寫一份；小工具只讀這個，不碰 state.json。
/// 小工具是被動看到的：開關句＋今天記了沒。沒有按鈕，記一節還是得進 app 按住。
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
    /// 買了完整版沒。小工具 2026-12-23 起免費，不看這欄了；留著讀寫，舊快照沒有就是 nil
    var full: Bool? = nil
    // 下面四個是畫牠要的（docs/史萊姆-不無聊五樣-規格.md 第三節）。舊快照沒有，讀成 nil，小工具就照舊只有字。
    // 今天餵了沒看 status，第幾顆看 nodes
    /// 哪一隻：SlimeKind 的 rawValue（honey、taro…）
    var slimeKind: String? = nil
    /// 還是一顆蛋
    var slimeEgg: Bool? = nil
    /// 畫面上叫牠什麼：取過的名字，沒取是角色名
    var slimeName: String? = nil
    /// 習慣名（Habit.title）
    var title: String? = nil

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
                                       slimeKind: "taro", slimeEgg: false, slimeName: "芋圓", title: "寫一句")
}
