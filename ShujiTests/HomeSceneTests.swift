import XCTest
import UIKit
@testable import Shuji

final class HomeSceneTests: XCTestCase {
    /// 一週一扇：星期一換，十週輪一圈
    func testViewChangesOnMonday() {
        let monday = DayKey(year: 2026, month: 12, day: 21)
        XCTAssertEqual(monday.weekday, 1)
        let view = HomeView.of(monday)
        for i in 1..<7 { XCTAssertEqual(HomeView.of(monday.adding(i)), view) }
        XCTAssertNotEqual(HomeView.of(monday.adding(-1)), view)
        XCTAssertNotEqual(HomeView.of(monday.adding(7)), view)
        XCTAssertEqual(HomeView.of(monday.adding(70)), view)
        XCTAssertEqual(Set((0..<10).map { HomeView.of(monday.adding($0 * 7)) }).count, 10)
    }

    /// 今天畫哪一扇：每週輪的、自己挑的、沒買、已經出門
    func testShownView() throws {
        let day = DayKey(year: 2026, month: 12, day: 23)
        let auto: HomeView = HomeView.of(day)
        let mine: HomeView = try XCTUnwrap(HomeView.allCases.first { $0 != auto })
        XCTAssertEqual(HomeView.shown(day, picked: nil, full: false, out: nil), auto)
        XCTAssertEqual(HomeView.shown(day, picked: nil, full: true, out: nil), auto, "買了沒挑也是每週換")
        XCTAssertEqual(HomeView.shown(day, picked: mine.rawValue, full: true, out: nil), mine)
        XCTAssertEqual(HomeView.shown(day, picked: mine.rawValue, full: false, out: nil), auto, "沒買、退款不套用")
        XCTAssertEqual(HomeView.shown(day, picked: "Nowhere", full: true, out: nil), auto, "認不得就每週換")

        let spot: HomeSpot = try XCTUnwrap(HomeSpot.of(auto).first)
        XCTAssertEqual(HomeView.shown(day, picked: mine.rawValue, full: true, out: spot), auto, "出門了就照牠在的那扇")
        XCTAssertEqual(HomeView.shown(day.adding(1), picked: mine.rawValue, full: true, out: nil), mine, "明天才換")
        let far: HomeSpot = try XCTUnwrap(HomeSpot.of(mine).first)
        XCTAssertEqual(HomeView.shown(day, picked: nil, full: false, out: far), mine)
    }

    /// 舊存檔沒有 homeView 讀得回來；選過的存得進去、清掉就整個鍵不寫
    func testSettingsHomeViewDecodes() throws {
        let old: Settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"sound":false,"reviewDay":3}"#.utf8))
        XCTAssertNil(old.homeView)
        XCTAssertFalse(old.sound)
        XCTAssertEqual(old.reviewDay, 3)

        var state = AppState()
        state.settings.homeView = HomeView.jingyu.rawValue
        let back: AppState = try JSONDecoder().decode(AppState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(back.settings.homeView, "Jingyu")

        let odd: Settings = try JSONDecoder().decode(Settings.self, from: Data(#"{"homeView":7}"#.utf8))
        XCTAssertNil(odd.homeView, "壞掉的只丟這一欄")
        let plain: String = String(decoding: try JSONEncoder().encode(Settings()), as: UTF8.self)
        XCTAssertFalse(plain.contains("homeView"))
    }

    /// 圖和聲音都有包進 app
    func testAssetsExist() {
        let names = HomeView.allCases.map { "View-" + $0.rawValue }
            + ["Home-Frame", "Home-Sill", "Home-Front", "Home-Cloth", "Home-Candle", "Home-Jar", "Home-Bell", "Home-Books"]
        for name in names { XCTAssertNotNil(UIImage(named: name), name) }
        for i in 1...3 {
            XCTAssertNotNil(Bundle.main.url(forResource: "ai-press-wet-0\(i)", withExtension: "wav"))
            XCTAssertNotNil(Bundle.main.url(forResource: "ai-release-wet-0\(i)", withExtension: "wav"))
        }
    }
}
