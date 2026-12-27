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
        // 地瓜對鬆土 4.49、按著變 strong 時 9.18、外圈對鬆土 4.18
        XCTAssertGreaterThanOrEqual(ratio(light.potatoSkin, light.looseSoil, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.strong, light.looseSoil, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(light.ring, light.looseSoil, .light), 3)
    }

    func testDarkPotatoStandsOutOnSoil() {
        // 深色不畫鬆土：地瓜對深土 4.17、外圈 #AC9076 對深土 3.29、跳過／放手描邊 4.17
        XCTAssertGreaterThanOrEqual(ratio(dark.potatoSkin, dark.soil, .dark), 3)
        XCTAssertGreaterThanOrEqual(ratio(dark.ring, dark.soil, .dark), 3)
        XCTAssertGreaterThanOrEqual(ratio(dark.potatoOutline, dark.soil, .dark), 3)
    }

    func testGardenValues() {
        assertHex(light.looseSoil, .light, 0xE3C6A2)
        assertHex(light.ring, .light, 0x7A5232)
        assertHex(dark.ring, .dark, 0xAC9076)
        assertHex(dark.potatoOutline, .dark, 0xC9A08C)
        assertHex(light.skipMark, .light, 0x94673F)
        assertHex(light.flowerPetalSmall, .light, 0x8F7A5C)
        // 深色不畫鬆土：鬆土跟土同一個值
        assertHex(dark.looseSoil, .dark, 0x5A3D27)
        assertHex(dark.soil, .dark, 0x5A3D27)
        // 角色層（畫風 1，2026-12-27）：地瓜皮壓暗成紅褐、花瓣米色、花心跟地瓜皮同色
        assertHex(light.potatoSkin, .light, 0x7A4A3A)
        assertHex(dark.potatoSkin, .dark, 0xC9A08C)
        assertHex(light.flowerPetal, .light, 0xD8CDB8)
        assertHex(light.flowerCore, .light, 0x7A4A3A)
        assertHex(dark.flowerCore, .dark, 0x5E3A2E)
        // 舊名字 potatoRing 現在是細根與蒸氣，值沒變
        assertHex(Theme.potatoRing(.light), .light, 0xFFECD6)
        assertHex(Theme.potatoRing(.dark), .dark, 0xFFE2C4)
        assertHex(light.potatoRoot, .light, 0xFFECD6)
    }

    func testSmallMarksOnWhiteCard() {
        // 16pt 以下的小花 3.19、跳過空心圈 3.81（對紙卡，圖形 3:1）
        XCTAssertGreaterThanOrEqual(ratio(light.flowerPetalSmall, Theme.surface, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(light.skipMark, Theme.surface, .light), 3)
    }

    // MARK: 介面

    func testDisabledButtonTextReadable() {
        // 停用鈕：字 fg2（sub）、底 surfaceMuted（sunk），淺 4.83、深 9.00
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.surfaceMuted, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.surfaceMuted, .dark), 4.5)
    }

    func testInputBorderVisible() {
        // 輸入框邊對框底（紙）：淺 3.79、深 3.82
        assertHex(Theme.inputBorder, .light, 0x777066)
        assertHex(Theme.inputBorder, .dark, 0x9C958B)
        XCTAssertGreaterThanOrEqual(ratio(Theme.inputBorder, Theme.surface, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.inputBorder, Theme.surface, .dark), 3)
    }

    func testSheetColors() {
        assertHex(Theme.sheetBackground, .light, 0xD6D0C5)
        assertHex(Theme.sheetBackground, .dark, 0x2E2C28)
        assertHex(Theme.sheetInner, .light, 0xE9E2D4)
        assertHex(Theme.sheetInner, .dark, 0x3D3A34)
        // 彈出卡的底現在跟頁底同一面牆；卡裡的紙要跟牆分得出來（淺 1.19:1、深 1.23:1）
        XCTAssertGreaterThan(ratio(Theme.paper, Theme.wall, .light), 1.1)
        XCTAssertGreaterThan(ratio(Theme.paper, Theme.wall, .dark), 1.1)
        // 卡裡格子上的字：主字對紙深 9.55、次字對紙深 6.76；次字對牆淺 4.64、深 8.32
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg, Theme.sheetInner, .dark), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.sheetInner, .dark), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.sheetBackground, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.fg2, Theme.sheetBackground, .dark), 4.5)
    }

    // MARK: 房間三面牆（docs/房間三面牆-規格.md 第六節；畫風 1 降彩後的值以 Theme.swift 為準）

    func testRoomColorValues() {
        assertHex(Theme.roomNote, .light, 0xECE6DA)
        assertHex(Theme.roomNote, .dark, 0xD8D1C4)
        assertHex(Theme.roomNoteInk, .light, 0x22201D)
        assertHex(Theme.roomNoteInk, .dark, 0x22201D)
        assertHex(Theme.roomCork, .light, 0xBDAA8C)
        assertHex(Theme.roomCork, .dark, 0x6E6253)
        assertHex(Theme.roomCorkLine, .light, 0x7A6048)
        assertHex(Theme.roomCorkLine, .dark, 0x453C33)
        assertHex(Theme.roomRail, .light, 0x4A3628)
        assertHex(Theme.roomRail, .dark, 0x6B5443)
        assertHex(Theme.roomBrass, .light, 0xC2A46A)
        assertHex(Theme.roomLine, .dark, 0x4A3628)
    }

    func testRoomNoteReadable() {
        // 便條固定淺底深字：主字淺 13.08、深 10.71；次字淺 5.73、深 4.69
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertGreaterThanOrEqual(ratio(Theme.roomNoteInk, Theme.roomNote, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.roomNoteSub, Theme.roomNote, style), 4.5)
        }
    }

    func testRoomThingsStandOut() {
        // 紙箱上「收起來」那張籤 10.93；銅件的描邊對銅 4.76；草帽的描邊對帽簷 6.13、對帽頂 5.13
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomBoxLabel, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomBrass, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomStraw, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomLine, Theme.roomStrawCrown, .light), 3)
        // 軟木板的框在淺色牆上 3.81；草帽沒編到的虛線在深色牆上 8.92、淺色牆上 7.40
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomCorkLine, Theme.wall, .light), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomStrawGhost, Theme.wall, .dark), 3)
        XCTAssertGreaterThanOrEqual(ratio(Theme.roomStrawGhost, Theme.wall, .light), 3)
        // 「開窗」小籤、掛曆的翻頁鈕：強調字在紙上（淺 11.62、深 8.17）
        XCTAssertGreaterThanOrEqual(ratio(Theme.strong, Theme.paper, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.strong, Theme.paper, .dark), 4.5)
        // 「新」：主色上的字（淺 11.18、深 9.96）
        XCTAssertGreaterThanOrEqual(ratio(Theme.onAccent, Theme.accent, .light), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(Theme.onAccent, Theme.accent, .dark), 4.5)
    }

    func testPageTabsReadable() {
        // 三面牆膠囊（畫風 1 的深底）：沒選到的字對膠囊底淺 9.01、深 10.18；選到的字對沙色 9.96；沙色那塊對膠囊底淺 9.96、深 11.26
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertGreaterThanOrEqual(ratio(Theme.tabInk, Theme.tabBar, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.tabOnInk, Theme.tabOn, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.tabOn, Theme.tabBar, style), 3)
        }
        assertHex(Theme.tabBar, .light, 0x22201D)
        assertHex(Theme.tabOn, .light, 0xD9C9A8)
    }

    func testMainTextReadable() {
        // 主字對牆淺 10.59、深 11.74，對紙淺 12.61、深 9.55；次字對紙淺 5.52、深 6.76；更淡的字對紙淺 4.74、深 5.34
        // 危險字對牆淺 4.68、深 6.96，對紙淺 5.57、深 5.66；停用對牆淺 3.19、深 4.49
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertGreaterThanOrEqual(ratio(Theme.ink, Theme.wall, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.ink, Theme.paper, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.sub, Theme.paper, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.faint, Theme.paper, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.danger, Theme.wall, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.danger, Theme.paper, style), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(Theme.disabled, Theme.wall, style), 3)
            // 長按進度的沙色上面壓主字：淺 9.96、深 6.45
            XCTAssertGreaterThanOrEqual(ratio(Theme.ink, Theme.soft, style), 4.5)
        }
    }

    func testAccentColorAssetIsWalnut() throws {
        // 系統確認框、選單打勾吃的是 AccentColor 資產，要跟 Theme.accent 同一個主色（淺色深胡桃、深色沙色）
        // 測試掛在 app 上跑（TEST_HOST），Bundle.main 就是 app
        let asset = try XCTUnwrap(UIColor(named: "AccentColor"))
        assertHex(Color(uiColor: asset), .light, 0x3A2E26)
        assertHex(Color(uiColor: asset), .dark, 0xD9C9A8)
        assertHex(Theme.accent, .light, 0x3A2E26)
        assertHex(Theme.accent, .dark, 0xD9C9A8)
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
