import XCTest
@testable import Shuji

private let T = DayKey("2026-11-26")!

/// 玩得到的穿戴（Core/WearRule.swift，2026-12-27）：現在用的 8 件裡 4 件做到了就拿到，其餘 4 件是完整版的。
/// 2026-12-28 收掉 4 件偏可愛的（Wardrobe.retiredIDs），第 21 天改拿小鬍子、畢業改拿廚師帽。
/// 全部是純函式，不開畫面、不碰購買。
final class WearRuleTests: XCTestCase {
    // MARK: 小工具

    private func habit(_ id: String, floor: String = "摸摸貓", planted: DayKey = T.adding(-200)) -> Habit {
        Habit(floor: floor, trigger: "刷完牙", planted: planted, id: id)
    }

    /// 到今天為止連續做了 n 天（最後一天是今天）
    private func done(_ id: String, _ n: Int, last: DayKey = T) -> [DayRecord] {
        guard n > 0 else { return [] }
        return (0..<n).map { i -> DayRecord in
            let day: DayKey = last.adding(-i)
            return DayRecord(id: "rec-\(id)-\(day.string)", habit: id, kind: .done, day: day, at: nil, tz: nil, source: .hold)
        }
    }

    private func state(_ n: Int) -> AppState {
        var s = AppState()
        s.habit = habit("hab-1")
        s.records = done("hab-1", n)
        s.ensureSlimes()
        return s
    }

    private func potato(_ h: Habit, nodes: Int, dug: DayKey) -> Potato {
        Potato(floor: h.floor, trigger: h.trigger, nodes: nodes, ret: 0,
               days: DayKey.days(from: h.planted, to: dug) + 1, planted: h.planted, dug: dug,
               id: "pot-\(h.id)", habit: h.id)
    }

    // MARK: 哪 4 件

    func testFourGiftsFourFull() {
        XCTAssertEqual(WearRule.giftIDs, ["hat-knit", "face-mustache", "face-glasses", "hat-chef"])
        XCTAssertEqual(Set(WearRule.giftIDs).count, 4)
        // 每一件都在目錄裡（id 沒打錯）
        for id in WearRule.giftIDs { XCTAssertNotNil(Wardrobe.item(id), id) }
        XCTAssertEqual(WearRule.fullOnly.map(\.id), ["hat-beret", "head-star", "face-shades", "face-bandage"])
        // 玩得到的沒有一件是收掉的
        for id in WearRule.giftIDs { XCTAssertFalse(Wardrobe.retiredIDs.contains(id), id) }
        XCTAssertEqual(WearRule.fullOnly.count + WearRule.giftIDs.count, Wardrobe.all.count)
        XCTAssertTrue(WearRule.isGift("hat-knit"))
        XCTAssertFalse(WearRule.isGift("hat-beret"))
        XCTAssertFalse(WearRule.isGift("hat-from-future"))
        // 做到第幾天的那三件，一件對一個門檻
        XCTAssertEqual(GrowRule.giftDays, [7, 21, 45])
        XCTAssertEqual(WearRule.dayGifts.count, GrowRule.giftDays.count)
        XCTAssertEqual(WearRule.steps.map(\.at), [7, 21, 45])
        XCTAssertEqual(WearRule.steps.map(\.id), ["hat-knit", "face-mustache", "face-glasses"])
        XCTAssertEqual(WearRule.day(of: "face-mustache"), 21)
        XCTAssertNil(WearRule.day(of: "hat-chef"), "畢業那件不看天數")
        XCTAssertNil(WearRule.day(of: "hat-beret"))
    }

    // MARK: 門檻

