import XCTest
@testable import Shuji

/// 完整版第 4、5 項的規則：穿戴目錄（Core/Wardrobe.swift）、大家頁佈置的排位與格子（Core/FarmArrange.swift），
/// 還有舊存檔沒有這些欄位時畫面拿到什麼。全部是純函式，不開畫面。
final class OutfitDecorTests: XCTestCase {
    // MARK: 穿戴目錄

    /// 畫過的一共 12 件、三格各 4 件；2026-12-28 收掉 4 件，現在用的是 8 件（帽子 3、頭上 1、臉上 4）
    func testWardrobeHasEightInUse() {
        XCTAssertEqual(Wardrobe.catalog.count, 12)
        XCTAssertEqual(Wardrobe.all.count, 8)
        XCTAssertEqual(Wardrobe.all.map(\.id), ["hat-knit", "hat-beret", "hat-chef", "head-star",
                                                "face-glasses", "face-shades", "face-bandage", "face-mustache"])
        XCTAssertEqual(Wardrobe.items(.hat).count, 3)
        XCTAssertEqual(Wardrobe.items(.head).count, 1)
        XCTAssertEqual(Wardrobe.items(.face).count, 4)
        XCTAssertEqual(Wardrobe.slots, [.hat, .head, .face])
        for slot in OutfitSlot.allCases {
            XCTAssertEqual(Wardrobe.catalog.filter { $0.slot == slot }.count, 4, slot.rawValue)
        }
        // id、圖名不重複；id 的開頭就是哪一格（存檔看得懂）
        XCTAssertEqual(Set(Wardrobe.catalog.map(\.id)).count, 12)
        XCTAssertEqual(Set(Wardrobe.catalog.map(\.image)).count, 12)
        for item in Wardrobe.catalog {
            XCTAssertTrue(item.id.hasPrefix(item.slot.rawValue + "-"), item.id)
            XCTAssertEqual(item.image, "Outfit-" + item.id)
            XCTAssertFalse(item.name.isEmpty)
            // 小圖裁的那一塊在 80×80 的畫布裡面，而且左小於右、上小於下
            XCTAssertEqual(item.box.count, 4, item.id)
            XCTAssertLessThan(item.box[0], item.box[2], item.id)
            XCTAssertLessThan(item.box[1], item.box[3], item.id)
            for v in item.box { XCTAssertLessThanOrEqual(abs(v), Wardrobe.canvas / 2, item.id) }
        }
    }

    /// 帽子最高不能超過頭上留的那一截，不然大家頁會撞到上一層的字。
    /// 帽緣中心在頭頂下面 3.6 個單位，頭頂最高的那幾隻離位子上緣大約 3 個單位
    func testHatsFitHeadroom() {
        let room: Double = Double(SlimeView.headroom) * 100
        for item in Wardrobe.items(.hat) {
            XCTAssertLessThanOrEqual(-item.box[1] - 3.6 - 2.9, room, item.id)
        }
    }

