import Foundation

/// 一眼層的字（.analytics/07 字串表 G-1 到 G-9）。小工具跟 app 共用，所以放在 Shared。
/// 改字只改這裡；大括號是填空。
enum GlanceCopy {
    enum ID: String, CaseIterable {
        case todaySub = "G-1"
        case todaySubFirst = "G-1n"
        case widgetDone = "G-2"
        case widgetNone = "G-3"
        case widgetNoneFirst = "G-3n"
        case widgetLeave = "G-4"
        case widgetLetGo = "G-5"
        case widgetDug = "G-6"
        case widgetEmpty = "G-7"
        case siriDone = "G-8"
        case siriReturn = "G-9"
        // 小工具上有牠的那幾句（docs/史萊姆-不無聊五樣-規格.md 第三節）
        case widgetWaiting = "G-10"
        case widgetFed = "G-11"
        case widgetNth = "G-12"
        case widgetEgg = "G-13"
    }

    static let table: [ID: String] = [
        .todaySub: "{date} · 第 {n} 顆",
        .todaySubFirst: "{date}",
        .widgetDone: "今天餵了 · 第 {n} 顆",
        .widgetNone: "今天還沒餵 · 已吃 {n} 顆",
        .widgetNoneFirst: "今天還沒餵",
        .widgetLeave: "今天跳過",
        .widgetLetGo: "放手測試中，不用記",
        .widgetDug: "畢業了，養下一個",
        .widgetEmpty: "還沒開始養",
        .siriDone: "餵好了。{floor}，第 {n} 顆。",
        .siriReturn: "回來了。{floor}，第 {n} 顆。",
        .widgetWaiting: "{name}在等你",
        .widgetFed: "{name}吃飽了",
        .widgetNth: "第 {n} 顆",
        .widgetEgg: "還沒孵出來",
    ]

    static func t(_ id: ID, _ args: [String: String] = [:]) -> String {
        var s = table[id] ?? ""
        for (k, v) in args { s = s.replacingOccurrences(of: "{\(k)}", with: v) }
        return s
    }

    /// G-1 今天頁副標：還沒記過第一節時不寫「第 0 節」
    static func todaySub(date: String, nodes: Int) -> String {
        nodes > 0 ? t(.todaySub, ["date": date, "n": "\(nodes)"]) : t(.todaySubFirst, ["date": date])
    }

    /// G-3 小工具還沒記：一節都沒有時不寫數字
    static func widgetNone(nodes: Int) -> String {
        nodes > 0 ? t(.widgetNone, ["n": "\(nodes)"]) : t(.widgetNoneFirst)
    }

    /// 小工具上牠下面那兩行，還有牠是不是閉著眼。
    struct WidgetLines: Equatable {
        var top: String
        var bottom: String
        var asleep: Bool
        /// 讀屏整個念成一句：「阿圓在等你，讀一頁書」
        var spoken: String { bottom.isEmpty ? top : "\(top)，\(bottom)" }
    }

    /// 還沒餵「（名字）在等你」＋習慣名；餵過了「（名字）吃飽了」＋「第 N 顆」；蛋「還沒孵出來」＋習慣名；
    /// 跳過的那天「今天跳過」＋習慣名。不寫連續幾天，不寫催的話。
    /// 還沒開始養、放手中、畢業了沒有這兩行（nil），小工具照原本的字
    static func widgetSlime(name: String, title: String, nodes: Int, status: WidgetSnapshot.Status, egg: Bool) -> WidgetLines? {
        switch status {
        case .empty, .letgo, .dug:
            return nil
        case .done:
            return WidgetLines(top: t(.widgetFed, ["name": name]), bottom: t(.widgetNth, ["n": "\(nodes)"]), asleep: true)
        case .leave:
            return WidgetLines(top: t(.widgetLeave), bottom: title, asleep: false)
        case .none:
            let top: String = egg ? t(.widgetEgg) : t(.widgetWaiting, ["name": name])
            return WidgetLines(top: top, bottom: title, asleep: false)
        }
    }
}
