import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 健康 App 幫忙記（完整版第 6 項）的截圖：我的習慣頁那一列（沒買、買了選了走路）、選單、今天頁「牠自己吃了」，淺深色。
/// 拍法跟 ScreenshotTests 一樣（402×874 的視窗、設了 SHOT_DIR 才拍），工具照抄一份放在這裡，不動那個檔。
/// 圖名：Health-Row-Free、Health-Row-Steps、Health-Sheet、Health-Today，深色的後面加 -Dark。
@MainActor
final class HealthScreenshotTests: XCTestCase {
    /// 我的習慣頁：沒買，那一列右邊寫「完整版」
    func testHealthRowFree() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = false
        defer { Purchases.shared.debugFull = old }
        #endif
        for dark in [false, true] {
            let s = try makeStore(ShotData.state())
            try shoot(dark ? "Health-Row-Free-Dark" : "Health-Row-Free", store: s, dark: dark) { ShotHabitPage() }
        }
    }

    /// 我的習慣頁：買了，選了走路滿 8000 步
    func testHealthRowSteps() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        for dark in [false, true] {
            let s = try makeStore(linked())
            try shoot(dark ? "Health-Row-Steps-Dark" : "Health-Row-Steps", store: s, dark: dark) { ShotHabitPage() }
        }
        #else
        throw XCTSkip("只有 Debug 建置能假裝買了完整版")
        #endif
    }

    /// 選單：走路四個、睡覺三個，現在用的打勾，最下面可以關掉
    func testHealthSheet() throws {
        let link = HealthLink(kind: .steps, goal: 8000, since: ShotData.today)
        for dark in [false, true] {
            let s = try makeStore(linked())
            try shoot(dark ? "Health-Sheet-Dark" : "Health-Sheet", store: s, dark: dark) {
                ShotHabitPage().sheet(isPresented: .constant(true)) {
                    HealthLinkSheet(link: link, onChange: { _ in }).environment(s)
                }
            }
        }
    }

    /// 今天頁：今天這一顆是健康 App 記的，木櫃上寫「牠自己吃了」，旁邊照樣有「出去玩」
    func testHealthToday() throws {
        for dark in [false, true] {
            var state: AppState = linked()
            state.records.append(DayRecord(id: "rec-shot-health", habit: ShotData.writeID, kind: .done, day: ShotData.today,
                                           at: nil, tz: "Asia/Taipei", source: .health))
            let s = try makeStore(state)
            try shoot(dark ? "Health-Today-Dark" : "Health-Today", store: s, dark: dark) { RootView() }
        }
    }

    /// 共用資料，現在這個習慣交給健康 App 記走路滿 8000 步
    private func linked() -> AppState {
        var state: AppState = ShotData.state()
        state.habit?.health = HealthLink(kind: .steps, goal: 8000, since: ShotData.today)
        return state
    }

    // MARK: 工具（照 ScreenshotTests）

    private func shotDir() throws -> URL {
        let env = ProcessInfo.processInfo.environment["SHOT_DIR"] ?? ""
        guard !env.isEmpty else { throw XCTSkip("沒有 SHOT_DIR，不拍截圖") }
        let dir = URL(fileURLWithPath: env, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 今天固定 2026-11-28 中午，不存檔、不寫備份
    private func makeStore(_ state: AppState, page: Int = 1) throws -> Store {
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
        s.page = page
        _ = s.takeAsk()
        return s
    }

    private func shoot<V: View>(_ name: String, store: Store, dark: Bool = false, settle: TimeInterval = 1.5,
                                @ViewBuilder _ content: () -> V) throws {
        let dir = try shotDir()
        let host = UIHostingController(rootView: AnyView(
            content()
                .environment(store)
                .safeAreaPadding(ScreenshotTests.safe)
        ))
        host.safeAreaRegions = []
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let window = makeWindow()
        window.overrideUserInterfaceStyle = style
        window.rootViewController = host
        window.makeKeyAndVisible()
        spin(1.0)
        window.overrideUserInterfaceStyle = style
        turnPage(store.page, in: host.view)
        spin(settle)
        let data = capture(window)
        if host.presentedViewController != nil { host.dismiss(animated: false) }
        window.isHidden = true
        window.rootViewController = nil
        spin(0.3)
        let png = try XCTUnwrap(data, "\(name) 沒拍到")
        try png.write(to: dir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func makeWindow() -> UIWindow {
        let frame = CGRect(origin: .zero, size: ScreenshotTests.size)
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: frame)
        window.frame = frame
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        return window
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    private func capture(_ window: UIWindow) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        let scale = window.traitCollection.displayScale
        format.scale = scale > 0 ? scale : 3
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        let image = renderer.image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        return image.pngData()
    }

    /// 分頁是一條橫向 ScrollView：還沒跟上的話直接把那一頁捲進來（今天頁那張要用）
    private func turnPage(_ page: Int, in root: UIView) {
        guard let pager = find(UIScrollView.self, in: root, where: { v in
            v.bounds.width > 0 && v.contentSize.width > v.bounds.width * 2.5
        }) else { return }
        let x = CGFloat(page) * pager.bounds.width
        if abs(pager.contentOffset.x - x) > 1 {
            pager.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        }
    }

    private func find<T: UIView>(_ type: T.Type, in view: UIView, where ok: (T) -> Bool) -> T? {
        if let v = view as? T, ok(v) { return v }
        for sub in view.subviews {
            if let hit = find(type, in: sub, where: ok) { return hit }
        }
        return nil
    }
}

/// 設定 → 我的習慣：標題列照 RootView 推進去時的樣子（小標題）
private struct ShotHabitPage: View {
    var body: some View {
        NavigationStack {
            RouteView(route: .sentence)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}
