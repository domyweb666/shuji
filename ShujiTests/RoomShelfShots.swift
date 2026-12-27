import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆：架子那面牆的截圖（docs/房間三面牆-規格.md 第七節 B 包）。拍法與資料用 RoomShotKit.swift 的 RoomShot、
/// ScreenshotTests.swift 的 ShotData（今天固定 2026-11-28）。「買了」用測試區的假裝買了（Purchases.shared.debugFull），只有 Debug 建置有。
///
/// 圖名對照（每張都有 -Dark）：
///   Room-Shelf              沒買：軟木板 5 張、帽架、上層一顆蛋、下層畢業的四隻加兩樣紀念品、地板上的紙箱
///   Room-Shelf-NextDay      隔天：軟木板多一張掛「新」，架上多一樣紀念品也掛「新」
///   Room-Shelf-Empty        一隻都沒有：6 個空圖釘、兩層空木板、牆上一行字
///   Room-Shelf-Many         在養 5 隻（窗台一隻、架上四隻含一顆蛋）加畢業 6 隻：木架往下加層，牆可以捲
///   Room-Shelf-Many-Bottom  同一份捲到底：地板與紙箱跟著內容在最底
///   Room-Shelf-Full         完整版：架上有擺飾，現在看的那隻戴著貝雷帽（帽架那個鉤子是空的）
///   Room-Shelf-OutfitWall   點帽架攤開的那面牆，沒買：右上「完整版」的籤
///   Room-Shelf-OutfitWall-Full   同一面牆，買了：毛線帽、星星髮夾、圓眼鏡都戴著（三個鉤子空著）
///   Room-Shelf-Box          點紙箱：再養一隻、之後想養的、收起來的
///   Room-Shelf-SE           iPhone SE（375×667）：軟木板一列
///   Room-Shelf-Entry        地板上的兩個入口（2026-12-27 排法 A 從窗台搬過來）：左邊紙箱，右邊矮櫃（抽屜面板、貼紙小櫃門 3 張）
///   Room-Shelf-Entry-SE     同一份在 iPhone SE：矮櫃的貼紙改成 2 張，紙箱沒被擠到
/// 2026-12-27 起每一張的地板上都有矮櫃；回來的小花從地板條搬到畢業那一層的下面。
@MainActor
final class RoomShelfShots: XCTestCase {
    // MARK: 假資料

    /// 大家都有的那一份（在養兩隻、其中一隻是蛋；畢業四隻；收起來一個；之後想養的三個），
    /// 加上去過的五個地方（其中兩個撿得到紀念品）。newest：最後再加一次昨天才去的（隔天那張）
    private func shelfState(nextDay: Bool = false) -> AppState {
        var st: AppState = ShotData.slimeFarmAll()
        let today: DayKey = ShotData.today
        let spots: [String] = ["baobing.cherry", "jingyu.whale", "haibian.shell", "baobing.pudding", "yinghua.petal"]
        var outings: [Outing] = []
        for (i, spot) in spots.enumerated() {
            outings.append(Outing(habit: ShotData.writeID, day: today.adding(i - spots.count - 2), spot: spot, seen: true))
        }
        if nextDay {
            // 昨天去的：今天才拿到明信片與那裡的東西
            outings.append(Outing(habit: ShotData.writeID, day: today.adding(-1), spot: "daotian.palm", seen: true))
        }
        st.outings = outings
        return st
    }

