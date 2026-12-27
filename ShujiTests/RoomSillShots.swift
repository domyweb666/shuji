import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆・窗台那面牆的截圖（A 包，docs/房間三面牆-規格.md 第七節）。每張淺深各一（深色檔名多 -Dark）：
///   Room-Sill         今天還沒做：窗、窗框左上的便條、牠、蠟燭與果凍罐、木櫃上的長按鈕、抽屜、櫃門貼紙、地板
///   Room-Sill-Done    今天做了（完整版）：牠打盹講一句、蠟燭亮著、罐子多一滴、把手旁邊「開窗」、木櫃上「今天做了」
///   Room-Sill-Open    點了窗：窗開著、便條收起來、木櫃上 cream 字「往下拉，放手」
///   Room-Sill-Note    點便條：壓暗、便條大卡（改這個習慣／今天跳過／卡住了），分頁膠囊藏起來
///   Room-Sill-Egg     剛開始養、還是蛋：全都在，把手沒有「開窗」
///   Room-Sill-Empty   沒有在養的：蛋、木櫃上「現在沒有在養的」與「養一個」，沒有便條，罐空、蠟燭不亮
///   Room-Sill-Away    牠彈出去還在外面玩：窗開著、窗台空著，木櫃上「今天做了」
///   Room-Sill-Dug     畢業頁：木櫃上紙卡與「孵下一顆蛋」，下面露地板
///   Room-Sill-SE      iPhone SE（375×667）
///   Room-Sill-XXL     大字（xxLarge）
/// 2026-12-27 起窗台不擺蠟燭、風鈴（RoomRule.sillCandle／sillChime 都關著），上面寫到蠟燭的地方圖裡不會有。
/// 拍法與資料用 RoomShotKit.swift 的 RoomShot、ScreenshotTests.swift 的 ShotData。
@MainActor
final class RoomSillShots: XCTestCase {
    /// 芋圓養了 count 天（照 ScreenshotTests 的 funStore：三代那一份資料，只留最近幾天）。doneToday 再補今天那一筆
    private func fedStore(days count: Int, doneToday: Bool) throws -> Store {
        var st: AppState = ShotData.slimeFamily()
        let first: DayKey = ShotData.today.adding(-count)
        st.records.removeAll { $0.habit == ShotData.writeID && $0.day < first }
        let s: Store = try RoomShot.store(st)
        if doneToday {
            s.state.records.append(DayRecord(id: "rec-room-sill-today", habit: ShotData.writeID, kind: .done,
                                             day: ShotData.today, at: nil, tz: TimeZone.current.identifier,
                                             source: .hold))
            _ = s.takeAsk()
        }
        return s
    }

    /// 這一段當成買了（或沒買）完整版，跑完改回來
    private func withFull(_ on: Bool, _ run: () throws -> Void) throws {
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = on
        defer { Purchases.shared.debugFull = old }
        try run()
    }

    func testSill() throws {
        try RoomShot.pair("Room-Sill", make: { try RoomShot.store(ShotData.state()) }) { _ in RootView() }
    }

    func testSillDone() throws {
        try withFull(true) {
            try RoomShot.pair("Room-Sill-Done", make: { try self.fedStore(days: 12, doneToday: true) }) { _ in
                RootView()
            }
        }
    }

    func testSillOpen() throws {
        try RoomShot.pair("Room-Sill-Open", make: { try self.fedStore(days: 12, doneToday: true) }) { _ in
            RootView().environment(\.slimeFunPreview, SlimeFunPreview.aim)
        }
    }

    func testSillNote() throws {
        try RoomShot.pair("Room-Sill-Note", make: { try RoomShot.store(ShotData.state()) },
                          prepare: { _ in RoomState.shared.noteOpen = true }) { _ in RootView() }
    }

    func testSillEgg() throws {
        try RoomShot.pair("Room-Sill-Egg", make: {
            var st = AppState()
            st.habit = Habit(floor: "打開檔案寫一句", trigger: "咖啡端上桌", planted: ShotData.today,
                             id: ShotData.writeID, name: "每天寫作")
            return try RoomShot.store(st)
        }) { _ in RootView() }
    }

    func testSillEmpty() throws {
        try RoomShot.pair("Room-Sill-Empty", make: {
            let s: Store = try RoomShot.store(ShotData.state())
            s.shelveHabit()
            s.dismissToast()
            return s
        }) { _ in RootView() }
    }

    func testSillAway() throws {
        try RoomShot.pair("Room-Sill-Away", make: {
            let s: Store = try self.fedStore(days: 12, doneToday: true)
            s.sendOut(ShotData.writeID, to: HomeSpot.of(s.homeView)[1])
            return s
        }) { _ in RootView() }
    }

    func testSillDug() throws {
        try RoomShot.pair("Room-Sill-Dug", make: {
            var st: AppState = ShotData.slimeFamily()
            let book: Potato = try XCTUnwrap(st.basket.first)
            st.habit = st.pastHabits.first { $0.id == book.habit }
            st.justDug = book
            return try RoomShot.store(st)
        }) { _ in RootView() }
    }

    func testSillSE() throws {
        try RoomShot.pair("Room-Sill-SE", size: RoomShot.se, make: { try RoomShot.store(ShotData.state()) }) { _ in
            RootView()
        }
    }

    /// SE、今天做了：把手在右邊窗框上，「開窗」小籤掛在把手下面
    func testSillSEDone() throws {
        try RoomShot.pair("Room-Sill-SE-Done", size: RoomShot.se, make: { try self.fedStore(days: 12, doneToday: true) }) { _ in
            RootView()
        }
    }

    func testSillXXL() throws {
        try RoomShot.pair("Room-Sill-XXL", type: DynamicTypeSize.xxLarge,
                          make: { try RoomShot.store(ShotData.state()) }) { _ in RootView() }
    }
}
