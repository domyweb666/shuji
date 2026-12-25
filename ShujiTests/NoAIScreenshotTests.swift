import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 2026-12-25 拿掉 AI 之後的新畫面：對答寫死版、範本（沒買與買了）、卡住時的三問。淺深色都拍。
/// 拍法跟 ScreenshotTests 一樣（402×874 的視窗、安全區上 62 下 34、設了 SHOT_DIR 才拍），
/// 那邊的工具是 private，這裡自己帶一份小的。第 1 步（選類別）在 ScreenshotTests 的 Talk-1。
///
/// 圖名：
///   Talk-2-Templates(-Dark)      第 2 步：這一類的範本（樣張每一類最多 2 個，都免費）
///   Talk-2-Own                   第 2 步按了「都不是，自己填」
///   Talk-3-Trigger               第 3 步：確認時間，範本帶的時機排第一個
///   Talk-4-Backup(-Dark)         第 4 步：確認備案，底部「都不是，自己填」「先不用」
///   Talk-5-Plan(-Dark)           第 5 步：開始養
///   Template-Free(-Dark)         範本頁，沒買：前 2 個能用，其餘只有標題、右邊寫「完整版」
///   Template-Locked(-Dark)       範本頁，沒買，捲到最下面：鎖著的那幾列與最後一個選項
///   Template-Full(-Dark)         範本頁，買了：全部能用
///   Template-Paywall(-Dark)      點了鎖著的範本開的付費頁（範本那一格排第一）
///   Sheet-StuckCheck(-Dark)      卡住時的三問，還沒選
///   Sheet-StuckCheck-Done(-Dark) 三題都選了，捲到最下面看三句建議
@MainActor
final class NoAIScreenshotTests: XCTestCase {
    private static let size = CGSize(width: 402, height: 874)
    private static let safe = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)

    // MARK: 對答寫死版

    func testTalkSteps() throws {
        let s = try makeStore(AppState())
        for dark in [false, true] {
            try shoot("Talk-2-Templates" + (dark ? "-Dark" : ""), store: s, dark: dark) { ShotTalk(model: talk(upTo: 2)) }
            try shoot("Talk-4-Backup" + (dark ? "-Dark" : ""), store: s, dark: dark) { ShotTalk(model: talk(upTo: 4)) }
            try shoot("Talk-5-Plan" + (dark ? "-Dark" : ""), store: s, dark: dark) { ShotTalk(model: talk(upTo: 5)) }
        }
        try shoot("Talk-3-Trigger", store: s) { ShotTalk(model: talk(upTo: 3)) }
        let own: TalkModel = talk(upTo: 2)
        own.typeOwn()
        try shoot("Talk-2-Own", store: s) { ShotTalk(model: own) }
    }

    /// 走到第幾步：2 選範本、3 確認時間、4 確認備案、5 開始養。用「讀與學」的第一個範本
    private func talk(upTo n: Int) -> TalkModel {
        let m = TalkModel()
        m.pickCategory(.learn)
        guard n > 2, let first = m.templateOptions.first else { return m }
        m.pickTemplate(first)
        guard n > 3 else { return m }
        m.pickTrigger(first.trigger)
        guard n > 4 else { return m }
        m.pickBackup(first.backup)
        return m
    }

    // MARK: 範本：沒買與買了

    /// 運動那一類的 8 個：前 2 個免費、後 6 個鎖著
    private func oneCategory() -> [HabitTemplate] {
        HabitTemplates.list(.exercise)
    }

    func testTemplatesFreeAndFull() throws {
        let s = try makeStore(ShotData.state())
        s.addingHabit = true
        for dark in [false, true] {
            let free = TalkModel(templates: oneCategory())
            free.pickCategory(.exercise)
            try shoot("Template-Free" + (dark ? "-Dark" : ""), store: s, dark: dark) {
                ShotTalk(model: free, firstTime: false, full: false)
            }
            let full = TalkModel(templates: oneCategory())
            full.pickCategory(.exercise)
            try shoot("Template-Full" + (dark ? "-Dark" : ""), store: s, dark: dark) {
                ShotTalk(model: full, firstTime: false, full: true)
            }
        }
    }

    /// 沒買，同一類捲到最下面：鎖著的那幾列長什麼樣，最後一個選項整個看得到
    func testTemplatesLocked() throws {
        let s = try makeStore(ShotData.state())
        s.addingHabit = true
        for dark in [false, true] {
            let free = TalkModel(templates: oneCategory())
            free.pickCategory(.exercise)
            try shoot("Template-Locked" + (dark ? "-Dark" : ""), store: s, dark: dark, scrollPageToBottom: true) {
                ShotTalk(model: free, firstTime: false, full: false)
            }
        }
    }

    /// 點了鎖著的範本：付費頁，範本那一格排第一
    func testTemplatePaywall() throws {
        for dark in [false, true] {
            let s = try makeStore(ShotData.state())
            try shoot("Template-Paywall" + (dark ? "-Dark" : ""), store: s, dark: dark) {
                RootView().sheet(isPresented: .constant(true)) { PaywallSheet(from: .templates).environment(s) }
            }
        }
    }

    // MARK: 卡住時的三問

    func testStuckCheck() throws {
        let picks: [Int: String] = [1: "放假那幾天沒有", 2: "累的日子做不到", 3: "手機"]
        XCTAssertTrue(StuckCheck.complete(picks))
        for dark in [false, true] {
            let s = try makeStore(ShotData.state())
            try shoot("Sheet-StuckCheck" + (dark ? "-Dark" : ""), store: s, dark: dark) {
                RootView().sheet(isPresented: .constant(true)) { DiagnoseSheet().environment(s) }
            }
            try shoot("Sheet-StuckCheck-Done" + (dark ? "-Dark" : ""), store: s, dark: dark, scrollSheetToBottom: true) {
                RootView().sheet(isPresented: .constant(true)) { DiagnoseSheet(picks: picks).environment(s) }
            }
        }
    }

    // MARK: 工具（照 ScreenshotTests 的做法）

    /// 截圖放哪：讀 SHOT_DIR；沒設就整組跳過（本機與一般測試不拍）
    private func shotDir() throws -> URL {
        let env = ProcessInfo.processInfo.environment["SHOT_DIR"] ?? ""
        guard !env.isEmpty else { throw XCTSkip("沒有 SHOT_DIR，不拍截圖") }
        let dir = URL(fileURLWithPath: env, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 今天固定 2026-11-28 中午，不存檔、不寫備份
    private func makeStore(_ state: AppState) throws -> Store {
        _ = try shotDir()
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = 28; c.hour = 12
        let now = try XCTUnwrap(Calendar.current.date(from: c))
        let s = Store(now: { now }, fileURL: nil, backupDir: nil)
        s.screenReaderOn = { false }
        s.state = state
        s.state.ensureSlimes()
        s.syncAchievements()
        while s.achievements.banner != nil { s.achievements.dismissBanner() }
        s.page = 1
        _ = s.takeAsk()
        return s
    }

    /// 掛上視窗、等畫完、存成 <name>.png。scrollSheetToBottom：彈出卡裡的內容比卡高，先捲到最下面
    private func shoot<V: View>(_ name: String, store: Store, dark: Bool = false, settle: TimeInterval = 1.5,
                                scrollSheetToBottom: Bool = false, scrollPageToBottom: Bool = false,
                                @ViewBuilder _ content: () -> V) throws {
        let dir = try shotDir()
        let host = UIHostingController(rootView: AnyView(
            content()
                .environment(store)
                .safeAreaPadding(NoAIScreenshotTests.safe)
        ))
        host.safeAreaRegions = []
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let frame = CGRect(origin: .zero, size: NoAIScreenshotTests.size)
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: frame)
        window.frame = frame
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        window.overrideUserInterfaceStyle = style
        window.rootViewController = host
        window.makeKeyAndVisible()
        spin(1.0)
        // RootView 出現時會照設定的外觀重設每個視窗，這裡再蓋回來
        window.overrideUserInterfaceStyle = style
        spin(settle)
        if scrollSheetToBottom, let sheet = host.presentedViewController?.view {
            var all: [UIScrollView] = []
            collect(in: sheet, into: &all)
            for v in all where v.contentSize.height > v.bounds.height + 1 {
                let bottom: CGFloat = max(0, v.contentSize.height - v.bounds.height + v.adjustedContentInset.bottom)
                v.setContentOffset(CGPoint(x: 0, y: bottom), animated: false)
            }
            spin(0.5)
        }
        if scrollPageToBottom, let page = host.view {
            var all: [UIScrollView] = []
            collect(in: page, into: &all)
            for v in all where v.contentSize.height > v.bounds.height + 1 {
                let bottom: CGFloat = max(0, v.contentSize.height - v.bounds.height + v.adjustedContentInset.bottom)
                v.setContentOffset(CGPoint(x: 0, y: bottom), animated: false)
            }
            spin(0.5)
        }
        let format = UIGraphicsImageRendererFormat()
        let scale = window.traitCollection.displayScale
        format.scale = scale > 0 ? scale : 3
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        let image = renderer.image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        if host.presentedViewController != nil { host.dismiss(animated: false) }
        window.isHidden = true
        window.rootViewController = nil
        spin(0.3)
        let png = try XCTUnwrap(image.pngData(), "\(name) 沒拍到")
        try png.write(to: dir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func collect(in view: UIView, into list: inout [UIScrollView]) {
        if let v = view as? UIScrollView { list.append(v) }
        for sub in view.subviews { collect(in: sub, into: &list) }
    }
}

/// 對答那一頁，model 由測試給。full：買了完整版沒（範本鎖不鎖）
private struct ShotTalk: View {
    var model: TalkModel
    var firstTime = true
    var full: Bool? = nil

    var body: some View {
        TalkView(model: model, firstTime: firstTime, full: full, onCancel: {}, onManual: {}, onRestore: {}, onDone: {})
            .background(Theme.canvas.ignoresSafeArea())
            .environment(\.domyBottomInset, Sp.s8)
            .tint(Theme.accent)
    }
}
