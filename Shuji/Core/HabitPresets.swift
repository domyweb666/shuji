import Foundation

/// 習慣的預設內容：種下去那一刻，「不順的時候、為了什麼、最會跟它搶的、先擋開、做完給自己」全部先填好，
/// 「我的習慣」那頁也不用打字，點一下從這裡的選項挑（多米 2026-12-10：「不要填字」「預設一開始就要全部設定好」）。
///
/// 照最小一步和習慣名稱裡的字猜是哪一類（寫作、閱讀、運動…），猜不到就用通用的。
/// 每一欄第一個選項是預設值。自己挑過、寫過的欄位永遠不會被蓋掉。
enum HabitPresets {
    /// 我的習慣頁裡可以挑的欄位
    enum Field: String, CaseIterable, Identifiable {
        case trigger, floor, backup, why, rival, block, reward
        var id: String { rawValue }

        /// 列上的標籤
        var label: String {
            switch self {
            case .trigger: "如果"
            case .floor: "我就"
            case .backup: "做不到的時候"
            case .why: "為了什麼"
            case .rival: "最會跟它搶的"
            case .block: "先擋開"
            case .reward: "做完給自己"
            }
        }

        /// 選單上方的一句說明
        var hint: String {
            switch self {
            case .trigger: "每天一定會做的事，做完就接著做"
            case .floor: "要很小很小。很累的那天，兩分鐘也做得完"
            case .backup: "前面那件事沒做，或那天特別亂，就改做這個"
            case .why: "卡住的時候提醒自己"
            case .rival: "那個時候最會把你拉走的事"
            case .block: "讓搶的那件事變難一點"
            case .reward: "做完之後馬上給自己的小獎勵"
            }
        }

        /// 自己寫的時候最多幾個字（同原本的輸入框）
        var limit: Int {
            switch self {
            case .trigger, .rival, .block, .reward: 30
            case .floor: 40
            case .backup, .why: 60
            }
        }

        /// 種下去時會自動填的欄位（如果和我就是規劃時一定會有的）
        static let filledAtPlant: [Field] = [.backup, .why, .rival, .block, .reward]
    }

    /// 一類習慣的選項表。每一欄第一個是預設
    struct Kind {
        var keywords: [String]
        var trigger: [String]
        var floor: [String]
        var backup: [String]
        var why: [String]
        var rival: [String]
        var block: [String]
        var reward: [String]

        func options(_ f: Field) -> [String] {
            switch f {
            case .trigger: trigger
            case .floor: floor
            case .backup: backup
            case .why: why
            case .rival: rival
            case .block: block
            case .reward: reward
            }
        }
    }

    static let writing = Kind(
        keywords: ["寫", "稿", "日記", "筆記", "文章", "記錄"],
        trigger: ["坐到書桌前", "咖啡端上桌", "起床喝完第一杯水", "午餐吃完", "上床前"],
        floor: ["打開檔案寫一句", "在筆記本寫一行", "寫下今天的一個念頭"],
        backup: ["在手機備忘錄寫一句", "在捷運上用手機寫三行", "睡前躺著口述一句錄下來"],
        why: ["讓想法有地方落腳", "把腦袋裡的東西清出來", "慢慢累積成自己的作品", "練習把話說清楚"],
        rival: ["滑手機看訊息", "先回工作信", "整理桌面", "看影片"],
        block: ["手機放另一個房間", "前一晚把檔案打開放著", "關掉通知", "筆記本攤在桌上"],
        reward: ["泡一杯喜歡的茶", "伸個懶腰", "聽一首喜歡的歌", "看一眼窗外"]
    )

    static let reading = Kind(
        keywords: ["讀", "書", "頁", "閱讀"],
        trigger: ["上床前", "咖啡端上桌", "坐上捷運", "午餐吃完", "刷完牙"],
        floor: ["讀一頁書", "翻開書讀一段", "讀完一個小節"],
        backup: ["用手機讀一頁電子書", "讀一段書摘", "睡前聽五分鐘有聲書"],
        why: ["每天多懂一點點", "讓腦袋安靜下來", "把想讀的書真的讀完", "睡前不滑手機"],
        rival: ["滑手機", "看影片", "回訊息", "追劇"],
        block: ["書放在枕頭邊", "手機放客廳充電", "包包裡隨時放一本", "前一晚夾好書籤"],
        reward: ["喝一口熱的", "在書上畫一句喜歡的", "伸個懶腰", "跟人說一句今天讀到的"]
    )

