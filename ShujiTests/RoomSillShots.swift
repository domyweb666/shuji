import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆・窗台那面牆的截圖（A 包，docs/房間三面牆-規格.md 第七節）。每張淺深各一（深色檔名多 -Dark）：
///   Room-Sill         今天還沒做：窗、窗框左上的便條、牠、蠟燭與果凍罐、木櫃上的成長條與長按鈕、地板
///   Room-Sill-Done    今天做了（完整版）：牠打盹講一句、蠟燭亮著、罐子多一滴、把手旁邊「開窗」、木櫃上「今天做了」
///   Room-Sill-Open    點了窗：窗開著、便條收起來、木櫃上 cream 字「往下拉，放手」
///   Room-Sill-Note    點便條：壓暗、便條大卡（改這個習慣／今天跳過／卡住了），分頁膠囊藏起來
///   Room-Sill-Egg     剛開始養、還是蛋：全都在，把手沒有「開窗」
///   Room-Sill-Empty   沒有在養的：蛋、木櫃上「現在沒有在養的」與「養一個」，沒有便條，罐空、蠟燭不亮
///   Room-Sill-Away    牠彈出去還在外面玩：窗開著、窗台空著，木櫃上「今天做了」
///   Room-Sill-Dug     畢業頁：木櫃上紙卡與「孵下一顆蛋」，下面露地板
///   Room-Sill-SE      iPhone SE（375×667）
///   Room-Sill-XXL     大字（xxLarge）
///   Room-Sill-Grow    成長條自己一張：蛋、差幾天、今天剛到、等畢業那幾種字，放在木櫃的木頭上（另有 -SE）
///   （今天剛好做到里程碑、條是滿的那一刻：ScreenshotTests 的 Fun-Learn）
/// 2026-12-27 起窗台不擺蠟燭、風鈴、地瓜罐（RoomRule.sillCandle／sillChime／sillJar 都關著），上面寫到的地方圖裡不會有；
/// 木櫃上、長按鈕的上面多一行成長條（SillGrow.swift），每一張都看得到（放手中、瞄準中除外）。
/// 2026-12-27 排法 A：木櫃縮成一條（只有成長條與長按排），抽屜與櫃門貼紙搬到架子牆（Room-Shelf 那幾張）；
/// 窗跟著變高，iPhone SE 的窗高 377，不再是矮窗：便條、把手照一般的排。
/// 拍法與資料用 RoomShotKit.swift 的 RoomShot、ScreenshotTests.swift 的 ShotData。
@MainActor
final class RoomSillShots: XCTestCase {
    /// 紫水晶養了 count 天（照 ScreenshotTests 的 funStore：三代那一份資料，只留最近幾天）。doneToday 再補今天那一筆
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

    /// SE、今天做了：把手在窗正中間，旁邊「開窗」小籤（2026-12-27 起 SE 不是矮窗了）
    func testSillSEDone() throws {
        try RoomShot.pair("Room-Sill-SE-Done", size: RoomShot.se, make: { try self.fedStore(days: 12, doneToday: true) }) { _ in
            RootView()
        }
    }

    /// 成長條的每一種字排成一張，底是木櫃的木頭。row 的寬照窗台上那一排（最寬 318）
    private func growSheet() -> some View {
        let list: [GrowStatus] = [
            GrowRule.status(nodes: 0, hat: 0, fedToday: false),
            GrowRule.status(nodes: 1, hat: 0, fedToday: true),
            GrowRule.status(nodes: 3, hat: 0, fedToday: true),
            GrowRule.status(nodes: 5, hat: 0, fedToday: false),
            GrowRule.status(nodes: 14, hat: 0, fedToday: true),
            GrowRule.status(nodes: 21, hat: 0, fedToday: true),
            GrowRule.status(nodes: 39, hat: 0, fedToday: false),
            GrowRule.status(nodes: 45, hat: 2, fedToday: false),
            GrowRule.status(nodes: 60, hat: 5, fedToday: true),
            GrowRule.status(nodes: 70, hat: 8, fedToday: true),
        ]
        return ZStack {
            Image("Home-Front").resizable().ignoresSafeArea()
            VStack(spacing: Sp.s3) {
                ForEach(Array(list.enumerated()), id: \.offset) { _, status in
                    SillGrowLine(status: status)
                        .frame(maxWidth: 318)
                }
            }
            .padding(.horizontal, Sz.screenMargin)
        }
    }

    func testSillGrow() throws {
        try RoomShot.pair("Room-Sill-Grow", make: { try RoomShot.store(ShotData.state()) }) { _ in
            self.growSheet()
        }
    }

    func testSillGrowSE() throws {
        try RoomShot.pair("Room-Sill-Grow-SE", size: RoomShot.se, make: { try RoomShot.store(ShotData.state()) }) { _ in
            self.growSheet()
        }
    }

    func testSillXXL() throws {
        try RoomShot.pair("Room-Sill-XXL", type: DynamicTypeSize.xxLarge,
                          make: { try RoomShot.store(ShotData.state()) }) { _ in RootView() }
    }
}
