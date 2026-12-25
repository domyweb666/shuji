import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 完整版 F 包的截圖：連續天數、年度回顧、季稽核（docs/完整版買斷-規格.md 第 7、8 項與季稽核）。
/// 拍法照 ScreenshotTests（402×874 的視窗、安全區上 62 下 34、drawHierarchy 存 PNG），只是今天可以自己給。
/// 只有設了環境變數 SHOT_DIR 才拍。買了沒有用測試區的「假裝買了完整版」切，所以要 Debug 建置。
///
/// 圖名：
///   Full-Streak(-Dark)、Full-Streak-Free          紀錄頁，大標下面「連著 11 天」；沒買的沒有那一行
///   Full-Settings(-Dark)、Full-Settings-Free      設定裡那張卡：顯示連續天數、看這一季、以前的回顧
///   Full-Year-Card(-Dark)、Full-Year-Card-Free    2026-12-25 的紀錄頁，最上面「你的 2026」
///   Full-Year-1…6(-Dark)                          年度回顧六頁
///   Full-Year-Share(-Dark)                        最後一頁「存成圖片」真的存出去的那張圖
///   Full-Season-More／Keep／Retime／Stop(-Dark)    季稽核四種結果
///   Full-Season-Entry、Full-Season-Entry-Free     牠的卡上的「看這一季」
@MainActor
final class FullFScreenshotTests: XCTestCase {
    private static let size = CGSize(width: 402, height: 874)
    private static let safe = EdgeInsets(top: 62, leading: 0, bottom: 34, trailing: 0)

    // MARK: 連續天數