    /// 收掉的那 4 件（2026-12-28）：哪個清單都不出現、畫不出來、戴不上；存檔裡戴著的當成沒戴，存檔本身不動
    func testRetiredNeverShows() throws {
        XCTAssertEqual(Wardrobe.retiredIDs, ["hat-party", "head-bow", "head-crown", "head-cherry"])
        for id in Wardrobe.retiredIDs {
            // id 還在畫過的那 12 件裡（沒刪），只是藏起來
            let old: OutfitItem = try XCTUnwrap(Wardrobe.catalog.first { $0.id == id }, id)
            XCTAssertTrue(old.isRetired, id)
            XCTAssertFalse(Wardrobe.all.contains { $0.id == id }, id)
            XCTAssertFalse(Wardrobe.items(old.slot).contains { $0.id == id }, id)
            XCTAssertNil(Wardrobe.item(id), id)
            XCTAssertNil(Wardrobe.image(id, slot: old.slot), id)
            XCTAssertNil(Wardrobe.image(id, slot: old.slot, light: true), id)
            XCTAssertFalse(WearRule.isGift(id), id)
            XCTAssertFalse(WearRule.fullOnly.contains { $0.id == id }, id)
            XCTAssertFalse(WearRule.owned(full: true, earned: [id]).contains(id), id)
            XCTAssertNil(WearRule.day(of: id), id)
            XCTAssertNil(WearRule.how(id), id)
            XCTAssertNil(WearRule.hint(id), id)
        }
        for item in Wardrobe.all { XCTAssertFalse(item.isRetired, item.id) }
        for n in 0...60 {
            if let gift: OutfitItem = WearRule.gift(at: n) { XCTAssertFalse(gift.isRetired, gift.id) }
        }
        XCTAssertEqual(WearRule.graduateItem?.isRetired, false)
        for most in [0, 7, 21, 45, 300] {
            XCTAssertTrue(WearRule.earned(most: most, graduated: true).isDisjoint(with: Wardrobe.retiredIDs))
        }

        // 舊存檔正戴著收掉的：照常解碼，畫的時候當成沒戴，存檔裡的還在
        let saved = SlimeOutfit(hat: "hat-party", head: "head-bow", face: "face-glasses")
        let back: SlimeOutfit = try JSONDecoder().decode(SlimeOutfit.self, from: JSONEncoder().encode(saved))
        XCTAssertEqual(back, saved)
        XCTAssertEqual(saved.known, SlimeOutfit(face: "face-glasses"))
        XCTAssertFalse(saved.onTop)
        XCTAssertEqual(saved.spoken, "戴著圓眼鏡")
        var look = SlimeLook(kind: .taro, stage: .adult, ease: 1, traits: [], outfit: saved, gifts: ["head-bow"])
        XCTAssertEqual(look.worn(full: true), SlimeOutfit(face: "face-glasses"))
        XCTAssertFalse(look.topped(full: true))
        XCTAssertNil(look.worn(full: false), "以前玩到的蝴蝶結也不畫")
        XCTAssertEqual(look.outfit, saved)
        look.outfit = SlimeOutfit(head: "head-crown")
        XCTAssertNil(look.worn(full: true))
        XCTAssertNil(SlimeOutfit(head: "head-cherry").spoken)
    }

    func testImagePicksSlotAndLightVersion() {
        XCTAssertEqual(Wardrobe.image("hat-knit", slot: .hat), "Outfit-hat-knit")
        // 放錯格、不認得、沒戴都不畫
        XCTAssertNil(Wardrobe.image("hat-knit", slot: .face))
        XCTAssertNil(Wardrobe.image("hat-straw", slot: .hat))
        XCTAssertNil(Wardrobe.image(nil, slot: .head))
        // 深色身體：有淺色版的換淺色版，沒有的照舊
        XCTAssertEqual(Wardrobe.image("face-glasses", slot: .face, light: true), "Outfit-face-glasses-light")
        XCTAssertEqual(Wardrobe.image("face-glasses", slot: .face, light: false), "Outfit-face-glasses")
        XCTAssertEqual(Wardrobe.image("face-bandage", slot: .face, light: true), "Outfit-face-bandage")
        XCTAssertTrue(Wardrobe.lightInk(.xiancao))
        XCTAssertFalse(Wardrobe.lightInk(.tangyuan))
    }

    func testOutfitKnownDropsStrangeIDs() {
        let raw = SlimeOutfit(hat: "hat-straw", head: "face-glasses", face: "face-mustache")
        XCTAssertEqual(raw.known, SlimeOutfit(hat: nil, head: nil, face: "face-mustache"))
        XCTAssertFalse(raw.known.onTop)
        XCTAssertEqual(raw.spoken, "戴著小鬍子")
        XCTAssertNil(SlimeOutfit().spoken)
        var one = SlimeOutfit()
        one[.head] = "head-star"
        XCTAssertEqual(one.head, "head-star")
        XCTAssertTrue(one.onTop)
        XCTAssertEqual(SlimeOutfit(hat: "hat-chef", head: "head-star", face: "face-shades").spoken, "戴著廚師帽、星星髮夾、墨鏡")
    }

    func testWornNeedsFullAndNotEgg() {
        let outfit = SlimeOutfit(hat: "hat-knit", head: nil, face: "face-glasses")
        var look = SlimeLook(kind: .taro, stage: .baby, ease: 0, traits: [], outfit: outfit)
        XCTAssertEqual(look.worn(full: true), outfit)
        XCTAssertTrue(look.topped(full: true))
        // 沒買、退款，也還沒玩到任何一件：不畫，存檔裡的還在（玩到的那幾件照畫，看 WearRuleTests）
        XCTAssertNil(look.worn(full: false))
        XCTAssertFalse(look.topped(full: false))
        XCTAssertEqual(look.outfit, outfit)
        // 蛋不穿
        look.stage = .egg
        XCTAssertNil(look.worn(full: true))
        // 只戴臉上的：頭上不用多留
        look.stage = .adult
        look.outfit = SlimeOutfit(face: "face-shades")
        XCTAssertFalse(look.topped(full: true))
        // 全是不認得的等於沒戴
        look.outfit = SlimeOutfit(hat: "hat-from-future")
        XCTAssertNil(look.worn(full: true))
        // 沒換過裝
        XCTAssertNil(SlimeLook(kind: .honey, stage: .adult, ease: 1, traits: []).worn(full: true))
    }

