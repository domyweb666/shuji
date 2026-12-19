import XCTest

/// 暫時的：走一遍支援對話並截圖，不送出任何訊息（只檢查傳送鈕亮了，絕不按）
final class SupportShots: XCTestCase {
    private let app = XCUIApplication()
    private var mode = ""

    private func shot(_ name: String) {
        let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        item.name = "\(mode)-\(name)"
        item.lifetime = .keepAlways
        add(item)
    }

    private func element(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    func testLight() { walk("light", appearance: "light") }
    func testDark() { walk("dark", appearance: "dark") }
    func testLarge() { walk("large", appearance: "light", large: true) }

    private func walk(_ name: String, appearance: String, large: Bool = false) {
        continueAfterFailure = false
        mode = name
        app.launchArguments = ["-appearance", appearance, "-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_TW"]
        if large {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 60))
        sleep(4)
        shot("0-launch")

        // 今天頁往左滑一頁就是設定（從上面滑，不碰到中間按住記一節的鈕）
        let row = element("支援對話")
        for _ in 0 ..< 3 where !(row.exists && row.frame.minX >= 0 && row.frame.maxX <= app.frame.width) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.2))
                .press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.2)))
            sleep(2)
        }
        shot("0-settings-top")
        var tries = 0
        while !(row.exists && row.isHittable && row.frame.midY < app.frame.height * 0.7), tries < 25 {
            app.swipeUp(velocity: .slow)
            tries += 1
        }
        sleep(1)
        shot("1-settings")
        row.tap()
        sleep(4)
        shot("2-list")
        let new = element("回報新問題")
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        new.tap()
        sleep(2)
        shot("3-chat")
        let field = app.descendants(matching: .any)
            .matching(NSPredicate(format: "elementType IN {49, 52}")).firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        sleep(2)
        field.typeText("記好一節之後，今天頁的地瓜沒有變大\n第二行")
        sleep(1)
        shot("4-typing")
        XCTAssertTrue(element("傳送").isEnabled)
        XCTAssertTrue(element("附上截圖").exists)
        app.navigationBars.buttons.firstMatch.tap()
        sleep(3)
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        shot("5-list-back")
        app.navigationBars.buttons.firstMatch.tap()
        sleep(2)
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        shot("6-settings-back")
    }
}