    /// 共用資料今天也做了：11/17 到 11/28（11/22 跳過）連著 11 天
    func testStreakLine() throws {
        #if DEBUG
        try withFull(true) {
            for dark in [false, true] {
                let s = try makeStore(ShotData.state(doneToday: true), day: ShotData.today, page: 2)
                XCTAssertEqual(s.state.streak(today: s.today), 11)
                try shoot(dark ? "Full-Streak-Dark" : "Full-Streak", store: s, dark: dark) { RootView() }
            }
        }
        try withFull(false) {
            let s = try makeStore(ShotData.state(doneToday: true), day: ShotData.today, page: 2)
            try shoot("Full-Streak-Free", store: s) { RootView() }
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    /// 設定裡 F 包那張卡。資料是養滿 90 天、有 2025 年紀錄的那一份，三列都看得到
    func testSettingsRows() throws {
        #if DEBUG
        try withFull(true) {
            for dark in [false, true] {
                let s = try makeStore(FShot.year(), day: FShot.yearDay)
                XCTAssertEqual(s.state.pastReviewYears(today: s.today), [2025])
                try shoot(dark ? "Full-Settings-Dark" : "Full-Settings", store: s, dark: dark) { FShotSettings() }
            }
        }
        try withFull(false) {
            let s = try makeStore(FShot.year(), day: FShot.yearDay)
            try shoot("Full-Settings-Free", store: s) { FShotSettings() }
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    // MARK: 年度回顧

    /// 2026-12-25 的紀錄頁：最上面多一張「你的 2026」。沒買的右邊寫「完整版」
    func testYearCard() throws {
        #if DEBUG
        try withFull(true) {
            for dark in [false, true] {
                let s = try makeStore(FShot.year(), day: FShot.yearDay, page: 2)
                XCTAssertEqual(s.state.yearCard(today: s.today)?.year, 2026)
                try shoot(dark ? "Full-Year-Card-Dark" : "Full-Year-Card", store: s, dark: dark, top: true) { RootView() }
            }
        }
        try withFull(false) {
            let s = try makeStore(FShot.year(), day: FShot.yearDay, page: 2)
            try shoot("Full-Year-Card-Free", store: s, top: true) { RootView() }
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    /// 最後一頁「存成圖片」真的存出去的那張圖：叫 app 自己那一支 ImageRenderer 畫好，整張擺在畫面中間拍。
    /// 圖固定用淺色畫，所以深色那一張只有外面那圈底是深的，圖本身要跟淺色那張一樣。
    /// 上面那一排牠們要畫得出來；畫不出來（ImageRenderer 回 nil）這個測試會紅
    func testYearShare() throws {
        for dark in [false, true] {
            let s = try makeStore(FShot.year(), day: FShot.yearDay)
            let review: YearReview = try XCTUnwrap(s.state.yearCard(today: s.today))
            // 跟 YearReviewView.summaryLooks 同一個取法：這一年養過的，最多五隻
            let looks: [SlimeLook] = Array(review.slimes.compactMap { slime in
                s.state.slimeProfile(slime.id, today: s.today)?.look
            }.prefix(5))
            XCTAssertFalse(looks.isEmpty, "總表上面那一排沒有半隻")
            let image: UIImage = try XCTUnwrap(YearReviewView.shareImage(review: review, looks: looks), "分享圖沒畫出來")
            try shoot(dark ? "Full-Year-Share-Dark" : "Full-Year-Share", store: s, dark: dark) {
                ZStack {
                    Color(uiColor: .systemBackground).ignoresSafeArea()
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: YearReviewView.shareWidth)
                }
            }
        }
    }

    /// 六頁，淺深各一輪
    func testYearPages() throws {
        for dark in [false, true] {
            for i in 0..<YearReviewWords.captions.count {
                let s = try makeStore(FShot.year(), day: FShot.yearDay, page: 2)
                let review: YearReview = try XCTUnwrap(s.state.yearCard(today: s.today))
                try shoot("Full-Year-\(i + 1)" + (dark ? "-Dark" : ""), store: s, dark: dark) {
                    RootView().sheet(isPresented: .constant(true)) {
                        YearReviewView(review: review, start: i).environment(s)
                    }
                }
            }
        }
    }

    // MARK: 季稽核

    /// 四種結果，淺深各一張
    func testSeasonResults() throws {
        let cases: [(name: String, state: AppState)] = [
            ("More", FShot.season { $0 % 5 != 0 }),
            ("Keep", FShot.season { $0 % 3 != 0 }),
            ("Retime", FShot.seasonRetime()),
            ("Stop", FShot.season { $0 % 6 == 0 }),
        ]
        for item in cases {
            for dark in [false, true] {
                let s = try makeStore(item.state, day: ShotData.today)
                XCTAssertNotNil(s.state.seasonAudit(ShotData.writeID, today: s.today), item.name)
                try shoot("Full-Season-\(item.name)" + (dark ? "-Dark" : ""), store: s, dark: dark) {
                    RootView().sheet(isPresented: .constant(true)) {
                        SeasonAuditSheet(habitID: ShotData.writeID).environment(s)
                    }
                }
            }
        }
    }

    /// 四種結果真的各是一種
    func testSeasonShotDataAdvice() {
        let t = ShotData.today
        XCTAssertEqual(FShot.season { $0 % 5 != 0 }.seasonAudit(ShotData.writeID, today: t)?.advice, .more)
        XCTAssertEqual(FShot.season { $0 % 3 != 0 }.seasonAudit(ShotData.writeID, today: t)?.advice, .keep)
        XCTAssertEqual(FShot.seasonRetime().seasonAudit(ShotData.writeID, today: t)?.advice, .retime([2, 4]))
        XCTAssertEqual(FShot.season { $0 % 6 == 0 }.seasonAudit(ShotData.writeID, today: t)?.advice, .stop)
    }

    /// 牠的卡上的「看這一季」：買了的、沒買的（後面多「（完整版）」）
    func testSeasonEntry() throws {
        #if DEBUG
        for full in [true, false] {
            try withFull(full) {
                let s = try makeStore(FShot.season { $0 % 5 != 0 }, day: ShotData.today)
                let slime: SlimeProfile = try XCTUnwrap(s.state.slimeProfile(ShotData.writeID, today: s.today))
                try shoot(full ? "Full-Season-Entry" : "Full-Season-Entry-Free", store: s) {
                    RootView().sheet(isPresented: .constant(true)) {
                        SlimeCardSheet(slime: slime, onFamily: {}).environment(s)
                    }
                }
            }
        }
        #else
        throw XCTSkip("要 Debug 建置（用測試區的假裝買了完整版）")
        #endif
    }

    // MARK: 工具（照 ScreenshotTests，那邊的是 private）

    #if DEBUG
    /// 這一段當成買了／沒買，做完還原
    private func withFull(_ on: Bool, _ work: () throws -> Void) rethrows {
        let old: Bool = Purchases.shared.debugFull
        Purchases.shared.debugFull = on
        defer { Purchases.shared.debugFull = old }
        try work()
    }
    #endif

    private func shotDir() throws -> URL {
        let env = ProcessInfo.processInfo.environment["SHOT_DIR"] ?? ""
        guard !env.isEmpty else { throw XCTSkip("沒有 SHOT_DIR，不拍截圖") }
        let dir = URL(fileURLWithPath: env, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 今天固定在 day 的中午，不存檔、不寫備份
    private func makeStore(_ state: AppState, day: DayKey, page: Int = 1) throws -> Store {
        _ = try shotDir()
        var c = DateComponents()
        c.year = day.year; c.month = day.month; c.day = day.day; c.hour = 12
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

    /// top：拍之前把底下那一頁直向的捲動捲回最上面（只給紀錄頁那幾張用）
    private func shoot<V: View>(_ name: String, store: Store, dark: Bool = false, settle: TimeInterval = 1.5,
                                top: Bool = false, @ViewBuilder _ content: () -> V) throws {
        let dir = try shotDir()
        let host = UIHostingController(rootView: AnyView(
            content()
                .environment(store)
                .safeAreaPadding(FullFScreenshotTests.safe)
        ))
        host.safeAreaRegions = []
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let frame = CGRect(origin: .zero, size: FullFScreenshotTests.size)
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
        turnPage(store.page, in: host.view)
        spin(settle)
        // 拍之前再對一次：RootView 的 onAppear 比上面那一秒晚到的話，視窗會被改回設定的外觀（Full-Year-4-Dark 拍成淺色）
        if window.overrideUserInterfaceStyle != style || window.traitCollection.userInterfaceStyle != style {
            window.overrideUserInterfaceStyle = style
            spin(0.6)
        }
        // 直向的捲動回到最上面：同一頁每一張的起點一樣（Full-Year-Card-Free 比買了的那張往上捲了 36）
        if top, scrollToTop(in: host.view) { spin(0.3) }
        let format = UIGraphicsImageRendererFormat()
        let scale = window.traitCollection.displayScale
        format.scale = scale > 0 ? scale : 3
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(bounds: window.bounds, format: format)
        let image = renderer.image { _ in
            _ = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        let data: Data? = image.pngData()
        if host.presentedViewController != nil { host.dismiss(animated: false) }
        window.isHidden = true
        window.rootViewController = nil
        spin(0.3)
        let png = try XCTUnwrap(data, "\(name) 沒拍到")
        try png.write(to: dir.appendingPathComponent("\(name).png"), options: .atomic)
    }

    private func spin(_ seconds: TimeInterval) {
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    }

    /// 分頁是一條橫向 ScrollView（RootView.pager）：直接把那一頁捲進來
    private func turnPage(_ page: Int, in root: UIView) {
        guard let pager = findPager(in: root) else { return }
        let x = CGFloat(page) * pager.bounds.width
        if abs(pager.contentOffset.x - x) > 1 {
            pager.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        }
    }

    /// 被往下捲過的直向 ScrollView 捲回最上面。有動到回 true。
    /// 只動「比最上面還下面」的；本來就在最上面的不碰
    private func scrollToTop(in view: UIView) -> Bool {
        var moved: Bool = false
        if let v = view as? UIScrollView, v.contentSize.width <= v.bounds.width + 1 {
            let top: CGFloat = -v.adjustedContentInset.top
            if v.contentOffset.y > top + 0.5 {
                v.setContentOffset(CGPoint(x: v.contentOffset.x, y: top), animated: false)
                moved = true
            }
        }
        for sub in view.subviews {
            if scrollToTop(in: sub) { moved = true }
        }
        return moved
    }

    private func findPager(in view: UIView) -> UIScrollView? {
        if let v = view as? UIScrollView, v.bounds.width > 0, v.contentSize.width > v.bounds.width * 2.5 { return v }
        for sub in view.subviews {
            if let hit = findPager(in: sub) { return hit }
        }
        return nil
    }
}

/// 設定那一頁（標題列照 RootView 推進去時的樣子）
private struct FShotSettings: View {
    var body: some View {
        NavigationStack {
            RouteView(route: .settings)
                .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - 假資料

enum FShot {
    /// 年度回顧那幾張的今天
    static let yearDay = DayKey(year: 2026, month: 12, day: 25)

    /// 大家頁那一份（三隻畢業、一隻在養，2026 年 5 月起都有紀錄）接到 12/24：
    /// 每天寫作 11/28 之後接著做（12/10、12/18 跳過），加四張明信片和 2025 年 30 天的舊紀錄（給「以前的回顧」）
    static func year() -> AppState {
        var s = ShotData.slimeFarm()
        // 往前挪到 9/1 開始養：到 12/25 滿 90 天，設定裡才有「看這一季」（9、10 月沒紀錄的日子算漏掉）
        s.habit?.planted = DayKey(year: 2026, month: 9, day: 1)
        let zone = TimeZone.current.identifier
        var n = 0
        func add(_ kind: LogKind, _ day: DayKey, _ reason: String? = nil) {
            n += 1
            s.records.append(DayRecord(id: "rec-fshot-\(n)", habit: ShotData.writeID, kind: kind, day: day,
                                       at: nil, tz: zone, source: .hold, reason: reason))
        }
        var d = ShotData.today
        while d < yearDay {
            if d.month == 12 && (d.day == 10 || d.day == 18) {
                add(.leave, d, d.day == 10 ? "太累" : "旅行")
            } else {
                add(.done, d)
            }
            d = d.adding(1)
        }
        add(.leave, DayKey(year: 2026, month: 11, day: 1), "太累")
        // 2025 年的舊紀錄：掛在早睡那一隻上（牠 2026-05 才開始養，這裡只是要有那一年的天數）
        for i in 0..<30 {
            s.records.append(DayRecord(id: "rec-fshot-old-\(i)", habit: "hab-shot-sleep", kind: .done,
                                       day: DayKey(year: 2025, month: 10, day: 1).adding(i),
                                       at: nil, tz: zone, source: .hold))
        }
        let spots: [HomeSpot] = Array((HomeSpot.of(.daotian) + HomeSpot.of(.haibian)).prefix(4))
        for (i, spot) in spots.enumerated() {
            s.outings.append(Outing(habit: ShotData.writeID, day: DayKey(year: 2026, month: 12, day: 1 + i * 3),
                                    spot: spot.id, seen: true))
        }
        return s
    }

    /// 季稽核：每天寫作 120 天前開始養，最近 90 天照 rule 做（i 是幾天前，1 到 90）；更早的都做
    static func season(_ rule: (Int) -> Bool) -> AppState {
        var s = AppState()
        let t = ShotData.today
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "咖啡端上桌", planted: t.adding(-120),
                        id: ShotData.writeID, name: "每天寫作")
        for i in stride(from: 120, through: 1, by: -1) where i > 90 || rule(i) {
            s.records.append(DayRecord(id: "rec-season-\(i)", habit: ShotData.writeID, kind: .done,
                                       day: t.adding(-i), at: nil, tz: "Asia/Taipei", source: .hold))
        }
        return s
    }

    /// 換時機那一種：星期二、星期四全漏，其他日子再漏到一共 46 天
    static func seasonRetime() -> AppState {
        let t = ShotData.today
        var missed = Set<Int>()
        var extra: Int = 46
        for i in 1...90 {
            let w = t.adding(-i).weekday
            if w == 2 || w == 4 {
                missed.insert(i)
                extra -= 1
            }
        }
        for i in 1...90 where extra > 0 && !missed.contains(i) {
            missed.insert(i)
            extra -= 1
        }
        return season { !missed.contains($0) }
    }
}