    /// 大家頁在養的那幾層要不要在頭上多留一截
    func testFarmCrownedCountsOutfit() {
        let plain = SlimeLook(kind: .taro, stage: .baby, ease: 0, traits: [])
        let hatted = SlimeLook(kind: .mint, stage: .baby, ease: 0, traits: [], outfit: SlimeOutfit(hat: "hat-beret"))
        let glasses = SlimeLook(kind: .mint, stage: .teen, ease: 0, traits: [], outfit: SlimeOutfit(face: "face-glasses"))
        let sprout = SlimeLook(kind: .honey, stage: .adult, ease: 0, traits: [.home])
        XCTAssertFalse(FarmSize.crowned([plain, glasses], outfit: true))
        XCTAssertTrue(FarmSize.crowned([plain, hatted], outfit: true))
        XCTAssertFalse(FarmSize.crowned([plain, hatted], outfit: false), "沒買、貝雷帽是完整版的：不畫，也不用留")
        XCTAssertTrue(FarmSize.crowned([sprout], outfit: false), "地點配件是免費的，照舊要留")
        let low: CGFloat = FarmSize.seat(slot: FarmSize.raisingSlot, tallest: FarmSize.raisingTallest, crowned: false)
        let high: CGFloat = FarmSize.seat(slot: FarmSize.raisingSlot, tallest: FarmSize.raisingTallest, crowned: true)
        XCTAssertEqual(high - low, FarmSize.raisingSlot * SlimeView.headroom, accuracy: 0.01)
    }

    // MARK: 擺飾目錄

    func testDecorCatalogHasTen() {
        XCTAssertEqual(DecorCatalog.all.count, 10)
        XCTAssertEqual(Set(DecorCatalog.all.map(\.id)).count, 10)
        XCTAssertEqual(DecorCatalog.all.filter(\.hanging).map(\.id), ["bell", "teru"])
        for d in DecorCatalog.all {
            // 一格寬 101、一層高 80，都要放得下
            XCTAssertLessThanOrEqual(d.width, 96, d.id)
            XCTAssertLessThanOrEqual(d.height, Double(FarmSize.decorSeat), d.id)
        }
        XCTAssertNil(DecorCatalog.item("lamp"))
    }

    // MARK: 牠們的順序

    func testSortedFollowsOrderThenNatural() {
        let ids = ["a", "b", "c", "d"]
        XCTAssertEqual(FarmArrange.sorted(ids, by: []), ids)
        XCTAssertEqual(FarmArrange.sorted(ids, by: ["c", "a"]), ["c", "a", "b", "d"])
        // 不在的、重複的不理
        XCTAssertEqual(FarmArrange.sorted(ids, by: ["x", "d", "d", "b"]), ["d", "b", "a", "c"])
        XCTAssertEqual(FarmArrange.sorted([], by: ["a"]), [])
    }

    func testMovedPutsAtIndex() {
        let ids = ["a", "b", "c"]
        XCTAssertEqual(FarmArrange.moved("c", to: 0, in: ids), ["c", "a", "b"])
        XCTAssertEqual(FarmArrange.moved("a", to: 2, in: ids), ["b", "c", "a"])
        XCTAssertEqual(FarmArrange.moved("a", to: 1, in: ids), ["b", "a", "c"])
        XCTAssertEqual(FarmArrange.moved("b", to: 99, in: ids), ["a", "c", "b"])
        XCTAssertEqual(FarmArrange.moved("b", to: -3, in: ids), ["b", "a", "c"])
        XCTAssertEqual(FarmArrange.moved("x", to: 0, in: ids), ids)
    }

    // MARK: 格子

    private func thing(_ id: String) throws -> FarmThing {
        try XCTUnwrap(FarmArrange.thing(.decor, id, owned: []))
    }

