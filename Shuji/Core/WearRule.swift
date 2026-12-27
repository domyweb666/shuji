import Foundation

// 玩得到的穿戴（2026-12-27 多米定）：拿 4 件出來，不用買，做到了就拿到；其餘的照舊是完整版的。
// 2026-12-28：目錄收掉 4 件偏可愛的（Wardrobe.retiredIDs），剩 8 件。原本第 21 天的蝴蝶結換成小鬍子、
// 畢業的小皇冠換成廚師帽，天數不變；完整版的剩 4 件（貝雷帽、星星髮夾、墨鏡、OK 繃）。
// 規則不分免費或完整版，整個存檔共用：
// - 做了最多天的那一隻做到第 7、21、45 天（GrowRule.giftDays），各拿到一件。
// - 有任何一隻畢業過，拿到一件。
// 全部從紀錄現算，不存：舊使用者已經超過門檻的，打開就有。買了完整版的 8 件全有，不用等。
// 這裡只有規則和字；目錄在 Wardrobe.swift，畫不畫看 SlimeLook.worn(full:)。

enum WearRule {
    /// 做到第幾天拿到的那三件，順序對著 GrowRule.giftDays（7、21、45）。寫的是穿戴的 id，要是 Wardrobe.all 裡有的
    static let dayGifts: [String] = ["hat-knit", "face-mustache", "face-glasses"]
    /// 有一隻畢業就拿到的那一件
    static let graduateGift: String = "hat-chef"

    /// 玩得到的 4 件（id），照拿到的先後
    static var giftIDs: [String] { dayGifts + [graduateGift] }

    /// 這一件是不是玩得到的（不是的就是完整版的）
    static func isGift(_ id: String) -> Bool { giftIDs.contains(id) }

    /// 完整版才有的那幾件（4 件），照換裝頁的順序
    static var fullOnly: [OutfitItem] { Wardrobe.all.filter { !isGift($0.id) } }

    /// 第幾天拿到哪一件，照先後
    static var steps: [(at: Int, id: String)] {
        zip(GrowRule.giftDays, dayGifts).map { pair in (at: pair.0, id: pair.1) }
    }

    /// 這一件要做到第幾天。畢業那件、完整版的、不認得的都是 nil
    static func day(of id: String) -> Int? {
        steps.first { $0.id == id }?.at
    }

    /// 已經拿到哪幾件。most：做了最多天的那一隻做了幾天；graduated：有沒有任何一隻畢業過
    static func earned(most: Int, graduated: Bool) -> Set<String> {
        var out: Set<String> = []
        for step in steps where most >= step.at { out.insert(step.id) }
        if graduated { out.insert(graduateGift) }
        return out
    }

    /// 現在能穿、能存的：買了完整版是現在用的 8 件全部，沒買是拿到的那幾件
    static func owned(full: Bool, earned: Set<String>) -> Set<String> {
        full ? Set(Wardrobe.all.map(\.id)) : earned
    }

    /// 剛好做到第 n 天會拿到哪一件；不是門檻的那一天是 nil
    static func gift(at n: Int) -> OutfitItem? {
        guard let step = steps.first(where: { $0.at == n }) else { return nil }
        return Wardrobe.item(step.id)
    }

    /// 剛好做到第 n 天會拿到的那一件叫什麼（成長條要標「第 7 天：毛線帽」用這個）；不是門檻是 nil
    static func giftName(at n: Int) -> String? { gift(at: n)?.name }

    /// 畢業拿到的那一件
    static var graduateItem: OutfitItem? { Wardrobe.item(graduateGift) }

    // MARK: 字

    /// 帽架上還沒拿到的那一件，名字下面那一行：「第 7 天拿到」「畢業拿到」。不是玩得到的是 nil
    static func how(_ id: String) -> String? {
        if id == graduateGift { return "畢業拿到" }
        guard let n = day(of: id) else { return nil }
        return "第 \(n) 天拿到"
    }

    /// 點了還沒拿到的那一件，下面跳的那一句：「做滿 7 天就拿到毛線帽」
    static func hint(_ id: String) -> String? {
        guard let item = Wardrobe.item(id) else { return nil }
        if id == graduateGift { return "有一隻畢業就拿到\(item.name)" }
        guard let n = day(of: id) else { return nil }
        return "做滿 \(n) 天就拿到\(item.name)"
    }

    /// 完整版那 4 件，沒買的人在名字下面看到的那一行
    static let fullNote: String = "完整版"

    /// 帽架上這一件名字下面要不要多一行、寫什麼：買了完整版、已經拿到的都不寫
    static func note(_ id: String, full: Bool, earned: Set<String>) -> String? {
        if full || earned.contains(id) { return nil }
        return isGift(id) ? how(id) : fullNote
    }

    /// 拿到那一刻的卡（今天頁，跟學會動作的卡同一個樣子）第二、三行
    static func cardTitle(_ item: OutfitItem) -> String { "拿到\(item.name)了" }
    static let cardLine: String = "到帽架幫牠戴上。"
}

extension SlimeOutfit {
    /// 只留這幾件裡有的（沒拿到、沒買的拿掉）
    func kept(_ ids: Set<String>) -> SlimeOutfit {
        var out = SlimeOutfit()
        for slot in OutfitSlot.allCases {
            if let id: String = self[slot], ids.contains(id) { out[slot] = id }
        }
        return out
    }
}

extension AppState {
    /// 每個習慣做了幾天（同一天兩筆取後面那筆，跟 Ledger 一樣）。收起來的、畢業的也算
    var wearDoneCounts: [String: Int] {
        var by: [String: [Int: LogKind]] = [:]
        for r in records where r.isActive {
            by[r.habit, default: [:]][r.day.dayNumber] = r.kind
        }
        var out: [String: Int] = [:]
        for (habit, days) in by {
            out[habit] = days.values.filter { $0 == .done }.count
        }
        return out
    }

    /// 做了最多天的那一隻做了幾天。畢業時寫在地瓜上的天數也算（很舊的紀錄對不到習慣編號）
    var wearMost: Int {
        let live: Int = wearDoneCounts.values.max() ?? 0
        let past: Int = basket.map(\.nodes).max() ?? 0
        return max(live, past)
    }

    /// 有沒有任何一隻畢業過
    var wearGraduated: Bool { !basket.isEmpty || justDug != nil }

    /// 已經拿到的穿戴（id）。全部現算，不存
    var earnedWear: Set<String> {
        WearRule.earned(most: wearMost, graduated: wearGraduated)
    }

    /// 剛畢業的這一隻是第一隻畢業的：這一刻拿到畢業那一件。畢業頁（DugView）多寫一句用。不是第一隻、不在畢業頁都是 nil
    var newGraduateWear: OutfitItem? {
        guard justDug != nil, basket.count == 1 else { return nil }
        return WearRule.graduateItem
    }

    /// 今天這一次剛好讓你拿到哪一件：這一隻今天做了、剛好做到門檻那一天，而且之前沒有別隻先到過。
    /// 沒做、不是門檻、別隻早就到了都是 nil。只讀，不存
    func newWear(_ habitID: String, today t: DayKey) -> OutfitItem? {
        guard didLog(habitID, on: t) else { return nil }
        let counts: [String: Int] = wearDoneCounts
        guard let mine: Int = counts[habitID], let item: OutfitItem = WearRule.gift(at: mine) else { return nil }
        var before: Int = 0
        for (habit, n) in counts where habit != habitID { before = max(before, n) }
        for p in basket where p.habit != habitID { before = max(before, p.nodes) }
        return before < mine ? item : nil
    }
}
