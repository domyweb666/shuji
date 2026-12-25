import Foundation

// 習慣範本包（docs/完整版買斷-規格.md 第 9 項）：取代原本的 AI 規劃。
// 六類，每一類排 8 個，一共 48 個。現在先放多米還在看的 10 個樣張（docs/完整版-文字草稿.md 第一節）。
//
// 怎麼補到 48 個：在最下面 HabitTemplates.all 的表裡，照類別往下加一列
//     row(.exercise, 3, "習慣那一句", "最小的一步", "在什麼時候做", "不順的時候"),
// 第二格是這一類裡的第幾個（1 到 8），同一類照數字排。每一類的前 2 個免費，其餘要完整版。
// 字數上限跟設定頁那幾格一樣：name 60、floor 40、trigger 30、backup 60；
// 最小的一步不能是「不做某件事」。寫完跑 HabitTemplateTests，超過字數、編號重複都會擋下來。

/// 範本的六類。順序就是畫面上的順序
enum TemplateCategory: String, CaseIterable, Identifiable, Hashable {
    case exercise, sleep, food, learn, tidy, mood

    var id: String { rawValue }

    /// 畫面上的字
    var title: String {
        switch self {
        case .exercise: return "運動"
        case .sleep: return "睡眠"
        case .food: return "吃"
        case .learn: return "讀與學"
        case .tidy: return "整理"
        case .mood: return "心情"
        }
    }
}

/// 一個範本就是填好的一整份。欄位對到 Habit 的 name／floor／trigger／backup
struct HabitTemplate: Identifiable, Equatable, Hashable {
    /// 類別加編號，例：exercise-1
    var id: String
    var category: TemplateCategory
    /// 習慣那一句（Habit.name）
    var name: String
    /// 最小的一步（Habit.floor）
    var floor: String
    /// 在什麼時候做（Habit.trigger）
    var trigger: String
    /// 不順的時候（Habit.backup）
    var backup: String

    /// 選項上的字，例：「看點書：讀一頁書」
    var optionTitle: String { "\(name)：\(floor)" }
}

enum HabitTemplates {
    /// 免費的人每一類可以用前幾個
    static let freePerCategory = 2
    /// 每一類排幾個（寫滿是 6 × 8 = 48）
    static let perCategory = 8

    static let nameLimit = 60
    static let floorLimit = 40
    static let triggerLimit = 30
    static let backupLimit = 60

    /// 這一類的範本，照表裡的順序
    static func list(_ category: TemplateCategory, in all: [HabitTemplate] = HabitTemplates.all) -> [HabitTemplate] {
        all.filter { $0.category == category }
    }

    /// 免費就能用：這一類的前 2 個
    static func isFree(_ template: HabitTemplate, in all: [HabitTemplate] = HabitTemplates.all) -> Bool {
        let mine: [HabitTemplate] = list(template.category, in: all)
        guard let i = mine.firstIndex(where: { $0.id == template.id }) else { return false }
        return i < freePerCategory
    }

    /// 這個範本現在能不能直接用。full 是買了完整版沒（Purchases.shared.can(.templates)）
    static func isLocked(_ template: HabitTemplate, full: Bool, in all: [HabitTemplate] = HabitTemplates.all) -> Bool {
        !full && !isFree(template, in: all)
    }

    /// 表有沒有寫錯：編號重複、空的格子、超過字數、最小一步是否定句、一類超過 8 個。沒問題是空的（測試用）
    static func problems(in all: [HabitTemplate] = HabitTemplates.all) -> [String] {
        var found: [String] = []
        var seen: Set<String> = []
        for t in all {
            if seen.contains(t.id) { found.append("\(t.id) 編號重複") }
            seen.insert(t.id)
            if t.name.isEmpty || t.floor.isEmpty || t.trigger.isEmpty || t.backup.isEmpty { found.append("\(t.id) 有空的格子") }
            if t.name.count > nameLimit { found.append("\(t.id) name 超過 \(nameLimit) 字") }
            if t.floor.count > floorLimit { found.append("\(t.id) floor 超過 \(floorLimit) 字") }
            if t.trigger.count > triggerLimit { found.append("\(t.id) trigger 超過 \(triggerLimit) 字") }
            if t.backup.count > backupLimit { found.append("\(t.id) backup 超過 \(backupLimit) 字") }
            if Wording.isNegative(t.floor) { found.append("\(t.id) 最小的一步是「不做某件事」") }
            if Wording.isFood(t.name + t.floor) { found.append("\(t.id) 寫到飲食體重的字，會跳「可能不適合」") }
        }
        for c in TemplateCategory.allCases where list(c, in: all).count > perCategory {
            found.append("\(c.title) 超過 \(perCategory) 個")
        }
        return found
    }

    // MARK: 表

    /// 全部的範本。現在是 10 個樣張，多米點頭之後照檔頭的寫法補到 48 個
    static let all: [HabitTemplate] = [
        row(.exercise, 1, "每天動一下", "換上球鞋出門", "下班進家門", "在客廳做五個深蹲"),
        row(.exercise, 2, "伸展一下", "站起來伸一個懶腰", "午餐吃完", "坐在椅子上轉轉脖子"),

        row(.sleep, 1, "早點睡", "把手機拿去客廳充電", "刷完牙", "手機螢幕朝下，放到手碰不到的地方"),
        row(.sleep, 2, "早上起得來", "下床拉開窗簾", "按掉鬧鐘", "躺著把床頭燈打開"),

        row(.food, 1, "多喝水", "喝一杯水", "坐到書桌前", "出門前把水壺裝滿"),
        row(.food, 2, "每天吃水果", "吃一口水果", "晚餐吃完", "在超商買一根香蕉"),

        row(.learn, 1, "看點書", "讀一頁書", "躺上床", "用手機讀一頁電子書"),
        row(.learn, 2, "背英文單字", "背一個單字", "坐上捷運", "睡前看一眼昨天背的那個"),

        row(.tidy, 1, "桌子收乾淨", "把一樣東西放回原位", "闔上筆電", "丟掉桌上一張廢紙"),

        row(.mood, 1, "每天靜一下", "閉上眼睛呼吸三次", "咖啡端上桌", "洗手的時候慢慢呼吸三次"),
    ]
}

/// 表裡的一列：類別、這一類的第幾個、name、floor、trigger、backup
private func row(_ category: TemplateCategory, _ number: Int, _ name: String, _ floor: String,
                 _ trigger: String, _ backup: String) -> HabitTemplate {
    HabitTemplate(id: "\(category.rawValue)-\(number)", category: category,
                  name: name, floor: floor, trigger: trigger, backup: backup)
}