    func testSlotRules() throws {
        XCTAssertEqual(FarmArrange.slots, 9)
        XCTAssertEqual(FarmArrange.row(0), 0)
        XCTAssertEqual(FarmArrange.row(5), 1)
        XCTAssertEqual(FarmArrange.row(8), 2)
        XCTAssertTrue(FarmArrange.fits(hanging: false, slot: 0))
        XCTAssertTrue(FarmArrange.fits(hanging: false, slot: 8))
        XCTAssertFalse(FarmArrange.fits(hanging: false, slot: 9))
        XCTAssertFalse(FarmArrange.fits(hanging: false, slot: -1))
        // 吊著的不能放最上面那一層
        XCTAssertFalse(FarmArrange.fits(hanging: true, slot: 2))
        XCTAssertTrue(FarmArrange.fits(hanging: true, slot: 3))
        XCTAssertEqual(FarmArrange.openSlots(for: try thing("bell"), decor: [], owned: []), [3, 4, 5, 6, 7, 8])
        XCTAssertEqual(FarmArrange.openSlots(for: try thing("books"), decor: [], owned: []).count, 9)
    }

    func testPlaceMoveSwapRemove() throws {
        let plant = try thing("plant")
        let books = try thing("books")
        let bell = try thing("bell")
        var decor: [FarmDecor] = try XCTUnwrap(FarmArrange.place(plant, at: 0, in: [], owned: []))
        XCTAssertEqual(decor, [FarmDecor(id: "decor-plant", source: .decor, item: "plant", slot: 0)])
        decor = try XCTUnwrap(FarmArrange.place(books, at: 4, in: decor, owned: []))
        XCTAssertEqual(decor.map(\.slot), [0, 4])
        // 放到同一格：沒變
        XCTAssertNil(FarmArrange.place(books, at: 4, in: decor, owned: []))
        // 架上的移到有東西的格子：兩個互換
        decor = try XCTUnwrap(FarmArrange.place(books, at: 0, in: decor, owned: []))
        XCTAssertEqual(FarmArrange.shown(decor, owned: [])[0]?.item, "books")
        XCTAssertEqual(FarmArrange.shown(decor, owned: [])[4]?.item, "plant")
        // 吊著的放不進第一層
        XCTAssertNil(FarmArrange.place(bell, at: 1, in: decor, owned: []))
        // 托盤裡的放到有東西的格子：原本那個回托盤
        decor = try XCTUnwrap(FarmArrange.place(bell, at: 4, in: decor, owned: []))
        XCTAssertEqual(FarmArrange.shown(decor, owned: [])[4]?.item, "bell")
        XCTAssertTrue(FarmArrange.tray(decor, owned: []).contains { $0.item == "plant" })
        // 吊著的在第二層，跟第一層的互換不了：書移過去，風鈴回托盤
        decor = try XCTUnwrap(FarmArrange.place(books, at: 4, in: decor, owned: []))
        XCTAssertEqual(decor.map(\.item), ["books"])
        XCTAssertEqual(decor.map(\.slot), [4])
        // 拿掉
        decor = FarmArrange.remove(books.id, from: decor, owned: [])
        XCTAssertTrue(decor.isEmpty)
        XCTAssertEqual(FarmArrange.tray(decor, owned: []).count, 10)
    }

    func testShownSkipsWhatCannotBeDrawn() {
        let decor: [FarmDecor] = [
            FarmDecor(id: "decor-plant", source: .decor, item: "plant", slot: 2),
            FarmDecor(id: "dup", source: .decor, item: "books", slot: 2),          // 同一格第二個
            FarmDecor(id: "again", source: .decor, item: "plant", slot: 5),        // 同一樣第二個
            FarmDecor(id: "decor-bell", source: .decor, item: "bell", slot: 1),    // 吊著的在第一層
            FarmDecor(id: "decor-lamp", source: .decor, item: "lamp", slot: 3),    // 不認得
            FarmDecor(id: "decor-jar", source: .decor, item: "jar", slot: 12),     // 超出範圍
            FarmDecor(id: "keepsake-shell", source: .keepsake, item: "shell", slot: 7),
            FarmDecor(id: "keepsake-star", source: .keepsake, item: "star", slot: 8),
        ]
        // 只拿到貝殼，海星還沒
        let shown = FarmArrange.shown(decor, owned: [.shell])
        XCTAssertEqual(shown.keys.sorted(), [2, 7])
        XCTAssertEqual(shown[2]?.item, "plant")
        XCTAssertEqual(shown[7]?.name, Keepsake.shell.name)
        XCTAssertEqual(FarmArrange.shownRows(shown), 3)
        XCTAssertEqual(FarmArrange.shownRows([:]), 0)
        // 托盤：10 件擺飾少一件，加上還沒擺的紀念品（這裡貝殼擺了，所以沒有）
        XCTAssertEqual(FarmArrange.tray(decor, owned: [.shell]).count, 9)
        XCTAssertEqual(FarmArrange.everything(owned: [.shell, .leaf]).count, 12)
    }