    func testEarnedAtEdges() {
        XCTAssertEqual(WearRule.earned(most: 0, graduated: false), [])
        XCTAssertEqual(WearRule.earned(most: 6, graduated: false), [])
        XCTAssertEqual(WearRule.earned(most: 7, graduated: false), ["hat-knit"])
        XCTAssertEqual(WearRule.earned(most: 20, graduated: false), ["hat-knit"])
        XCTAssertEqual(WearRule.earned(most: 21, graduated: false), ["hat-knit", "face-mustache"])
        XCTAssertEqual(WearRule.earned(most: 44, graduated: false), ["hat-knit", "face-mustache"])
        XCTAssertEqual(WearRule.earned(most: 45, graduated: false), ["hat-knit", "face-mustache", "face-glasses"])
        XCTAssertEqual(WearRule.earned(most: 300, graduated: false), ["hat-knit", "face-mustache", "face-glasses"])
    }

    func testGraduateGift() {
        XCTAssertEqual(WearRule.earned(most: 0, graduated: true), ["hat-chef"])
        XCTAssertEqual(WearRule.earned(most: 45, graduated: true), Set(WearRule.giftIDs))
        XCTAssertEqual(WearRule.graduateItem?.name, "廚師帽")
    }

    func testGiftAtDay() {
        XCTAssertEqual(WearRule.gift(at: 7)?.id, "hat-knit")
        XCTAssertEqual(WearRule.giftName(at: 7), "毛線帽")
        XCTAssertEqual(WearRule.giftName(at: 21), "小鬍子")
        XCTAssertEqual(WearRule.giftName(at: 45), "圓眼鏡")
        for n in [0, 1, 6, 8, 20, 22, 44, 46, 100] { XCTAssertNil(WearRule.giftName(at: n), "\(n)") }
    }

    // MARK: 買了全有

    func testFullOwnsAllEight() {
        XCTAssertEqual(WearRule.owned(full: true, earned: []).count, 8)
        XCTAssertEqual(WearRule.owned(full: true, earned: ["hat-knit"]).count, 8)
        // 買了也拿不到收掉的那幾件
        XCTAssertTrue(WearRule.owned(full: true, earned: []).isDisjoint(with: Wardrobe.retiredIDs))
        XCTAssertEqual(WearRule.owned(full: false, earned: []), [])
        XCTAssertEqual(WearRule.owned(full: false, earned: ["hat-knit"]), ["hat-knit"])
        // 買了的帽架上什麼都不多寫
        for item in Wardrobe.all { XCTAssertNil(WearRule.note(item.id, full: true, earned: []), item.id) }
    }

    // MARK: 帽架上的字

    func testNotesAndHints() {
        XCTAssertEqual(WearRule.how("hat-knit"), "第 7 天拿到")
        XCTAssertEqual(WearRule.how("face-mustache"), "第 21 天拿到")
        XCTAssertEqual(WearRule.how("face-glasses"), "第 45 天拿到")
        XCTAssertEqual(WearRule.how("hat-chef"), "畢業拿到")
        XCTAssertNil(WearRule.how("hat-beret"))
        XCTAssertEqual(WearRule.hint("face-mustache"), "做滿 21 天就拿到小鬍子")
        XCTAssertEqual(WearRule.hint("hat-chef"), "有一隻畢業就拿到廚師帽")
        XCTAssertNil(WearRule.hint("hat-beret"))
        // 沒買：還沒拿到的寫怎麼拿，拿到了不寫；完整版的寫「完整版」
        let got: Set<String> = ["hat-knit"]
        XCTAssertNil(WearRule.note("hat-knit", full: false, earned: got))
        XCTAssertEqual(WearRule.note("face-mustache", full: false, earned: got), "第 21 天拿到")
        XCTAssertEqual(WearRule.note("hat-beret", full: false, earned: got), "完整版")
        // 每一句都短、沒有驚嘆號
        let lines: [String] = WearRule.giftIDs.compactMap { WearRule.how($0) } + WearRule.giftIDs.compactMap { WearRule.hint($0) }
            + [WearRule.cardLine, WearRule.fullNote] + Wardrobe.all.map { WearRule.cardTitle($0) }
        XCTAssertEqual(lines.count, 4 + 4 + 2 + 8)
        for line in lines {
            XCTAssertFalse(line.isEmpty)
            XCTAssertLessThanOrEqual(line.count, 14, line)
            XCTAssertFalse(line.contains("！") || line.contains("!"), line)
        }
    }

