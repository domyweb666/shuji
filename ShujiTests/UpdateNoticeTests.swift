@testable import Shuji
import XCTest

/// 更新提示（Shuji/UpdateNotice/）：版本比較、一天查一次、同一版只提示一次、關掉不連網、查不到就安靜、「新功能」什麼時候跳。
/// 網路、時間、存檔都換成假的，不連 App Store
@MainActor
final class UpdateNoticeTests: XCTestCase {
    private let suite = "shuji.tests.updateNotice"

    /// 假的時間和網路
    @MainActor
    private final class Fake {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        var calls = 0
        var answer: Result<Data, Error> = .success(storeReply("2.4.0"))
    }

    private struct Offline: Error {}

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func defaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: suite))
    }

    /// 打開一次 app：存檔是同一份，其他都重來
    private func launch(
        _ fake: Fake, version: String = "2.3.0", entries: [WhatsNewEntry] = [], storeID: String = "6829151838"
    ) throws -> UpdateNotice {
        let config = UpdateNoticeConfig(
            bundleID: "org.domyweb.shuji", country: "tw", storeID: storeID, appName: "習慣史萊姆", version: version,
            keyPrefix: "test.update", seenKey: "test.seen"
        )
        return try UpdateNotice(config: config, entries: entries, defaults: defaults(), now: { fake.date }, load: { _ in
            fake.calls += 1
            return try fake.answer.get()
        })
    }

    // MARK: 版本比較

    func testComparesEachPartAsANumber() {
        XCTAssertEqual(AppVersion.compare("1.10", "1.9"), .orderedDescending)
        XCTAssertEqual(AppVersion.compare("1.2", "1.2.0"), .orderedSame)
        XCTAssertEqual(AppVersion.compare("1.2.1", "1.2"), .orderedDescending)
        XCTAssertEqual(AppVersion.compare("2.0", "1.99"), .orderedDescending)
        XCTAssertEqual(AppVersion.compare("1.9", "1.10"), .orderedAscending)
    }

    func testDoesNotCompareWhatIsNotANumber() {
        for bad in ["", "1.", ".1", "1..2", "1.2b", "v1.2", "1.-2", "1. 2", "１.2"] {
            XCTAssertNil(AppVersion.compare(bad, "1.0"), bad)
            XCTAssertNil(AppVersion.compare("1.0", bad), bad)
            XCTAssertFalse(AppVersion.isNewer(bad, than: "1.0"), bad)
        }
    }

    func testBumpsTheLastPart() {
        XCTAssertEqual(AppVersion.bumped("2.3.9"), "2.3.10")
        XCTAssertEqual(AppVersion.bumped("x"), "x")
    }

    // MARK: 查詢

    func testAsksForThisAppInTaiwan() {
        let request = UpdateLookup.request(bundleID: "org.domyweb.shuji", country: "tw")
        XCTAssertEqual(request?.url?.absoluteString, "https://itunes.apple.com/lookup?bundleId=org.domyweb.shuji&country=tw")
        XCTAssertEqual(request?.timeoutInterval, 10)
    }

    func testReadsTheStorePageOnlyFromApple() {
        let fallback = URL(string: "https://apps.apple.com/tw/app/id123")
        let good = "https://apps.apple.com/tw/app/shuji/id123?uo=4"
        XCTAssertEqual(page(good), URL(string: good))
        XCTAssertEqual(page("http://apps.apple.com/tw/app/id9"), fallback) // 不是 https
        XCTAssertEqual(page("https://apps.apple.com.example.com/app/id9"), fallback) // 別人的網域
        XCTAssertEqual(page("itms-apps://apps.apple.com/app/id9"), fallback)
    }

    private func page(_ link: String) -> URL? {
        let data = Data(#"{"resultCount":1,"results":[{"version":"2.4.0","trackViewUrl":"\#(link)","trackId":123}]}"#.utf8)
        return UpdateLookup.parse(data, country: "tw")?.page
    }

    func testUnusableRepliesMeanNothingNew() async throws {
        let replies = [
            #"{"resultCount":0,"results":[]}"#,
            #"{"resultCount":1,"results":[]}"#,
            #"{"resultCount":1,"results":[{"version":"2.4.0"}]}"#, // 沒有頁面可以去
            #"{"resultCount":1,"results":[{"version":"beta","trackId":123}]}"#,
            "<html>不是 JSON</html>",
            "",
        ]
        let fake = Fake()
        for reply in replies {
            fake.answer = .success(Data(reply.utf8))
            fake.date += 86400 // 隔天，才會真的去查
            let notice = try launch(fake)
            await notice.checkOnLaunch()
            XCTAssertNil(notice.found, reply)
        }
        XCTAssertEqual(fake.calls, replies.count)
    }

    // MARK: 一天一次、一版一次、開關

    func testChecksOnceADayEvenWhenItFails() async throws {
        let fake = Fake()
        fake.answer = .failure(Offline())
        let first = try launch(fake)
        await first.checkOnLaunch()
        XCTAssertNil(first.found)
        XCTAssertEqual(fake.calls, 1)

        fake.answer = .success(storeReply("2.4.0"))
        let second = try launch(fake) // 同一天再打開：失敗也算查過
        await second.checkOnLaunch()
        XCTAssertNil(second.found)
        XCTAssertEqual(fake.calls, 1)

        fake.date += 86400
        let third = try launch(fake)
        await third.checkOnLaunch()
        XCTAssertEqual(third.found?.version, "2.4.0")
        XCTAssertEqual(fake.calls, 2)
    }

    func testDayFollowsThePhoneTimeZone() throws {
        let date = Date(timeIntervalSince1970: 1_797_699_600) // 2026-12-19 17:00 UTC＝台北 12-20 01:00
        XCTAssertEqual(try UpdateDay.stamp(date, zone: XCTUnwrap(TimeZone(identifier: "UTC"))), "2026-12-19")
        XCTAssertEqual(try UpdateDay.stamp(date, zone: XCTUnwrap(TimeZone(identifier: "Asia/Taipei"))), "2026-12-20")
    }

    func testSameVersionPromptsOnceAndANewerOneAgain() async throws {
        let fake = Fake()
        let first = try launch(fake)
        await first.checkOnLaunch()
        try first.shown(XCTUnwrap(first.found))
        first.dismiss()
        XCTAssertNil(first.found)

        fake.date += 86400
        let second = try launch(fake)
        await second.checkOnLaunch()
        XCTAssertNil(second.found)

        fake.date += 86400
        fake.answer = .success(storeReply("2.4.1"))
        let third = try launch(fake)
        await third.checkOnLaunch()
        XCTAssertEqual(third.found?.version, "2.4.1")
        XCTAssertEqual(fake.calls, 3)
    }

    func testSameOrOlderStoreVersionStaysQuiet() async throws {
        let fake = Fake()
        for version in ["2.3.0", "2.3", "2.2.9"] {
            fake.answer = .success(storeReply(version))
            fake.date += 86400
            let notice = try launch(fake)
            await notice.checkOnLaunch()
            XCTAssertNil(notice.found, version)
        }
        XCTAssertEqual(fake.calls, 3)
    }

    func testSwitchedOffNeverAsks() async throws {
        let fake = Fake()
        let first = try launch(fake)
        XCTAssertTrue(first.enabled) // 預設開
        first.setEnabled(false)

        let second = try launch(fake)
        XCTAssertFalse(second.enabled)
        await second.checkOnLaunch()
        XCTAssertEqual(fake.calls, 0)
        XCTAssertNil(second.found)
    }

    func testTurningOffTakesThePromptAway() async throws {
        let notice = try launch(Fake())
        await notice.checkOnLaunch()
        XCTAssertNotNil(notice.found)
        notice.setEnabled(false)
        XCTAssertNil(notice.found)
    }

    func testPretendUpdateIsNotRemembered() async throws {
        let fake = Fake()
        fake.answer = .success(storeReply("2.3.1"))
        let first = try launch(fake)
        first.pretendUpdate()
        let shown = try XCTUnwrap(first.found)
        XCTAssertEqual(shown.version, "2.3.1")
        XCTAssertEqual(fake.calls, 0)
        first.shown(shown)

        let second = try launch(fake) // 真的出 2.3.1 時照樣要跳
        await second.checkOnLaunch()
        XCTAssertEqual(second.found?.version, "2.3.1")
    }

    /// 習慣史萊姆還沒上架、沒有數字 ID：測試鈕照樣要有地方去（App Store 首頁），不能組出壞網址
    func testPretendUpdateWithoutAStoreIDOpensTheStoreFront() throws {
        let unlisted = try launch(Fake(), storeID: "")
        unlisted.pretendUpdate()
        XCTAssertEqual(unlisted.found?.page, URL(string: "https://apps.apple.com/tw"))

        let listed = try launch(Fake())
        listed.pretendUpdate()
        XCTAssertEqual(listed.found?.page, URL(string: "https://apps.apple.com/tw/app/id6829151838"))
    }

    // MARK: 新功能

    private let news = [WhatsNewEntry(version: "2.3.0", points: ["一句"]), WhatsNewEntry(version: "2.2.0", points: ["舊的"])]

    func testFreshInstallOnlyRemembers() throws {
        let first = try launch(Fake(), entries: news)
        first.opened(freshInstall: true, canShow: true)
        XCTAssertNil(first.whatsNew)
        XCTAssertEqual(try defaults().string(forKey: "test.seen"), "2.3.0")

        let second = try launch(Fake(), entries: news)
        second.opened(freshInstall: false, canShow: true)
        XCTAssertNil(second.whatsNew)
    }

    func testExistingUserSeesItOnce() throws {
        let first = try launch(Fake(), entries: news) // 沒有紀錄，但不是剛裝好
        first.opened(freshInstall: false, canShow: true)
        XCTAssertEqual(first.whatsNew, news[0])

        let second = try launch(Fake(), entries: news)
        second.opened(freshInstall: false, canShow: true)
        XCTAssertNil(second.whatsNew)
    }

    func testUpdatingFromAnOlderVersionShowsThisVersion() throws {
        try defaults().set("2.2.0", forKey: "test.seen")
        let notice = try launch(Fake(), entries: news)
        notice.opened(freshInstall: false, canShow: true)
        XCTAssertEqual(notice.whatsNew?.version, "2.3.0")
    }

    func testVersionWithoutWordsShowsNothingButIsRemembered() throws {
        try defaults().set("2.3.0", forKey: "test.seen")
        let blank = news + [WhatsNewEntry(version: "2.4.0", points: [])]
        for version in ["2.3.1", "2.4.0"] { // 2.3.1 沒寫：不拿 2.3.0 的來用；2.4.0 寫了但是空的
            let notice = try launch(Fake(), version: version, entries: blank)
            notice.opened(freshInstall: false, canShow: true)
            XCTAssertNil(notice.whatsNew, version)
            XCTAssertEqual(try defaults().string(forKey: "test.seen"), version)
        }
    }

    func testGivesWayToAnotherDialog() throws {
        let notice = try launch(Fake(), entries: news)
        notice.opened(freshInstall: false, canShow: false)
        XCTAssertNil(notice.whatsNew)
        XCTAssertEqual(try defaults().string(forKey: "test.seen"), "2.3.0")
    }

    func testPretendUpdatedFallsBackToSampleWords() throws {
        let plain = try launch(Fake())
        plain.pretendUpdated()
        XCTAssertEqual(plain.whatsNew?.points, UpdateNoticeText.demoPoints)

        let written = try launch(Fake(), entries: news)
        written.pretendUpdated()
        XCTAssertEqual(written.whatsNew, news[0])
    }

    func testClearingRecordsStartsOver() async throws {
        let fake = Fake()
        let first = try launch(fake, entries: news)
        first.opened(freshInstall: false, canShow: true)
        await first.checkOnLaunch()
        try first.shown(XCTUnwrap(first.found))
        first.clearRecords()

        let second = try launch(fake, entries: news)
        second.opened(freshInstall: false, canShow: true)
        XCTAssertEqual(second.whatsNew, news[0])
        await second.checkOnLaunch()
        XCTAssertEqual(second.found?.version, "2.4.0")
    }

    /// 發版時手寫的那份：版本號打錯就永遠不會跳，在這裡擋
    func testEveryWrittenVersionCanBeMatched() throws {
        let current = try XCTUnwrap(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
        XCTAssertEqual(Set(WhatsNew.all.map(\.version)).count, WhatsNew.all.count, "同一版寫了兩筆")
        for entry in WhatsNew.all {
            XCTAssertFalse(AppVersion.isNewer(entry.version, than: current), "\(entry.version) 比這一版 \(current) 還新")
            XCTAssertNotNil(AppVersion.compare(entry.version, entry.version), entry.version)
            XCTAssertFalse(entry.points.isEmpty, entry.version)
            XCTAssertLessThanOrEqual(entry.points.count, 3, entry.version)
        }
    }
}

/// App Store 回的樣子（只留用得到的欄位）
private func storeReply(_ version: String) -> Data {
    Data(#"{"resultCount":1,"results":[{"version":"\#(version)","trackId":6829151838}]}"#.utf8)
}
