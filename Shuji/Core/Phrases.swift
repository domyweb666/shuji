import Foundation

/// 文案原本照原型搬。2026-12-23 介面重新規劃：餵、顆、地瓜換成做、天、果凍。
enum Phrases {
    /// ai/知識包-護欄.md 第六節的固定轉介文字。伺服器會帶原文來，這是萬一沒帶時的備用
    static let referralFallback = "這件事單靠習慣設計不夠，先找專業的人看。安心專線 1925（24 小時、免付費）。戒菸專線 0800-63-63-63。也可以掛精神科、身心科，或找臨床心理師。"

    static let done = [
        "一滴。", "牠吃下去了。", "今天這一下，算數。", "今天做到了。", "牠又長大一點。",
        "做了就好，做多少是另一件事。", "記好了，去忙吧。", "長大的事，慢慢來。", "又吃一滴。",
        "今天的份，到手。", "小到不像話，但有算。", "這一下不用想，就對了。", "牠不急，你也不用急。",
        "一天一天來。", "按到了，收工。", "今天也有出現。", "有做到，比做多少重要。", "最小的一步，最難漏。",
        "時間一到，手就動了。", "今天這一滴，牠吃完了。", "吃下去的是果凍，長大的是牠。", "好，明天同一個時候見。",
    ]

    static let returns = [
        "回來了。", "牠還在，接著長。", "漏掉的那天不用補，今天這一下就夠。", "回來的那一次才會開花。",
        "之前養的都還在。", "從今天再開始。", "停了一下而已。", "接回來了。", "這朵花是給回來的人的。",
        "回來，比沒漏過還重要。",
    ]

    /// 讓開始更容易：原型設定頁那三條，現在住在「卡住了」那條路徑
    static let tips = [
        "前一天晚上把東西擺好，到時候馬上就能做",
        "會害你分心的東西，放到別的房間",
        "要寫哪一篇、練哪一首，前一天晚上先想好",
    ]

    static let floorExamples = ["打開檔案寫一句", "坐到墊子上按計時器", "換上球鞋出門", "讀一頁書", "做一下伸展"]
    static let triggerExamples = ["起床喝完第一杯水", "刷完牙", "咖啡端上桌", "坐到書桌前", "闔上筆電", "上床前"]

    /// 同原型：用日序數取餘，同一天看到的句子固定
    static func phrase(for day: DayKey, isReturn: Bool) -> String {
        let n = day.dayNumber
        if isReturn { return returns[((n % returns.count) + returns.count) % returns.count] }
        return done[((n % done.count) + done.count) % done.count]
    }

    /// 「開始四問」的四句（SRBAI 自動化量表）
    static func reviewQuestions(floor: String) -> [String] {
        [
            "「\(floor)」這件事，我自己就會開始做。",
            "不用特別去記，我也會開始做。",
            "不用想，我就開始做了。",
            "我還沒發現，就已經在做了。",
        ]
    }
}

/// 原型裡的 NEG / FOOD 兩條規則
enum Wording {
    static let negativePattern = "[不別戒]|少[吃滑喝看玩]|停止|避免|減少"
    static let foodPattern = "減重|減肥|卡路里|熱量|少吃|斷食|體重"

    /// 「不做某件事」沒辦法每天重複，最小一步不能是否定句
    static func isNegative(_ s: String) -> Bool {
        s.range(of: negativePattern, options: .regularExpression) != nil
    }

    /// 跟飲食、體重有關的目標，這個 app 可能不適合
    static func isFood(_ s: String) -> Bool {
        s.range(of: foodPattern, options: .regularExpression) != nil
    }

    static let negativeWarning = "「就」後面要寫一個做得到的動作。「不做某件事」沒辦法每天重複，換成你要做什麼，例如「想滑手機時，就站起來倒杯水」。"
    static let tooLongWarning = "這比較像平常想做到的量。最小的一步要很小很小。很累的那天，兩分鐘也做得完。"
    static let foodWarning = "跟飲食、體重有關的目標，這個 app 可能不適合。"
}