    static let exercise = Kind(
        keywords: ["跑", "走", "伸展", "球鞋", "健身", "瑜伽", "伏地挺身", "運動", "深蹲", "騎", "游", "操", "重訓"],
        trigger: ["起床喝完第一杯水", "下班進家門", "換好衣服", "午餐吃完", "刷完牙"],
        floor: ["換上球鞋出門", "做一下伸展", "做五個深蹲", "鋪好瑜伽墊躺上去"],
        backup: ["在家原地做一分鐘", "爬一次樓梯", "下雨就在客廳伸展", "睡前做三個深呼吸伸展"],
        why: ["身體輕一點", "有力氣陪重要的人", "睡得比較好", "讓心情好起來"],
        rival: ["躺沙發", "滑手機", "說服自己明天再做", "加班"],
        block: ["前一晚把運動服擺床邊", "球鞋放門口", "手機放遠一點", "跟朋友約好時間"],
        reward: ["洗個熱水澡", "喝一杯冰涼的飲料", "聽一首喜歡的歌", "看一眼長大一點的牠"]
    )

    static let mind = Kind(
        keywords: ["蒲團", "墊子", "冥想", "靜坐", "呼吸", "正念", "禪"],
        trigger: ["起床喝完第一杯水", "刷完牙", "上床前", "午餐吃完", "下班進家門"],
        floor: ["坐到墊子上按計時器", "閉眼呼吸三次", "安靜坐一分鐘"],
        backup: ["在床邊坐著呼吸三次", "捷運上閉眼數十次呼吸", "洗澡時專心感覺水一分鐘"],
        why: ["讓心靜下來", "不被情緒推著走", "睡得比較好", "每天留一點時間給自己"],
        rival: ["滑手機", "急著出門", "想著待會要做的事", "回訊息"],
        block: ["墊子放在看得到的地方", "手機開勿擾", "前一晚設好計時器", "早起五分鐘"],
        reward: ["喝一杯溫水", "伸個懶腰", "看一眼窗外", "對自己說一聲好"]
    )

    static let learning = Kind(
        keywords: ["單字", "英文", "日文", "韓文", "語", "背", "練習", "學", "課", "琴", "吉他", "畫", "程式"],
        trigger: ["咖啡端上桌", "坐上捷運", "午餐吃完", "下班進家門", "上床前"],
        floor: ["打開 app 背一個單字", "練一分鐘", "看一小段課程"],
        backup: ["在手機上複習一個", "通勤時聽一段", "睡前看一眼昨天學的"],
        why: ["慢慢學會一件想會的事", "出國時聽得懂", "工作上用得到", "讓自己有成就感"],
        rival: ["滑手機", "看影片", "覺得太累", "回訊息"],
        block: ["app 放在主畫面第一格", "東西擺在一伸手就拿得到的地方", "關掉通知", "前一晚決定好要練哪個"],
        reward: ["泡一杯喜歡的茶", "吃一顆喜歡的零食", "聽一首喜歡的歌", "伸個懶腰"]
    )

    static let tidy = Kind(
        keywords: ["整理", "收", "掃", "洗碗", "家事", "丟"],
        trigger: ["下班進家門", "晚餐吃完", "刷完牙", "起床喝完第一杯水", "上床前"],
        floor: ["收好一樣東西", "擦一下桌面", "丟掉一樣不要的"],
        backup: ["只把桌上一樣東西放回去", "丟一張不要的紙", "出門前把鞋擺好"],
        why: ["家裡住起來舒服", "找東西不用翻半天", "心裡比較清爽", "不用週末一次大掃除"],
        rival: ["躺沙發", "滑手機", "說服自己明天再收", "看影片"],
        block: ["垃圾袋放在看得到的地方", "收納盒擺在桌邊", "手機放遠一點", "設一首歌的時間"],
        reward: ["坐下來喝一杯", "看一眼變乾淨的地方", "聽一首喜歡的歌", "伸個懶腰"]
    )

