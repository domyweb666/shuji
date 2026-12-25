import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 顏色對比用 WCAG 2.x 相對亮度公式算（多米 iOS 開發準則 3-34）。
/// 改善項目第 10 項的每個數字：圖形、元件邊界 3:1，17pt 以下的字 4.5:1。色值一改就重跑。
/// @MainActor：ChipFlow、DayCountPicker、UnfitSheet 是 View，它們的 static 在主執行緒上
@MainActor
final class ContrastTests: XCTestCase {

    // MARK: 工具

    private func rgb(_ color: Color, _ style: UIUserInterfaceStyle) -> (r: Double, g: Double, b: Double) {
        let ui = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(ui.getRed(&r, green: &g, blue: &b, alpha: &a), "讀不出 RGB")
        return (Double(r), Double(g), Double(b))
    }

    private func luminance(_ color: Color, _ style: UIUserInterfaceStyle) -> Double {
        func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let c = rgb(color, style)
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }

    private func ratio(_ a: Color, _ b: Color, _ style: UIUserInterfaceStyle) -> Double {
        let x = luminance(a, style), y = luminance(b, style)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    private func assertHex(_ color: Color, _ style: UIUserInterfaceStyle, _ hex: UInt32,
                           file: StaticString = #filePath, line: UInt = #line) {
        let c = rgb(color, style)
        let want = (Double((hex >> 16) & 0xFF) / 255, Double((hex >> 8) & 0xFF) / 255, Double(hex & 0xFF) / 255)
        XCTAssertEqual(c.r, want.0, accuracy: 1.0 / 255, file: file, line: line)
        XCTAssertEqual(c.g, want.1, accuracy: 1.0 / 255, file: file, line: line)
        XCTAssertEqual(c.b, want.2, accuracy: 1.0 / 255, file: file, line: line)
    }

    private let light = Theme.gardenLight
    private let dark = Theme.gardenDark

    // MARK: 地瓜與土（A 版鬆土）

    func testLightPotatoStandsOutOnLooseSoil() {
        // 地瓜對鬆土 3.39、按著變 strong 時 4.55、外圈對鬆土 4.18
        XCTAssertGreaterThanOrEqual(ratio(light.potatoSkin, light.looseSoil, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.strong, light.looseSoil, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(light.ring, light.looseSoil, .light), 3)
    }

    func testDarkPotatoStandsOutOnSoil() {
        // 深色不畫鬆土：地瓜對深土 4.62、外圈 #AC9076 對深土 3.29、跳過／放手描邊 4.62
        XCTAssertGreaterThanOrEqual(ratio(dark.potatoSkin, dark.soil, .dark), 3)
        XCTAssertGreaterThanOrEqual(ratio(dark.ring, dark.soil, .dark), 3)
        XCTAssertGreaterThanOrEqual(ratio(dark.potatoOutline, dark.soil, .dark), 3)
    }

    func testGardenValues() {
        assertHex(light.looseSoil, .light, 0xE3C6A2)
        assertHex(light.ring, .light, 0x7A5232)
        assertHex(dark.ring, .dark, 0xAC9076)
        assertHex(dark.potatoOutline, .dark, 0xD7A3BB)
        assertHex(light.skipMark, .light, 0x94673F)
        assertHex(light.flowerPetalSmall, .light, 0xB97895)
        // 深色不畫鬆土：鬆土跟土同一個值
        assertHex(dark.looseSoil, .dark, 0x5A3D27)
        assertHex(dark.soil, .dark, 0x5A3D27)
        // 角色層代號值先照抄原本：地瓜皮、花瓣、花心
        assertHex(light.potatoSkin, .light, 0x8B5A71)
        assertHex(dark.potatoSkin, .dark, 0xD7A3BB)
        assertHex(light.flowerPetal, .light, 0xD9A7BD)
        assertHex(light.flowerCore, .light, 0x8B5A71)
        assertHex(dark.flowerCore, .dark, 0x74485D)
        // 舊名字 potatoRing 現在是細根與蒸氣，值沒變
        assertHex(Theme.potatoRing(.light), .light, 0xFFECD6)
        assertHex(Theme.potatoRing(.dark), .dark, 0xFFE2C4)
        assertHex(light.potatoRoot, .light, 0xFFECD6)
    }

    func testSmallMarksOnWhiteCard() {
        // 16pt 以下的小花 3.27、跳過空心圈 4.73（對紙卡，圖形 3:1）
        XCTAssertGreaterThanOrEqual(ratio(light.flowerPetalSmall, Theme.surface, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(light.skipMark, Theme.surface, .light), 3)
    }

    // MARK: 介面

    func testDisabledButtonTextReadable() {
        // 停用鈕：字 fg2（sub）、底 surfaceMuted（sunk），淺 5.21、深 8.02
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.surfaceMuted, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.surfaceMuted, .dark), 4.5)
    }

    func testInputBorderVisible() {
        // 輸入框邊對框底（紙）：淺 3.67、深 3.60
        assertHex(Theme.inputBorder, .light, 0x8F8073)
        assertHex(Theme.inputBorder, .dark, 0xA39DB2)
        XCTAssertGreaterThanOrEqual(ratio(Theme.inputBorder, Theme.surface, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.inputBorder, Theme.surface, .dark), 3)
    }

    func testSheetColors() {
        assertHex(Theme.sheetBackground, .light, 0xF2E7DC)
        assertHex(Theme.sheetBackground, .dark, 0x3B394A)
        assertHex(Theme.sheetInner, .light, 0xFFFAF3)
        assertHex(Theme.sheetInner, .dark, 0x474455)
        // 彈出卡的底現在跟頁底同一面牆；卡裡的紙要跟牆分得出來（淺 1.17:1、深 1.19:1）
        XCTAssertGreaterThan(ratio(Theme.paper, Theme.wall, .light), 1.1)
        XCTAssertGreaterThan(ratio(Theme.paper, Theme.wall, .dark), 1.1)
        // 卡裡格子上的字
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg, Theme.sheetInner, .dark), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.sheetInner, .dark), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.sheetBackground, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.sheetBackground, .dark), 4.5)
    }

    // MARK: 房間三面牆（docs/房間三面牆-規格.md 第六節，值照 gen.py 的 DAY／NIGHT）

    func testRoomColorValues() {
        assertHex(Theme.roomNote, .light, 0xFFF4D2)
        assertHex(Theme.roomNote, .dark, 0xE6D9B4)
        assertHex(Theme.roomNoteInk, .light, 0x2A211C)
        assertHex(Theme.roomNoteInk, .dark, 0x2A211C)
        assertHex(Theme.roomCork, .light, 0xD7B585)
        assertHex(Theme.roomCork, .dark, 0x7D6A63)
        assertHex(Theme.roomCorkLine, .light, 0xA9763F)
        assertHex(Theme.roomCorkLine, .dark, 0x55443F)
        assertHex(Theme.roomRail, .light, 0xC98F5A)
        assertHex(Theme.roomRail, .dark, 0x7A5F62)
        assertHex(Theme.roomBrass, .light, 0xE2B96A)
        assertHex(Theme.roomLine, .dark, 0x5A3A22)
    }

    func testRoomNoteReadable() {
        // 便條固定淺黃底深字：主字淺 14.35、深 11.22；次字淺 6.00、深 4.69
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertGreaterThanOrEqual(ratio(Theme.roomNoteInk, Theme.roomNote, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.roomNoteSub, Theme.roomNote, style), 4.5)
        }
    }

    func testRoomThingsStandOut() {
        // 紙箱上「收起來」那張籤 9.80；銅件的描邊對銅 5.52；草帽的描邊對帽簷 6.29、對帽頂 5.29
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomBoxLabel, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomBrass, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomStraw, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomStrawCrown, .light), 3)
        // 軟木板的框在淺色牆上 3.22；草帽沒編到的虛線在深色牆上 7.22
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomCorkLine, Theme.wall, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomStrawGhost, Theme.wall, .dark), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomStrawGhost, Theme.wall, .light), 3)
        // 「開窗」小籤、掛曆的翻頁鈕：深梅紫字在紙上
        XCTAssertGreaterThanOrEqual(ratio(Theme.strong, Theme.paper, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.strong, Theme.paper, .dark), 4.5)
        // 「新」：白字在梅紫上（淺 5.53）
        XCTAssertGreaterThanOrEqual(ratio(Theme.onAccent, Theme.accent, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.onAccent, Theme.accent, .dark), 4.5)
    }

    func testAccentColorAssetIsPlum() throws {
        // 系統確認框、選單打勾吃的是 AccentColor 資產，要跟 Theme.accent 同一個梅紫
        // 測試掛在 app 上跑（TEST_HOST），Bundle.main 就是 app
        let asset = try XCTUnwrap(UIColor(named: "AccentColor"))
        assertHex(Color(uiColor: asset), .light, 0x8B5A71)
        assertHex(Color(uiColor: asset), .dark, 0xD7A3BB)
    }

    // MARK: 觸控與撥號

    func testTapRowsSpacing() {
        // 籤 34、可點 44：列距 2，兩列的籤看起來隔 12
        XCTAssertEqual(ChipFlow.rowSpacing + (Sz.touch - Sz.pickerHeight), Sp.s3)
        // 天數鈕 36、可點 44：列距 4，看起來隔 12
        XCTAssertEqual(DayCountPicker.rowSpacing + (Sz.touch - Sz.buttonCompact), Sp.s3)
        XCTAssertGreaterThanOrEqual(ChipFlow.rowSpacing, 0)
        XCTAssertGreaterThanOrEqual(DayCountPicker.rowSpacing, 0)
    }

    func testHotlineTelURL() {
        XCTAssertEqual(UnfitSheet.telURL("1925")?.absoluteString, "tel:1925")
        XCTAssertEqual(UnfitSheet.telURL("0800-63-63-63")?.absoluteString, "tel:0800636363")
        XCTAssertNil(UnfitSheet.telURL("沒有號碼"))
    }
}
