import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆・月曆牆的截圖（C 包，docs/房間三面牆-規格.md 第七節）。拍法與資料用 RoomShotKit.swift 的 RoomShot、ScreenshotTests.swift 的 ShotData
/// （今天固定 2026-11-28；11 月做了 23 天、跳過 2 天、漏掉 2 天，看過 11/15、11/22 兩週的週報）。每一張都有 -Dark。
///   Room-Cal            掛曆正面：11 月，右上「這個月 23 天」；下面一疊信（最上面第 N 週）與空鉤子上剛起頭的草帽
///   Room-Cal-Charts     掛曆翻到分析：預估那一行、每週做了幾天、星期幾、幾點做、跳過原因、這個月跳過與漏掉
///   Room-Cal-SixRows    六列的月份：往前翻到 2026 年 8 月（1 號星期六），紙變高、信與草帽往下
///   Room-Cal-NoLetters  沒有信：一個信封寫「還沒有信」
///   Room-Cal-Letters    點一疊信：信的清單（三週週報）
///   Room-Cal-HatHalf    草帽編到一半（四問做過 4 次）
///   Room-Cal-HatDone    草帽編好了（三個訊號過了，跟畢業判定同一條）
///   Room-Cal-Empty      沒有在養的：空白的這個月、一行「現在沒有在養的」、空鉤子
///   Room-Cal-SE         iPhone SE（375×667）
@MainActor
final class RoomCalendarShots: XCTestCase {
    /// 月曆牆是第 2 頁
    private func store(_ state: AppState) throws -> Store {
        try RoomShot.store(state, page: 2)
    }

    func testCal() throws {
        try RoomShot.pair("Room-Cal", make: { try self.store(ShotData.state(second: true)) }) { _ in
            RootView()
        }
    }

    func testCharts() throws {
        try RoomShot.pair("Room-Cal-Charts", make: { try self.store(ShotData.state(second: true)) }) { _ in
            RootView()
                .environment(\.calShotStart, CalShotStart(charts: true))
        }
    }

    /// 2026 年 8 月：1 號是星期六，31 天要排六列
    func testSixRows() throws {
        var st: AppState = ShotData.state()
        let august = DayKey(year: 2026, month: 8, day: 1)
        st.habit?.planted = august
        for d in [1, 2, 3, 5, 6, 8, 9, 10, 12, 13, 15, 16, 17, 19, 20, 22, 23, 24, 26, 27, 29, 30, 31] {
            st.records.append(DayRecord(id: "rec-cal-aug-\(d)", habit: ShotData.writeID, kind: .done,
                                        day: DayKey(year: 2026, month: 8, day: d), at: nil, tz: "Asia/Taipei",
                                        source: .hold, reason: nil))
        }
        let month: MonthReport = try XCTUnwrap(st.monthReport(today: ShotData.today, back: 3))
        XCTAssertEqual(month.month, 8)
        XCTAssertEqual((month.lead + month.days.count + 6) / 7, 6, "8 月要排六列")
        let state: AppState = st
        try RoomShot.pair("Room-Cal-SixRows", make: { try self.store(state) }) { _ in
            RootView()
                .environment(\.calShotStart, CalShotStart(back: 3))
        }
    }

    func testNoLetters() throws {
        var st: AppState = ShotData.state()
        st.seen = []
        XCTAssertTrue(st.letters(today: ShotData.today).isEmpty)
        let state: AppState = st
        try RoomShot.pair("Room-Cal-NoLetters", make: { try self.store(state) }) { _ in
            RootView()
        }
    }

    /// 信的清單：三週週報
    func testLetters() throws {
        var st: AppState = ShotData.state()
        st.seen.append(ReportSeen(id: "seen-cal-0", habit: ShotData.writeID, week: DayKey(year: 2026, month: 11, day: 8),
                                  at: nil, tz: nil, from: "review"))
        XCTAssertEqual(st.letters(today: ShotData.today).count, 3)
        let state: AppState = st
        try RoomShot.pair("Room-Cal-Letters", settle: 2.0, make: { try self.store(state) }) { _ in
            RootView()
                .environment(\.calShotStart, CalShotStart(letters: true))
        }
    }

    /// 四問做過 4 次：8 步裡的 4 步
    func testHatHalf() throws {
        var st: AppState = ShotData.state()
        for i in 0..<4 {
            st.reviews.append(WeeklyReview(date: ShotData.today.adding(-27 + i * 7), scores: [3, 3, 3, 3],
                                           id: "rev-cal-half-\(i)", habit: ShotData.writeID))
        }
        XCTAssertEqual(st.hatProgress(today: ShotData.today) ?? -1, 0.5, accuracy: 0.0001)
        let state: AppState = st
        try RoomShot.pair("Room-Cal-HatHalf", make: { try self.store(state) }) { _ in
            RootView()
        }
    }

    /// 六次四問平穩、平均 5，壓力週也照做：編好了
    func testHatDone() throws {
        var st: AppState = ShotData.state()
        for i in 0..<6 {
            st.reviews.append(WeeklyReview(date: ShotData.today.adding(-35 + i * 7), scores: [5, 5, 5, 5],
                                           id: "rev-cal-done-\(i)", habit: ShotData.writeID))
        }
        st.marks.append(Mark(id: "mark-cal-pressure", habit: ShotData.writeID, kind: .pressureYes,
                             day: ShotData.today.adding(-3), at: nil, tz: nil))
        XCTAssertEqual(st.hatProgress(today: ShotData.today) ?? -1, 1, accuracy: 0.0001)
        let state: AppState = st
        try RoomShot.pair("Room-Cal-HatDone", make: { try self.store(state) }) { _ in
            RootView()
        }
    }

    /// 沒有在養的：收起唯一的那一個（從沒養過的話整個畫面是首次設定，拍不到這面牆）
    func testEmpty() throws {
        try RoomShot.pair("Room-Cal-Empty", make: {
            let s: Store = try self.store(ShotData.state())
            s.shelveHabit()
            s.dismissToast()
            XCTAssertNil(s.state.habit)
            return s
        }) { _ in
            RootView()
        }
    }

    func testSE() throws {
        try RoomShot.pair("Room-Cal-SE", size: RoomShot.se, make: { try self.store(ShotData.state(second: true)) }) { _ in
            RootView()
        }
    }
}
