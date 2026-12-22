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

    /// 農場：天空和每一種地的圖都在
    func testFarmAssetsExist() {
        for name in ["Farm-Sky"] + SlimeGround.allCases.map({ FarmPlot.art($0) }) {
            XCTAssertNotNil(UIImage(named: name), name)
        }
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
