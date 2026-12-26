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
        // 完整版的小工具（docs/完整版買斷-規格.md 第 1、2 項）：鎖卡、按鈕、中尺寸一隻一列右邊的字
        case widgetLocked = "G-14"
        case widgetLockedHint = "G-15"
        case widgetLog = "G-16"
        case widgetLogShort = "G-17"
        case widgetLogSpoken = "G-18"
        case widgetRowLetGo = "G-19"
        case widgetRowDug = "G-20"
    }

    static let table: [ID: String] = [
        .todaySub: "{date} · 做了 {n} 天",
        .todaySubFirst: "{date}",
        .widgetDone: "今天做了 · 已做 {n} 天",
        .widgetNone: "今天還沒做 · 已做 {n} 天",
        .widgetNoneFirst: "今天還沒做",
        .widgetLeave: "今天跳過",
        .widgetLetGo: "放手測試中，不用記",
        .widgetDug: "畢業了，養下一個",
        .widgetEmpty: "還沒開始養",
        .siriDone: "記好了。{floor}，做了 {n} 天。",
        .siriReturn: "回來了。{floor}，做了 {n} 天。",
        .widgetWaiting: "{name}在等你",
        .widgetFed: "{name}吃飽了",
        .widgetNth: "做了 {n} 天",
        .widgetEgg: "還沒孵出來",
        .widgetLocked: "小工具在完整版裡",
        .widgetLockedHint: "點一下看完整版",
        .widgetLog: "今天做了",
        .widgetLogShort: "做了",
        .widgetLogSpoken: "記{title}今天做了",
        .widgetRowLetGo: "不用記",
        .widgetRowDug: "畢業了",
    ]

    static func t(_ id: ID, _ args: [String: String] = [:]) -> String {
        var s = table[id] ?? ""
        for (k, v) in args { s = s.replacingOccurrences(of: "{\(k)}", with: v) }
        return s
    }

    /// G-1 今天頁副標：一天都還沒做時不寫「做了 0 天」
    static func todaySub(date: String, nodes: Int) -> String {
        nodes > 0 ? t(.todaySub, ["date": date, "n": "\(nodes)"]) : t(.todaySubFirst, ["date": date])
    }

    /// G-3 小工具還沒記：一天都沒有時不寫數字
    static func widgetNone(nodes: Int) -> String {
        nodes > 0 ? t(.widgetNone, ["n": "\(nodes)"]) : t(.widgetNoneFirst)
    }

    /// 中尺寸一隻一列時，右邊不放按鈕的那幾種寫什麼：做了「做了 N 天」、跳過「今天跳過」、放手中「不用記」、畢業了「畢業了」。
    /// 還沒做放的是按鈕，回空字串。不寫連續幾天
    static func widgetRow(status: WidgetSnapshot.Status, nodes: Int) -> String {
        switch status {
        case .done: return t(.widgetNth, ["n": "\(nodes)"])
        case .leave: return t(.widgetLeave)
        case .letgo: return t(.widgetRowLetGo)
        case .dug: return t(.widgetRowDug)
        case .none, .empty: return ""
        }
    }

    /// 小工具上牠下面那兩行，還有牠是不是閉著眼。
    struct WidgetLines: Equatable {
        var top: String
        var bottom: String
        var asleep: Bool
        /// 讀屏整個念成一句：「阿圓在等你，讀一頁書」
        var spoken: String { bottom.isEmpty ? top : "\(top)，\(bottom)" }
    }

    /// 還沒做「（名字）在等你」＋習慣名；做了「（名字）吃飽了」＋「做了 N 天」；蛋「還沒孵出來」＋習慣名；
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