    /// 在養 5 隻（每天寫作在窗台；架上三隻做了 20、9、3 天，一顆還沒做過的蛋）加畢業 6 隻
    private func manyState() -> AppState {
        var st: AppState = ShotData.slimeFarm()
        let today: DayKey = ShotData.today
        let zone: String = TimeZone.current.identifier

        let more: [(id: String, name: String, floor: String, trigger: String, days: Int)] = [
            (id: ShotData.stretchID, name: "睡前伸展", floor: "拉開瑜伽墊伸展一下", trigger: "躺到床上之前", days: 20),
            (id: "hab-shot-tea", name: "喝茶", floor: "燒一壺水", trigger: "午休醒來", days: 9),
            (id: "hab-shot-desk", name: "收桌子", floor: "把杯子拿去洗", trigger: "關電腦之前", days: 3),
            (id: "hab-shot-plant", name: "澆花", floor: "拿起澆水壺", trigger: "拉開窗簾", days: 0),
        ]
        var others: [Habit] = []
        for one in more {
            let planted: DayKey = today.adding(-max(1, one.days))
            others.append(Habit(floor: one.floor, trigger: one.trigger, planted: planted, id: one.id, name: one.name))
            for i in 0..<one.days {
                st.records.append(DayRecord(id: "\(one.id)-\(i)", habit: one.id, kind: .done, day: planted.adding(i),
                                            at: nil, tz: zone, source: .hold))
            }
        }
        st.others = others

        // 再畢業兩隻（做法照 ShotData.slimeFarm 的 graduate）
        let extra: [(habit: Habit, dug: DayKey, kind: SlimeKind)] = [
            (habit: Habit(floor: "寫三行日記", trigger: "刷完牙", planted: today.adding(-150), id: "hab-shot-diary", name: "寫日記"),
             dug: today.adding(-80), kind: .honey),
            (habit: Habit(floor: "把鞋子擺好", trigger: "進門", planted: today.adding(-120), id: "hab-shot-shoes", name: "擺鞋子"),
             dug: today.adding(-55), kind: .buding),
        ]
        for one in extra {
            let h: Habit = one.habit
            var d: DayKey = h.planted
            var i: Int = 0
            while d <= one.dug {
                st.records.append(DayRecord(id: "\(h.id)-\(i)", habit: h.id, kind: .done, day: d,
                                            at: nil, tz: zone, source: .hold))
                d = d.adding(1)
                i += 1
            }
            st.pastHabits.append(h)
            st.basket.insert(Potato(floor: h.floor, trigger: h.trigger, nodes: i, ret: 0,
                                    days: DayKey.days(from: h.planted, to: one.dug) + 1, planted: h.planted, dug: one.dug,
                                    id: "pot-\(h.id)", habit: h.id), at: 0)
            st.reviews.append(WeeklyReview(date: one.dug.adding(-7), scores: [5, 4, 5, 5], id: "rev-\(h.id)", habit: h.id))
            st.slimes.append(SlimeBirth(habit: h.id, kind: one.kind))
        }
        return st
    }

    /// 完整版那一份：架上擺了四樣，現在看的那隻戴貝雷帽
    private func fullStore() throws -> Store {
        var st: AppState = shelfState()
        st.farmLayout = FarmLayout(order: [], decor: [
            FarmDecor(id: "decor-plant", source: .decor, item: "plant", slot: 0),
            FarmDecor(id: "decor-books", source: .decor, item: "books", slot: 1),
            FarmDecor(id: "decor-frame", source: .decor, item: "frame", slot: 2),
            FarmDecor(id: "decor-candle", source: .decor, item: "candle", slot: 5),
        ])
        let s: Store = try RoomShot.store(st, page: 0)
        s.setOutfit(ShotData.writeID, to: SlimeOutfit(hat: "hat-beret", head: nil, face: nil))
        return s
    }

    // MARK: 架子牆

    func testShelf() throws {
        try RoomShot.pair("Room-Shelf", make: {
            let s: Store = try RoomShot.store(self.shelfState(), page: 0)
            XCTAssertEqual(s.state.postcards(today: s.today).count, 5)
            XCTAssertTrue(s.state.newKeepsakes(today: s.today).isEmpty)
            return s
        }) { _ in RootView() }
    }

    func testShelfNextDay() throws {
        try RoomShot.pair("Room-Shelf-NextDay", make: {
            let s: Store = try RoomShot.store(self.shelfState(nextDay: true), page: 0)
            let cards: [Postcard] = s.state.postcards(today: s.today)
            XCTAssertEqual(cards.count, 6)
            XCTAssertEqual(cards.filter { RoomRule.isNew($0, today: s.today) }.count, 1)
            XCTAssertEqual(s.state.newKeepsakes(today: s.today), [Keepsake.leaf])
            return s
        }) { _ in RootView() }
    }

