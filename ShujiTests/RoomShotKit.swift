import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆的截圖共用工具（docs/房間三面牆-規格.md 第十節）。A～E 五包的截圖測試都用這個，不要各寫一份。
/// 拍法跟 ScreenshotTests 一樣：畫面掛在一個固定大小的視窗、跑一下 RunLoop、drawHierarchy 存 PNG。
/// 設了環境變數 SHOT_DIR 才拍（CI 用 TEST_RUNNER_SHOT_DIR 傳進來），沒設整組跳過；拍到的圖另外掛成測試附件。
/// 資料用 ScreenshotTests.swift 的 ShotData（今天固定 2026-11-28）。
///
/// 一張：`try RoomShot.shoot("Room-Sill", store: s) { RootView() }`
/// 淺深各一張（深色的檔名多 -Dark）：`try RoomShot.pair("Room-Sill", make: { try RoomShot.store(ShotData.state()) }) { _ in RootView() }`
/// SE：`size: RoomShot.se`；大字：`type: .accessibility1`（或 .xxLarge）
@MainActor
enum RoomShot {
    /// 畫布的尺寸（iPhone 16 Pro）與那台的安全區：上 62、下 34
    static let phone = CGSize(width: 402, height: 874)
    static let phoneSafe = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)
    /// iPhone SE（375×667）：上 20、下 0
    static let se = CGSize(width: 375, height: 667)
    static let seSafe = EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 0)

    /// 這個尺寸配哪一組安全區
    static func safe(for size: CGSize) -> EdgeInsets {
        size.height <= se.height ? seSafe : phoneSafe
    }

    /// 截圖放哪：讀 SHOT_DIR；沒設就整組跳過
    static func dir() throws -> URL {
        let env: String = ProcessInfo.processInfo.environment["SHOT_DIR"] ?? ""
        guard !env.isEmpty else { throw XCTSkip("沒有 SHOT_DIR，不拍截圖") }
        let url = URL(fileURLWithPath: env, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// 做一個不存檔的 Store。今天預設 2026-11-28 中午（ShotData.today）；要別天給 day。page：0 架子、1 窗台、2 月曆
    static func store(_ state: AppState, page: Int = 1, day: DayKey = ShotData.today) throws -> Store {
        _ = try dir()
        var c = DateComponents()
        c.year = day.year
        c.month = day.month
        c.day = day.day
        c.hour = 12
        let now: Date = try XCTUnwrap(Calendar.current.date(from: c))
        let s = Store(now: { now }, fileURL: nil, backupDir: nil)
        s.screenReaderOn = { false }
        s.state = state
        // 正式 app 打開時會補上史萊姆
        _ = s.state.ensureSlimes()
        // 直接塞的資料沒經過存檔，成就要自己對一次
        s.syncAchievements()
        // 塞資料那一下會跳「拿到新貼紙」那一條，截圖先收掉
        while s.achievements.banner != nil { s.achievements.dismissBanner() }
        s.page = page
        // 這次打開要自動問的那張先用掉，RootView 不會自己再跳一張
        _ = s.takeAsk()
        return s
    }

    /// 拍一張，存成 <name>.png 並掛成附件。
    /// - size：視窗多大（RoomShot.phone／RoomShot.se）；安全區照 safe(for:) 給
    /// - dark：深色；type：動態字級（nil 是預設的 large）
    /// - settle：掛上去之後等幾秒再拍；prepare：拍之前動一下畫面（捲動、點東西），拿得到整棵 UIView
    /// 開拍前會把 RoomState（抽屜、便條大卡）收起來；要拍開著的，在 prepare 裡打開
    static func shoot<V: View>(_ name: String, store: Store, size: CGSize = RoomShot.phone, dark: Bool = false,
                               type: DynamicTypeSize? = nil, settle: TimeInterval = 1.5,
                               prepare: (UIView) -> Void = { _ in },
                               @ViewBuilder _ content: () -> V) throws {
        let folder: URL = try dir()
        RoomState.shared.reset()
        let host = UIHostingController(rootView: AnyView(
            content()
                .environment(store)
                .environment(\.dynamicTypeSize, type ?? .large)
                .safeAreaPadding(safe(for: size))
        ))
        // 系統的安全區不算，改用上面 safeAreaPadding 給的
        host.safeAreaRegions = []
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let window: UIWindow = makeWindow(size)
        window.overrideUserInterfaceStyle = style
        window.rootViewController = host
        window.makeKeyAndVisible()
        spin(1.0)
        // RootView 出現時會照設定的外觀重設每個視窗，這裡再蓋回來
        window.overrideUserInterfaceStyle = style
        turnPage(store.page, in: host.view)
        prepare(host.view)
        spin(settle)
        let data: Data? = capture(window)
        if host.presentedViewController != nil { host.dismiss(animated: false) }
        window.isHidden = true
        window.rootViewController = nil
        RoomState.shared.reset()
        spin(0.3)
        let png: Data = try XCTUnwrap(data, "\(name) 沒拍到")
        try png.write(to: folder.appendingPathComponent("\(name).png"), options: .atomic)
        XCTContext.runActivity(named: name) { activity in
            let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            activity.add(attachment)
        }
    }

    /// 淺色、深色各拍一張（深色的檔名是 <name>-Dark）。每張都重新做一個 Store（make），兩張互不影響
    static func pair<V: View>(_ name: String, size: CGSize = RoomShot.phone, type: DynamicTypeSize? = nil,
                              settle: TimeInterval = 1.5, make: () throws -> Store,
                              prepare: (UIView) -> Void = { _ in },
                              @ViewBuilder _ content: (Store) -> V) throws {
        for dark in [false, true] {
            let s: Store = try make()
            try shoot(dark ? "\(name)-Dark" : name, store: s, size: size, dark: dark, type: type,
                      settle: settle, prepare: prepare) { content(s) }
        }
    }

    // MARK: 小工具

    static func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    /// 三面牆是一條橫向 ScrollView（RootView.pager）。scrollPosition 還沒跟上的話，直接把那一頁捲進來
    static func turnPage(_ page: Int, in root: UIView) {
        guard let pager: UIScrollView = find(UIScrollView.self, in: root, where: { v in
            v.bounds.width > 0 && v.contentSize.width > v.bounds.width * 2.5
        }) else { return }
        let x: CGFloat = CGFloat(page) * pager.bounds.width
        if abs(pager.contentOffset.x - x) > 1 {
            pager.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        }
    }

    /// 畫面上那面牆的直向捲動：捲到 y（nil 是捲到最底）。三面牆各有一條，只動看得到的那一條
    static func scrollWall(in root: UIView, to y: CGFloat?) {
        var all: [UIScrollView] = []
        collect(UIScrollView.self, in: root, into: &all)
        let width: CGFloat = root.bounds.width
        for v in all where v.contentSize.height > v.bounds.height + 1 {
            let mid: CGFloat = v.convert(v.bounds, to: nil).midX
            guard mid > 0, mid < width else { continue }
            let bottom: CGFloat = max(0, v.contentSize.height - v.bounds.height + v.adjustedContentInset.bottom)
            v.setContentOffset(CGPoint(x: 0, y: min(y ?? bottom, bottom)), animated: false)
        }
    }

    static func collect<T: UIView>(_ type: T.Type, in view: UIView, into list: inout [T]) {
        if let v = view as? T { list.append(v) }
        for sub in view.subviews { collect(type, in: sub, into: &list) }
    }

    static func find<T: UIView>(_ type: T.Type, in view: UIView, where ok: (T) -> Bool) -> T? {
        if let v = view as? T, ok(v) { return v }
        for sub in view.subviews {
            if let hit: T = find(type, in: sub, where: ok) { return hit }
        }
        return nil
    }

    /// 拍不到、或拍到的跟要的不一樣：寫一行到 _notes.txt，跟截圖一起上傳
    static func note(_ line: String) throws {
        let url: URL = try dir().appendingPathComponent("_notes.txt")
        let old: String = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try (old + line + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    private static func makeWindow(_ size: CGSize) -> UIWindow {
        let frame = CGRect(origin: .zero, size: size)
        let scene: UIWindowScene? = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window: UIWindow = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: frame)
        window.frame = frame
        // 蓋在 app 自己那個視窗上面
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        return window
    }

    private static func capture(_ window: UIWindow) -> Data? {
        let format = UIGraphicsImageRendererFormat()
        let scale: CGFloat = window.traitCollection.displayScale
        format.scale = scale > 0 ? scale : 3
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        let image: UIImage = renderer.image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        return image.pngData()
    }
}
