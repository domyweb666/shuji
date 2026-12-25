import Foundation

// 習慣範本包（docs/完整版買斷-規格.md 第 9 項）：取代原本的 AI 規劃。
// 六類，每一類排 8 個，一共 48 個，已經寫滿。其中 38 個是草稿，多米還在看（docs/完整版-文字草稿.md 第一節）。
//
// 怎麼改或換：在最下面 HabitTemplates.all 的表裡，照類別改那一列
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

    /// 全部的範本，6 類 × 8 個 = 48 個。每一類前 2 個免費。
    /// 多米看過的是原本 10 個樣張（運動、睡眠、吃、讀與學的 1、2，整理 1、心情 1）；
    /// 其餘 38 個是 2026-12-25 補的草稿，等他逐字看（docs/完整版-文字草稿.md 第一節）
    static let all: [HabitTemplate] = [
        row(.exercise, 1, "每天動一下", "換上球鞋出門", "下班進家門", "在客廳做五個深蹲"),
        row(.exercise, 2, "伸展一下", "站起來伸一個懶腰", "午餐吃完", "坐在椅子上轉轉脖子"),
        row(.exercise, 3, "每天散步", "走到巷口再走回來", "洗完晚餐的碗", "在家裡來回走三趟"),
        row(.exercise, 4, "多走樓梯", "走一層樓梯", "走進公司大樓", "回家時提早一層出電梯"),
        row(.exercise, 5, "做伏地挺身", "做一下伏地挺身", "洗澡前", "扶著牆壁做兩下"),
        row(.exercise, 6, "早上做體操", "雙手往上舉五下", "起床上完廁所", "坐在床邊轉轉手腕"),
        row(.exercise, 7, "慢跑", "原地跑三十秒", "下班換好衣服", "原地踏步三十下"),
        row(.exercise, 8, "練單腳站", "單腳站十秒", "開始刷牙", "等電梯的時候站十秒"),

        row(.sleep, 1, "早點睡", "把手機拿去客廳充電", "刷完牙", "手機螢幕朝下，放到手碰不到的地方"),
        row(.sleep, 2, "早上起得來", "下床拉開窗簾", "按掉鬧鐘", "躺著把床頭燈打開"),
        row(.sleep, 3, "睡前把燈調暗", "把大燈換成小燈", "洗完澡", "把手機亮度調到最暗"),
        row(.sleep, 4, "睡前伸展", "躺著伸一次懶腰", "躺上床", "坐在床邊轉轉肩膀"),
        row(.sleep, 5, "早上曬太陽", "走到窗邊站一分鐘", "早餐吃完", "出門時抬頭看一下天空"),
        row(.sleep, 6, "睡前寫下明天的事", "寫一件明天要做的事", "關掉電腦", "在手機記事本打一行"),
        row(.sleep, 7, "睡前聽音樂", "播一首慢歌", "換上睡衣", "閉上眼睛聽窗外的聲音一分鐘"),
        row(.sleep, 8, "午休一下", "閉上眼睛一分鐘", "午餐吃完", "下午趴在桌上休息一分鐘"),

        row(.food, 1, "多喝水", "喝一杯水", "坐到書桌前", "出門前把水壺裝滿"),
        row(.food, 2, "每天吃水果", "吃一口水果", "晚餐吃完", "在超商買一根香蕉"),
        row(.food, 3, "吃早餐", "吃一口早餐", "換好衣服", "在公司樓下買一個飯糰"),
        row(.food, 4, "多吃青菜", "夾一口青菜", "午餐端上桌", "晚餐多點一份燙青菜"),
        row(.food, 5, "吃飯慢慢吃", "第一口嚼十下", "拿起筷子", "吃到一半放下筷子喝口湯"),
        row(.food, 6, "在家煮飯", "把米洗好放進電鍋", "下班進家門", "煮一顆水煮蛋"),
        row(.food, 7, "吃飯時放下手機", "把手機螢幕朝下放桌邊", "晚餐坐下來", "先吃三口再拿手機"),
        row(.food, 8, "每天吃一顆蛋", "吃一口蛋", "早餐端上桌", "在超商買一顆茶葉蛋"),

        row(.learn, 1, "看點書", "讀一頁書", "躺上床", "用手機讀一頁電子書"),
        row(.learn, 2, "背英文單字", "背一個單字", "坐上捷運", "睡前看一眼昨天背的那個"),
        row(.learn, 3, "練英文聽力", "聽一分鐘英文", "開始洗碗", "通勤時聽一分鐘"),
        row(.learn, 4, "練寫字", "寫一行字", "坐到書桌前", "在便條紙上寫三個字"),
        row(.learn, 5, "練樂器", "拿起樂器彈一個音", "晚餐吃完", "聽一遍正在練的那首歌"),
        row(.learn, 6, "聽有聲書", "聽兩分鐘有聲書", "出門戴上耳機", "睡前躺著聽兩分鐘"),
        row(.learn, 7, "寫讀書筆記", "抄一句喜歡的話", "闔上書本", "用手機拍下那一頁"),
        row(.learn, 8, "每天寫一點東西", "寫一句話", "早餐吃完", "用手機傳一句話給自己"),

        row(.tidy, 1, "桌子收乾淨", "把一樣東西放回原位", "闔上筆電", "丟掉桌上一張廢紙"),
        row(.tidy, 2, "起床摺棉被", "把棉被拉平", "下床站好", "出門前把枕頭擺正"),
        row(.tidy, 3, "吃完就洗碗", "洗一個碗", "晚餐吃完", "把碗泡在水裡"),
        row(.tidy, 4, "丟掉用不到的東西", "丟一樣東西", "倒垃圾之前", "把想丟的先放進紙袋"),
        row(.tidy, 5, "衣服收好", "把一件衣服掛起來", "洗完澡", "把衣服集中到一張椅子上"),
        row(.tidy, 6, "地板掃乾淨", "掃一個角落", "早餐吃完", "撿起地上一樣東西"),
        row(.tidy, 7, "包包清一清", "拿出一張發票", "回家放下包包", "把零錢倒進存錢筒"),
        row(.tidy, 8, "整理手機相片", "刪一張照片", "等公車的時候", "睡前刪一張截圖"),

        row(.mood, 1, "每天靜一下", "閉上眼睛呼吸三次", "咖啡端上桌", "洗手的時候慢慢呼吸三次"),
        row(.mood, 2, "寫下今天的好事", "寫一件今天的好事", "上床前", "躺著在心裡想一件好事"),
        row(.mood, 3, "寫日記", "寫下今天的日期和一句話", "洗完澡", "用手機錄十秒說今天的事"),
        row(.mood, 4, "出門透透氣", "走到門口站一分鐘", "午餐吃完", "打開窗戶吸三口氣"),
        row(.mood, 5, "跟家人朋友說說話", "傳一句話給一個人", "下班坐上車", "回一則還沒回的訊息"),
        row(.mood, 6, "謝謝一個人", "對一個人說謝謝", "買東西結帳", "傳一個謝謝的貼圖"),
        row(.mood, 7, "照顧盆栽", "看一眼盆栽的葉子", "拉開窗簾", "摸一下葉子"),
        row(.mood, 8, "放空一下", "看窗外一分鐘", "下午倒水的時候", "閉上眼睛數到十"),
    ]
}

/// 表裡的一列：類別、這一類的第幾個、name、floor、trigger、backup
private func row(_ category: TemplateCategory, _ number: Int, _ name: String, _ floor: String,
                 _ trigger: String, _ backup: String) -> HabitTemplate {
    HabitTemplate(id: "\(category.rawValue)-\(number)", category: category,
                  name: name, floor: floor, trigger: trigger, backup: backup)
}