    /// 真的全空其實是首次設定（整頁對答），這裡留一筆對不到習慣的舊紀錄，才看得到三面牆
    func testShelfEmpty() throws {
        try RoomShot.pair("Room-Shelf-Empty", make: {
            var st = AppState()
            st.records = [DayRecord(id: "rec-shot-orphan", habit: "hab-shot-gone", kind: .done,
                                    day: ShotData.today.adding(-40), at: nil, tz: "Asia/Taipei", source: .hold)]
            let s: Store = try RoomShot.store(st, page: 0)
            XCTAssertFalse(s.state.isFirstRun)
            XCTAssertTrue(s.state.slimeRaising(today: s.today).isEmpty)
            return s
        }) { _ in RootView() }
    }

    func testShelfMany() throws {
        try RoomShot.pair("Room-Shelf-Many", make: {
            let s: Store = try RoomShot.store(self.manyState(), page: 0)
            XCTAssertEqual(s.state.slimeRaising(today: s.today).count, 5)
            XCTAssertEqual(s.state.slimeResidents(today: s.today).count, 6)
            return s
        }) { _ in RootView() }
        try RoomShot.pair("Room-Shelf-Many-Bottom", make: { try RoomShot.store(self.manyState(), page: 0) },
                          prepare: { root in RoomShot.scrollWall(in: root, to: nil) }) { _ in RootView() }
    }

    func testShelfFull() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        try RoomShot.pair("Room-Shelf-Full", settle: 3, make: {
            let s: Store = try self.fullStore()
            XCTAssertTrue(Purchases.shared.can(.decor))
            XCTAssertNotNil(s.state.farmArrangement(full: true))
            return s
        }) { _ in RootView() }
        #endif
    }

    func testShelfSE() throws {
        try RoomShot.pair("Room-Shelf-SE", size: RoomShot.se, make: {
            try RoomShot.store(self.shelfState(), page: 0)
        }) { _ in RootView() }
    }

    // MARK: 地板上的入口

    /// 抽屜（設定）與成就貼紙的入口在架子牆的地板上。資料裡拿到的成就要有 3 張以上，小櫃門才貼得滿
    func testShelfEntry() throws {
        try RoomShot.pair("Room-Shelf-Entry", make: { try self.entryStore() }) { _ in RootView() }
    }

    func testShelfEntrySE() throws {
        try RoomShot.pair("Room-Shelf-Entry-SE", size: RoomShot.se, make: { try self.entryStore() }) { _ in RootView() }
    }

    private func entryStore() throws -> Store {
        let s: Store = try RoomShot.store(self.shelfState(), page: 0)
        let ids: [String] = RoomRule.doorStickers(unlocked: s.achievements.unlocked, limit: RoomRule.shelfDoorSlots)
        XCTAssertFalse(ids.isEmpty, "示範資料一張成就都沒有，小櫃門會是空的")
        XCTAssertFalse(RoomState.shared.drawerOpen)
        return s
    }

    // MARK: 帽架那面牆、紙箱

    /// 沒買：玩得到的 4 件拿到的照常、沒拿到的畫淡寫怎麼拿，其餘 4 件名字下面寫「完整版」（Core/WearRule.swift）
    func testOutfitWall() throws {
        try RoomShot.pair("Room-Shelf-OutfitWall", settle: 3, make: {
            try RoomShot.store(ShotData.slimeNow(), page: 0)
        }) { s in
            RootView().fullScreenCover(isPresented: .constant(true)) {
                OutfitWall(habitID: ShotData.writeID, onDone: {}).environment(s)
            }
        }
    }

    func testOutfitWallFull() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        try RoomShot.pair("Room-Shelf-OutfitWall-Full", settle: 3, make: {
            let s: Store = try RoomShot.store(ShotData.slimeNow(), page: 0)
            s.setOutfit(ShotData.writeID, to: SlimeOutfit(hat: "hat-knit", head: "head-star", face: "face-glasses"))
            return s
        }) { s in
            RootView().fullScreenCover(isPresented: .constant(true)) {
                OutfitWall(habitID: ShotData.writeID, onDone: {}).environment(s)
            }
        }
        #endif
    }

    func testBox() throws {
        try RoomShot.pair("Room-Shelf-Box", settle: 3, make: {
            let s: Store = try RoomShot.store(self.shelfState(), page: 0)
            XCTAssertEqual(s.state.queue.count, 3)
            XCTAssertEqual(s.state.unfinished.count, 1)
            return s
        }) { s in
            RootView().sheet(isPresented: .constant(true)) {
                BoxSheet(onAdd: {}).environment(s)
            }
        }
    }
}
