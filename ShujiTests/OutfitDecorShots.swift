import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 完整版第 4、5 項的截圖：換裝頁、戴滿三格的牠在今天頁、大家頁佈置中與佈置完。
/// 拍法跟 ScreenshotTests 一樣（402×874 的視窗、設了 SHOT_DIR 才拍），資料用那邊的 ShotData。
/// 「買了」用測試區的假裝買了（Purchases.shared.debugFull），只有 Debug 建置有。
///
/// 圖名對照：
///   Outfit-Sheet(-Dark)          換裝頁，沒買：玩得到的 4 件拿到的照常、沒拿到的畫淡寫「第 21 天拿到」，其餘 4 件下面寫「完整版」
///   Outfit-Sheet-Full(-Dark)     換裝頁，買了：毛線帽、星星髮夾、圓眼鏡三格都選著
///   Outfit-Today(-Dark)          今天頁，牠戴滿三格
///   Outfit-Card                  牠的卡：多一顆「換裝」
///   Farm-Arrange(-Bottom)        大家頁佈置中：上半（架子、虛線格）、捲到底（托盤）
///   Farm-Arranged(-Dark)         佈置完的大家頁：兩隻在養的換了位子、架上擺了東西
///   Farm-Arranged-Free           同一份存檔但沒買（退款）：照原本自動排，沒有擺東西的架子
@MainActor
final class OutfitDecorShots: XCTestCase {
    private static let size = CGSize(width: 402, height: 874)
    private static let safe = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)

    private static let fullSet = SlimeOutfit(hat: "hat-knit", head: "head-star", face: "face-glasses")

    // MARK: 換裝

    func testOutfitSheetFree() throws {
        for dark in [false, true] {
            let s = try makeStore(ShotData.slimeNow())
            XCTAssertFalse(Purchases.shared.can(.outfit))
            try shoot(dark ? "Outfit-Sheet-Dark" : "Outfit-Sheet", store: s, dark: dark, settle: 3) {
                RootView().sheet(isPresented: .constant(true)) {
                    OutfitSheet(habitID: ShotData.writeID, onDone: {}).environment(s)
                }
            }
        }
    }

    func testOutfitSheetFull() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        for dark in [false, true] {
            let s = try makeStore(ShotData.slimeNow())
            s.setOutfit(ShotData.writeID, to: OutfitDecorShots.fullSet)
            let look: SlimeLook = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today)).look
            XCTAssertEqual(look.worn(full: true), OutfitDecorShots.fullSet)
            try shoot(dark ? "Outfit-Sheet-Full-Dark" : "Outfit-Sheet-Full", store: s, dark: dark, settle: 3) {
                RootView().sheet(isPresented: .constant(true)) {
                    OutfitSheet(habitID: ShotData.writeID, onDone: {}).environment(s)
                }
            }
        }
        #endif
    }

    /// 今天頁：牠戴著毛線帽、星星髮夾（別在帽子上）、圓眼鏡。帽子不能被窗框或上面的字切到
    func testOutfitToday() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        for dark in [false, true] {
            let s = try makeStore(ShotData.slimeNow())
            s.setOutfit(ShotData.writeID, to: OutfitDecorShots.fullSet)
            try shoot(dark ? "Outfit-Today-Dark" : "Outfit-Today", store: s, dark: dark, settle: 3) { RootView() }
        }
        let s = try makeStore(ShotData.slimeNow())
        s.setOutfit(ShotData.writeID, to: SlimeOutfit(hat: "hat-chef", head: nil, face: "face-mustache"))
        let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
        try shoot("Outfit-Card", store: s, settle: 3) {
            RootView().sheet(isPresented: .constant(true)) { SlimeCardSheet(slime: slime, onFamily: {}).environment(s) }
        }
        #endif
    }

    // MARK: 佈置

    /// 大家頁全部都有的那一份，加上自己排的：在養的兩隻對調、架上擺四樣（第二層掛風鈴）、兩隻戴著東西
    private func arrangedState() -> AppState {
        var st: AppState = ShotData.slimeFarmAll()
        st.farmLayout = FarmLayout(order: [ShotData.stretchID, ShotData.writeID], decor: [
            FarmDecor(id: "decor-plant", source: .decor, item: "plant", slot: 0),
            FarmDecor(id: "decor-books", source: .decor, item: "books", slot: 1),
            FarmDecor(id: "decor-frame", source: .decor, item: "frame", slot: 2),
            FarmDecor(id: "decor-bell", source: .decor, item: "bell", slot: 4),
            FarmDecor(id: "decor-candle", source: .decor, item: "candle", slot: 5),
        ])
        return st
    }

    private func arrangedStore(page: Int) throws -> Store {
        let s = try makeStore(arrangedState(), page: page)
        s.setOutfit(ShotData.writeID, to: SlimeOutfit(hat: "hat-beret", head: nil, face: nil))
        if let graduate: String = s.state.slimeResidents(today: s.today).first?.id {
            s.setOutfit(graduate, to: SlimeOutfit(hat: nil, head: "head-star", face: "face-shades"))
        }
        return s
    }

    func testFarmArrange() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        let s = try arrangedStore(page: 0)
        try shoot("Farm-Arrange", store: s, settle: 3) { FarmView(paged: true, arranging: true) }
        try shoot("Farm-Arrange-Bottom", store: s, settle: 3, prepare: { root in self.scrollToBottom(in: root) }) {
            FarmView(paged: true, arranging: true)
        }
        #endif
    }

    func testFarmArranged() throws {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = true
        defer { Purchases.shared.debugFull = old }
        for dark in [false, true] {
            let s = try arrangedStore(page: 0)
            XCTAssertEqual(FarmView.arranged(s.state.slimeRaising(today: s.today), by: s.state.farmLayout).first?.id,
                           ShotData.stretchID)
            try shoot(dark ? "Farm-Arranged-Dark" : "Farm-Arranged", store: s, dark: dark, settle: 3) { RootView() }
        }
        #endif
    }

    /// 沒買（或退款）：擺好的留在存檔，畫面照自動排
    func testFarmArrangedFree() throws {
        let s = try makeStore(arrangedState(), page: 0)
        XCTAssertFalse(Purchases.shared.can(.decor))
        XCTAssertNotNil(s.state.farmLayout)
        XCTAssertNil(s.state.farmArrangement(full: Purchases.shared.can(.decor)))
        try shoot("Farm-Arranged-Free", store: s, settle: 3) { RootView() }
    }

    // MARK: 拍（照抄 ScreenshotTests 的做法，那邊的是 private）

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
                                prepare: (UIView) -> Void = { _ in },
                                @ViewBuilder _ content: () -> V) throws {
        let dir = try shotDir()
        let host = UIHostingController(rootView: AnyView(
            content()
                .environment(store)
                .safeAreaPadding(OutfitDecorShots.safe)
        ))
        host.safeAreaRegions = []
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let window = makeWindow()
        window.overrideUserInterfaceStyle = style
        window.rootViewController = host
        window.makeKeyAndVisible()
        spin(1.0)
        // RootView 出現時會照設定的外觀重設每個視窗，這裡再蓋回來
        window.overrideUserInterfaceStyle = style
        turnPage(store.page, in: host.view)
        prepare(host.view)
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
        let frame = CGRect(origin: .zero, size: OutfitDecorShots.size)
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

    private func scrollViews(in view: UIView, into list: inout [UIScrollView]) {
        if let v = view as? UIScrollView { list.append(v) }
        for sub in view.subviews { scrollViews(in: sub, into: &list) }
    }

    /// 分頁是一條橫向 ScrollView（RootView.pager），直接把那一頁捲進來。單獨掛一頁的時候找不到，就不動
    private func turnPage(_ page: Int, in root: UIView) {
        var all: [UIScrollView] = []
        scrollViews(in: root, into: &all)
        guard let pager = all.first(where: { $0.bounds.width > 0 && $0.contentSize.width > $0.bounds.width * 2.5 }) else {
            return
        }
        let x = CGFloat(page) * pager.bounds.width
        if abs(pager.contentOffset.x - x) > 1 {
            pager.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        }
    }

    /// 直向的那一條捲到最底
    private func scrollToBottom(in root: UIView) {
        var all: [UIScrollView] = []
        scrollViews(in: root, into: &all)
        for v in all where v.contentSize.height > v.bounds.height + 1 {
            let bottom = max(0, v.contentSize.height - v.bounds.height + v.adjustedContentInset.bottom)
            v.setContentOffset(CGPoint(x: 0, y: bottom), animated: false)
        }
    }
}