    /// 還沒拿回來的紀念品（資料還原到一半）：動別的東西時不要把它從存檔洗掉
    func testPlaceKeepsMissingKeepsake() throws {
        let star = FarmDecor(id: "keepsake-star", source: .keepsake, item: "star", slot: 8)
        let decor: [FarmDecor] = try XCTUnwrap(FarmArrange.place(try thing("jar"), at: 0, in: [star], owned: []))
        XCTAssertEqual(decor.map(\.id), ["decor-jar", "keepsake-star"])
        // 拿到之後就畫得出來
        XCTAssertEqual(FarmArrange.shown(decor, owned: [.star])[8]?.item, "star")
    }

    // MARK: 舊存檔、沒買

    /// 2026-12-25 之前的存檔沒有 outfit、farmLayout：牠沒有穿戴、大家頁照自動排
    func testOldSaveHasNoOutfitNoLayout() throws {
        let text = """
        {
          "v": 2,
          "habit": {
            "id": "hab-1", "name": "閱讀", "floor": "讀一頁書", "trigger": "上床前",
            "travelFloor": "", "obstacle": "", "backup": "", "why": "",
            "planted": "2026-11-20", "plantedAt": "2026-11-20T13:00:00Z", "tz": "Asia/Taipei",
            "rival": "", "block": "", "reward": "", "presets": []
          },
          "others": [], "pastHabits": [],
          "records": [
            { "id": "rec-1", "habit": "hab-1", "kind": "done", "day": "2026-11-20",
              "at": "2026-11-20T13:05:00Z", "tz": "Asia/Taipei", "source": "hold" }
          ],
          "reviews": [], "marks": [], "changes": [], "observations": [], "trials": [], "seen": [],
          "gaps": [], "checks": [], "basket": [], "queue": [],
          "slimes": [ { "habit": "hab-1", "kind": "diedou", "name": "小豆", "asked": true } ],
          "outings": [], "trips": [],
          "settings": {
            "sound": false, "reviewDay": 1, "leave": 2, "check": true, "checkHour": 22, "checkMinute": 30,
            "weekCard": true, "skipReasons": ["旅行", "生病"], "slimeOn": true
          },
          "dayOffset": 0
        }
        """
        let s: AppState = try JSONDecoder().decode(AppState.self, from: Data(text.utf8))
        let today = DayKey(year: 2026, month: 11, day: 21)
        let look: SlimeLook = try XCTUnwrap(s.slimeProfile("hab-1", today: today)).look
        XCTAssertNil(look.outfit)
        XCTAssertNil(look.worn(full: true))
        XCTAssertNil(s.farmArrangement(full: true))
        XCTAssertEqual(FarmArrange.shown(s.farmLayout?.decor ?? [], owned: []).count, 0)
    }

    /// 存了穿戴與佈置：牠的樣子帶著穿戴；沒買（退款）畫面拿不到佈置，存檔裡的還在
    func testSavedOutfitReachesLookAndRefundHidesLayout() throws {
        var s = AppState()
        s.habit = Habit(floor: "讀一頁書", trigger: "上床前", planted: DayKey(year: 2026, month: 11, day: 20), id: "hab-1")
        s.ensureSlimes()
        let i: Int = try XCTUnwrap(s.slimes.firstIndex { $0.habit == "hab-1" })
        s.slimes[i].outfit = SlimeOutfit(hat: "hat-beret", head: nil, face: nil)
        s.farmLayout = FarmLayout(order: ["hab-1"],
                                  decor: [FarmDecor(id: "decor-plant", source: .decor, item: "plant", slot: 0)])
        let today = DayKey(year: 2026, month: 11, day: 21)
        let look: SlimeLook = try XCTUnwrap(s.slimeProfile("hab-1", today: today)).look
        XCTAssertEqual(look.outfit?.hat, "hat-beret")
        XCTAssertNil(s.farmArrangement(full: false))
        XCTAssertEqual(s.farmArrangement(full: true)?.decor.count, 1)
        XCTAssertNotNil(s.farmLayout)
    }
}
