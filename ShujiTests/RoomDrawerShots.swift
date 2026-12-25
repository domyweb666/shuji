import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆 D 包：抽屜（docs/房間三面牆-規格.md 第七節 D 列）。各有 -Dark：
///   Room-Drawer          木盤拉開，買了完整版（提醒 21:30、外觀、支援對話 1 則未讀、完整版「已購買」）
///   Room-Drawer-Free     沒買完整版的木盤（「完整版」右邊不寫字）
///   Room-Drawer-Remind   提醒那一頁
///   Room-Drawer-Look     外觀那一頁
///   Room-Drawer-Data     匯出還原那一頁
///   Room-Drawer-Support  支援對話那一頁
/// 拍法與資料用 RoomShotKit.swift 的 RoomShot。完整版用測試區的「假裝買了完整版」，所以要 Debug 建置。
@MainActor
final class RoomDrawerShots: XCTestCase {
    func testDrawer() throws {
        #if DEBUG
        let key: String = SupportChatSetup.unreadKey
        let old: Int = UserDefaults.standard.integer(forKey: key)
        UserDefaults.standard.set(1, forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }
        try withFull(true) {
            try shootTray("Room-Drawer")
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    func testDrawerFree() throws {
        #if DEBUG
        let key: String = SupportChatSetup.unreadKey
        let old: Int = UserDefaults.standard.integer(forKey: key)
        UserDefaults.standard.set(0, forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }
        try withFull(false) {
            try shootTray("Room-Drawer-Free")
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    func testDrawerRemind() throws {
        try shootPage("Room-Drawer-Remind", .remind)
    }

    func testDrawerLook() throws {
        try shootPage("Room-Drawer-Look", .look)
    }

    func testDrawerData() throws {
        try shootPage("Room-Drawer-Data", .data)
    }

    func testDrawerSupport() throws {
        try shootPage("Room-Drawer-Support", .support)
    }

    /// 五張紙卡各有名字與按鈕；抽屜的四頁與付費頁一張都沒少
    func testDrawerCards() {
        XCTAssertEqual(DrawerSheet.allCases.map(\.title), ["提醒", "外觀", "匯出還原", "支援對話", "完整版"])
    }

    // MARK: 工具

    /// 共用資料：今天做了，每天提醒開在 21:30（跟畫板 08 一樣）
    private func state() -> AppState {
        var s: AppState = ShotData.state(doneToday: true)
        s.settings.check = true
        s.settings.checkHour = 21
        s.settings.checkMinute = 30
        return s
    }

    /// 窗台那一頁，木盤拉開
    private func shootTray(_ name: String) throws {
        try RoomShot.pair(name, make: { try RoomShot.store(self.state()) },
                          prepare: { _ in RoomState.shared.drawerOpen = true }) { _ in
            RootView()
        }
    }

    /// 木盤拉開，上面再開一頁（跟 app 裡點紙卡開出來的是同一個 View）
    private func shootPage(_ name: String, _ which: DrawerSheet) throws {
        #if DEBUG
        try withFull(true) {
            try RoomShot.pair(name, make: { try RoomShot.store(self.state()) },
                              prepare: { _ in RoomState.shared.drawerOpen = true }) { s in
                RootView().sheet(isPresented: .constant(true)) {
                    DrawerPage(which: which, go: { _ in }, leave: {}).environment(s)
                }
            }
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    #if DEBUG
    private func withFull(_ on: Bool, _ work: () throws -> Void) rethrows {
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = on
        defer { Purchases.shared.debugFull = old }
        try work()
    }
    #endif
}