    // MARK: 從紀錄現算

    func testCountsFromRecords() {
        XCTAssertEqual(state(0).earnedWear, [])
        XCTAssertEqual(state(6).earnedWear, [])
        XCTAssertEqual(state(7).earnedWear, ["hat-knit"])
        XCTAssertEqual(state(21).earnedWear, ["hat-knit", "face-mustache"])
        XCTAssertEqual(state(45).wearMost, 45)
        XCTAssertEqual(state(45).earnedWear, ["hat-knit", "face-mustache", "face-glasses"])
    }

    /// 看的是做了最多天的那一隻，不是加起來
    func testMostIsTheBestOneNotTheSum() {
        var s = state(5)
        s.others = [habit("hab-2", floor: "喝水")]
        s.records += done("hab-2", 4)
        XCTAssertEqual(s.wearMost, 5)
        XCTAssertEqual(s.earnedWear, [])
        s.records += done("hab-2", 3, last: T.adding(-4))
        XCTAssertEqual(s.wearDoneCounts["hab-2"], 7)
        XCTAssertEqual(s.earnedWear, ["hat-knit"])
    }

    /// 刪掉的不算；同一天後面那筆改成跳過也不算
    func testDeletedAndSkippedDoNotCount() {
        var s = state(7)
        s.records[0].deletedAt = "2026-11-26T05:00:00Z"
        XCTAssertEqual(s.wearMost, 6)
        var k = state(7)
        k.records.append(DayRecord(id: "rec-skip", habit: "hab-1", kind: .leave, day: T, at: nil, tz: nil, source: .hold))
        XCTAssertEqual(k.wearMost, 6)
        XCTAssertEqual(k.earnedWear, [])
    }