    static let water = Kind(
        keywords: ["喝水", "水", "維他命", "吃藥", "保養", "刷牙", "牙線", "早睡", "睡"],
        trigger: ["起床", "刷完牙", "坐到書桌前", "午餐吃完", "上床前"],
        floor: ["喝一杯水", "把東西拿出來放手上", "做完這一個動作"],
        backup: ["出門時順手帶著", "想到就先做一點", "睡前補上一次"],
        why: ["照顧自己的身體", "精神好一點", "不用靠意志力記", "讓早上比較順"],
        rival: ["忘記", "急著出門", "滑手機", "太累了"],
        block: ["東西放在一定會看到的地方", "前一晚擺好", "放在牙刷旁邊", "手機鎖定畫面寫一句提醒"],
        reward: ["伸個懶腰", "深呼吸一下", "聽一首喜歡的歌", "對自己說一聲好"]
    )

    /// 猜不到是哪一類的時候
    static let general = Kind(
        keywords: [],
        trigger: Phrases.triggerExamples,
        floor: Phrases.floorExamples,
        backup: ["只做一半就好", "換個地方做一下就好", "睡前補上一下", "用手機做一個簡單版"],
        why: ["慢慢變成想成為的人", "讓每天多一點自己的時間", "不再一直跟自己說明天", "讓自己有成就感"],
        rival: ["滑手機看訊息", "躺沙發", "說服自己明天再做", "回工作訊息"],
        block: ["手機放另一個房間", "前一晚把要用的東西擺好", "關掉通知", "東西放在一定會看到的地方"],
        reward: ["泡一杯喜歡的茶", "伸個懶腰", "聽一首喜歡的歌", "吃一顆喜歡的零食"]
    )

    static let kinds: [Kind] = [writing, reading, exercise, mind, learning, tidy, water]

    /// 照名稱和最小一步猜類別：關鍵字先看名稱，再看最小一步
    static func kind(name: String, floor: String) -> Kind {
        for text in [name, floor] where !text.isEmpty {
            if let k = kinds.first(where: { k in k.keywords.contains { text.contains($0) } }) { return k }
        }
        return general
    }

    static func kind(for h: Habit) -> Kind { kind(name: h.name, floor: h.floor) }

    /// 這一欄可以挑的選項：這一類的、加上通用的補到至少五個，不重複。現在的值不在裡面就放第一個
    static func options(_ f: Field, for h: Habit) -> [String] {
        var list: [String] = []
        let current = h.presetValue(f)
        if !current.isEmpty { list.append(current) }
        for s in kind(for: h).options(f) + general.options(f) where !list.contains(s) {
            list.append(s)
            if list.count >= 6 { break }
        }
        return list
    }

    /// 這一欄的預設值
    static func defaultValue(_ f: Field, for h: Habit) -> String {
        kind(for: h).options(f).first ?? general.options(f).first ?? ""
    }

    /// 把空著的欄位補上預設（只補空的，有內容的不動）。補了的欄位記進 presets，
    /// 讓「還沒自己想過不順的時候」那幾個提醒照樣會出現
    static func fillEmpty(_ h: inout Habit) {
        for f in Field.filledAtPlant where h.presetValue(f).isEmpty {
            h.setPresetValue(f, defaultValue(f, for: h))
            if !h.presets.contains(f.rawValue) { h.presets.append(f.rawValue) }
        }
    }
}

extension Habit {
    func presetValue(_ f: HabitPresets.Field) -> String {
        switch f {
        case .trigger: trigger
        case .floor: floor
        case .backup: backup
        case .why: why
        case .rival: rival
        case .block: block
        case .reward: reward
        }
    }

    mutating func setPresetValue(_ f: HabitPresets.Field, _ v: String) {
        switch f {
        case .trigger: trigger = v
        case .floor: floor = v
        case .backup: backup = v
        case .why: why = v
        case .rival: rival = v
        case .block: block = v
        case .reward: reward = v
        }
    }

    /// 這一欄是自己挑過、寫過的（不是 app 預設補上的，也不是空的）
    func isOwn(_ f: HabitPresets.Field) -> Bool {
        !presetValue(f).isEmpty && !presets.contains(f.rawValue)
    }
}
