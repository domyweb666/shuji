import Foundation

/// 小工具上按「做了」的一筆（docs/完整版買斷-規格.md 第 1 項）。
/// 小工具讀不到 app 的存檔（state.json 在 app 自己的容器），所以按了先寫進 App Group 的 widget-pending.json；
/// app 回前景（或被 Siri 叫起來）時讀走、記進存檔（Store.takeWidgetPending，在 Shuji/App/WidgetBridge.swift）。
/// 還沒被讀走的這段時間，小工具自己把這幾筆疊在快照上畫（WidgetSnapshot.resolved）。
/// 只有小工具寫、只有 app 刪。
struct WidgetPending: Codable, Equatable {
    /// Habit.id
    var habit: String
    /// 按的那一天（YYYY-MM-DD，凌晨四點換日）
    var day: String
    /// 按下去的時間
    var at: Date

    static let fileName = "widget-pending.json"

    static func url() -> URL? {
        #if os(Linux)
        return nil // 只有在 Linux 上跑核心測試時才走這裡
        #else
        return FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: WidgetSnapshot.groupID)?
            .appendingPathComponent(fileName)
        #endif
    }

    // MARK: 純函式

    /// 加一筆。同一隻同一天已經有了就不加（重複按只算一次）
    static func adding(_ list: [WidgetPending], habit: String, day: DayKey, at: Date) -> [WidgetPending] {
        guard !habit.isEmpty, !list.contains(where: { $0.habit == habit && $0.day == day.string }) else { return list }
        return list + [WidgetPending(habit: habit, day: day.string, at: at)]
    }

    /// 拿掉 app 讀走的那幾筆（看哪一隻、哪一天）；這中間小工具新加的留著
    static func removing(_ list: [WidgetPending], taken: [WidgetPending]) -> [WidgetPending] {
        list.filter { e in !taken.contains(where: { $0.habit == e.habit && $0.day == e.day }) }
    }

    // MARK: 讀寫

    static func read(from url: URL? = WidgetPending.url()) -> [WidgetPending] {
        guard let url, let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([WidgetPending].self, from: data)) ?? []
    }

    @discardableResult
    static func write(_ list: [WidgetPending], to url: URL? = WidgetPending.url()) -> Bool {
        guard let url, let data = try? JSONEncoder().encode(list) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }

    /// 小工具按鈕叫這個。回傳有沒有真的多一筆
    @discardableResult
    static func add(habit: String, day: DayKey, at: Date = Date(), url: URL? = WidgetPending.url()) -> Bool {
        let old: [WidgetPending] = read(from: url)
        let new: [WidgetPending] = adding(old, habit: habit, day: day, at: at)
        guard new.count != old.count else { return false }
        return write(new, to: url)
    }

    /// app 讀走之後叫這個
    static func remove(_ taken: [WidgetPending], url: URL? = WidgetPending.url()) {
        guard !taken.isEmpty else { return }
        write(removing(read(from: url), taken: taken), to: url)
    }
}

// MARK: - 鎖卡、按鈕、疊上還沒讀走的

extension WidgetSnapshot {
    /// 沒買完整版：所有尺寸都換成「小工具在完整版裡」那張卡。舊快照沒有 full 也算沒買
    var locked: Bool { full != true }

    /// 連快照都沒有（裝了還沒打開過 app）也是鎖卡
    static func locked(_ snap: WidgetSnapshot?) -> Bool { snap?.locked ?? true }

    /// 上面那幾欄（現在顯示的那一隻）包成一隻。要先 resolved(today:) 過，status 才是今天的
    var focus: Pet {
        Pet(id: habit ?? "", title: title ?? floor, trigger: trigger, floor: floor, nodes: nodes, status: status,
            slimeKind: slimeKind, slimeEgg: slimeEgg, slimeName: slimeName)
    }

    /// 小工具真正拿來畫的樣子：
    /// 1. 快照寫的那天過了（換日），做了、跳過都變回還沒做；
    /// 2. 小工具上按了、app 還沒讀走的那幾筆疊上去：今天按的變成做了，天數照筆數加（同一天只加一次）；
    /// 3. 上面那幾欄換成「今天還沒做的第一隻」，都做了就維持原本那一隻。
    func resolved(today: DayKey, pending: [WidgetPending] = []) -> WidgetSnapshot {
        var out: WidgetSnapshot = self
        out.status = display(today: today)
        out.day = today.string
        guard let list = pets, !list.isEmpty else { return out }
        let stale: Bool = day != today.string
        var shown: [Pet] = []
        for pet in list {
            var p: Pet = pet
            if stale && (p.status == .done || p.status == .leave) { p.status = .none }
            // 放手中、剛畢業的不能從小工具記，按鈕也不會出現
            if pet.status == .none || pet.status == .done || pet.status == .leave {
                var days = Set<String>()
                for e in pending where e.habit == pet.id {
                    // 快照那天本來就做了或跳過：那一筆 app 已經有了，不重複算
                    if e.day == day && pet.status != .none { continue }
                    guard let d = DayKey(e.day), d <= today else { continue }
                    days.insert(e.day)
                }
                p.nodes += days.count
                if p.status == .none && days.contains(today.string) {
                    p.status = .done
                    // 做了第一天就孵出來
                    if p.slimeEgg == true { p.slimeEgg = false }
                }
            }
            shown.append(p)
        }
        out.pets = shown
        let pick: Pet? = shown.first(where: { $0.status == .none })
            ?? shown.first(where: { $0.id == habit })
            ?? shown.first
        guard let f = pick else { return out }
        out.habit = f.id
        out.title = f.title
        out.trigger = f.trigger
        out.floor = f.floor
        out.nodes = f.nodes
        out.status = f.status
        out.slimeKind = f.slimeKind
        out.slimeEgg = f.slimeEgg
        out.slimeName = f.slimeName
        return out
    }
}

extension WidgetSnapshot.Pet {
    /// 這一隻現在放不放「做了」按鈕：今天還沒做、知道是哪個習慣。跳過、放手中、畢業了都不放
    var canLog: Bool { status == .none && !id.isEmpty }
}

// MARK: - 點鎖卡開付費頁

/// 小工具點了要 app 做什麼。格式：shuji://paywall?from=widget（from 是 FullFeature 的 rawValue）
enum WidgetLink {
    static let scheme = "shuji"
    static let paywallHost = "paywall"

    /// 鎖卡的連結
    static let paywall: URL? = URL(string: "\(scheme)://\(paywallHost)?from=widget")

    /// 這個網址是要開付費頁的話，回 from 那一段（沒寫回 "widget"）；不是我們的回 nil
    static func paywallFrom(_ url: URL) -> String? {
        guard url.scheme == scheme, url.host == paywallHost else { return nil }
        let items: [URLQueryItem] = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let from: String? = items.first(where: { $0.name == "from" })?.value
        return (from ?? "").isEmpty ? "widget" : from
    }
}