    /// 舊資料：早就超過門檻的，打開就有，不用再按一次；存檔裡沒有多任何欄位
    func testOldDataAlreadyHas() throws {
        let s = state(30)
        XCTAssertEqual(s.earnedWear, ["hat-knit", "face-mustache"])
        XCTAssertNil(s.newWear("hab-1", today: T), "第 30 天不是門檻，不出卡")
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(s)) as? [String: Any])
        XCTAssertNil(obj["wear"])
        XCTAssertNil(obj["gifts"])
        XCTAssertNil(obj["earnedWear"])
    }

    /// 畢業過：地瓜上寫的天數也算（很舊的紀錄對不到習慣編號），而且拿到畢業那一件
    func testGraduatedCounts() {
        var s = AppState()
        let old: Habit = habit("hab-0", floor: "讀一頁書")
        s.pastHabits = [old]
        s.basket = [potato(old, nodes: 50, dug: T.adding(-10))]
        XCTAssertTrue(s.wearGraduated)
        XCTAssertEqual(s.wearMost, 50)
        XCTAssertEqual(s.earnedWear, Set(WearRule.giftIDs))
        XCTAssertNil(s.newGraduateWear, "不在畢業頁")
        s.justDug = s.basket.first
        XCTAssertEqual(s.newGraduateWear?.id, "hat-chef")
        // 第二隻畢業就不再講
        s.basket.append(potato(habit("hab-9", floor: "喝水"), nodes: 3, dug: T.adding(-90)))
        XCTAssertNil(s.newGraduateWear)
        XCTAssertFalse(AppState().wearGraduated)
    }

    // MARK: 拿到的那一刻

    func testNewWearOnlyOnTheDay() {
        XCTAssertEqual(state(7).newWear("hab-1", today: T)?.id, "hat-knit")
        XCTAssertEqual(state(21).newWear("hab-1", today: T)?.id, "face-mustache")
        XCTAssertEqual(state(45).newWear("hab-1", today: T)?.id, "face-glasses")
        XCTAssertNil(state(6).newWear("hab-1", today: T))
        XCTAssertNil(state(8).newWear("hab-1", today: T))
        // 今天還沒做
        var s = state(7)
        s.records = done("hab-1", 7, last: T.adding(-1))
        XCTAssertNil(s.newWear("hab-1", today: T))
        XCTAssertEqual(s.earnedWear, ["hat-knit"], "昨天就拿到了")
    }

    /// 別隻早就到過這個門檻：這一隻做到第 7 天不再出卡
    func testNewWearNotWhenAnotherGotThereFirst() {
        var s = state(7)
        s.others = [habit("hab-2", floor: "喝水")]
        s.records += done("hab-2", 10, last: T.adding(-1))
        XCTAssertNil(s.newWear("hab-1", today: T))
        // 別隻只做了 6 天：照出
        var k = state(7)
        k.others = [habit("hab-2", floor: "喝水")]
        k.records += done("hab-2", 6, last: T.adding(-1))
        XCTAssertEqual(k.newWear("hab-1", today: T)?.id, "hat-knit")
        // 畢業的那隻做過 30 天：第 7、21 天不出，第 45 天照出
        var g = state(21)
        let old: Habit = habit("hab-0", floor: "讀一頁書")
        g.pastHabits = [old]
        g.basket = [potato(old, nodes: 30, dug: T.adding(-100))]
        XCTAssertNil(g.newWear("hab-1", today: T))
        g.records = done("hab-1", 45)
        XCTAssertEqual(g.newWear("hab-1", today: T)?.id, "face-glasses")
    }

    // MARK: 畫不畫

    /// 沒買：只畫拿到的那幾件；買了：全部畫
    func testWornKeepsEarnedWhenNotFull() {
        let outfit = SlimeOutfit(hat: "hat-knit", head: "head-star", face: "face-glasses")
        var look = SlimeLook(kind: .taro, stage: .baby, ease: 0, traits: [], outfit: outfit, gifts: ["hat-knit"])
        XCTAssertEqual(look.worn(full: true), outfit)
        XCTAssertEqual(look.worn(full: false), SlimeOutfit(hat: "hat-knit"))
        XCTAssertTrue(look.topped(full: false))
        // 沒拿到任何一件：跟以前一樣不畫，存檔裡的還在
        look.gifts = []
        XCTAssertNil(look.worn(full: false))
        XCTAssertEqual(look.outfit, outfit)
        // 蛋不穿
        look.gifts = ["hat-knit"]
        look.stage = .egg
        XCTAssertNil(look.worn(full: false))
        // 拿到的是臉上的：頭上不用多留
        look.stage = .teen
        look.gifts = ["face-glasses"]
        XCTAssertEqual(look.worn(full: false), SlimeOutfit(face: "face-glasses"))
        XCTAssertFalse(look.topped(full: false))
        XCTAssertEqual(outfit.kept(["head-star"]), SlimeOutfit(head: "head-star"))
        XCTAssertTrue(outfit.kept([]).isEmpty)
    }

    /// 存了穿戴的那一隻：牠的樣子帶著拿到的那幾件，沒買也畫得出來
    func testProfileCarriesGifts() throws {
        var s = state(21)
        let i: Int = try XCTUnwrap(s.slimes.firstIndex { $0.habit == "hab-1" })
        s.slimes[i].outfit = SlimeOutfit(hat: "hat-knit", head: "head-star", face: "face-mustache")
        let look: SlimeLook = try XCTUnwrap(s.slimeProfile("hab-1", today: T)).look
        XCTAssertEqual(look.gifts, ["hat-knit", "face-mustache"])
        XCTAssertEqual(look.worn(full: false), SlimeOutfit(hat: "hat-knit", face: "face-mustache"))
        XCTAssertEqual(look.worn(full: true), SlimeOutfit(hat: "hat-knit", head: "head-star", face: "face-mustache"))
        // 大家頁頭上要不要多留一截：沒買也看拿到的那幾件
        XCTAssertTrue(FarmSize.crowned([look], outfit: false))
    }
}
