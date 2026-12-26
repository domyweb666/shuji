import XCTest
@testable import Shuji

/// 小工具上的「做了」按鈕（docs/完整版買斷-規格.md 第 1、2 項）：
/// 重複按只算一次、來源標 widget、小工具自己把還沒讀走的疊上去、小尺寸挑哪一隻、點鎖卡的連結
@MainActor
final class WidgetButtonTests: XCTestCase {
    /// 台北 2026-11-26 中午，編號照順序給
    private func makeStore() -> Store {
        let now = Stamp.date("2026-11-26T04:00:00Z")!
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let s = Store(now: { now }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        var n = 0
        s.makeID = { prefix in
            n += 1
            return "\(prefix)-\(n)"
        }
        return s
    }

    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("widget-pending-\(UUID().uuidString).json")
    }

    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: 重複按只算一次

    func testSameHabitSameDayCountsOnce() {
        let day = DayKey(year: 2026, month: 11, day: 26)
        var list: [WidgetPending] = []
        list = WidgetPending.adding(list, habit: "a", day: day, at: at)
        list = WidgetPending.adding(list, habit: "a", day: day, at: at.addingTimeInterval(5))
        XCTAssertEqual(list.count, 1, "同一隻同一天按兩次只有一筆")
        XCTAssertEqual(list.first?.at, at, "留第一次按的")

        list = WidgetPending.adding(list, habit: "b", day: day, at: at)
        XCTAssertEqual(list.count, 2, "別隻另外算")
        list = WidgetPending.adding(list, habit: "a", day: day.adding(1), at: at)
        XCTAssertEqual(list.count, 3, "隔天另外算")
        list = WidgetPending.adding(list, habit: "", day: day, at: at)
        XCTAssertEqual(list.count, 3, "不知道是哪個習慣不記")

        let rest: [WidgetPending] = WidgetPending.removing(list, taken: [WidgetPending(habit: "a", day: day.string, at: at)])
        XCTAssertEqual(rest.map(\.habit), ["b", "a"])
        XCTAssertEqual(rest.last?.day, day.adding(1).string, "只拿掉讀走的那一筆")
    }

    func testPendingFileKeepsOnePerDay() {
        let url: URL = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let day = DayKey(year: 2026, month: 11, day: 26)
        XCTAssertTrue(WidgetPending.read(from: url).isEmpty, "沒有檔案就是沒有")
        XCTAssertTrue(WidgetPending.add(habit: "a", day: day, at: at, url: url))
        XCTAssertFalse(WidgetPending.add(habit: "a", day: day, at: at, url: url), "再按一次沒有多一筆")
        XCTAssertEqual(WidgetPending.read(from: url).count, 1)
        WidgetPending.remove(WidgetPending.read(from: url), url: url)
        XCTAssertTrue(WidgetPending.read(from: url).isEmpty)
    }

    // MARK: app 讀進來

    func testAppTakesPendingAsWidgetRecord() throws {
        let url: URL = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        XCTAssertEqual(s.takeWidgetPending(from: url), 0, "沒按過就沒事")

        WidgetPending.add(habit: id, day: s.today, at: at, url: url)
        XCTAssertEqual(s.takeWidgetPending(from: url), 1)
        XCTAssertEqual(s.state.log(on: s.today)?.t, .done, "今天頁是做完的樣子")
        let record: DayRecord = try XCTUnwrap(s.state.records.last)
        XCTAssertEqual(record.source, .widget)
        XCTAssertEqual(record.habit, id)
        XCTAssertEqual(record.day, s.today)
        XCTAssertTrue(WidgetPending.read(from: url).isEmpty, "讀走就清掉")

        // 清掉之後又按一次（小工具還沒重畫）：今天已經有了，不再記
        WidgetPending.add(habit: id, day: s.today, at: at, url: url)
        XCTAssertEqual(s.takeWidgetPending(from: url), 0)
        XCTAssertEqual(s.state.records.filter { $0.isActive && $0.kind == .done }.count, 1, "同一天只算一次")
        XCTAssertTrue(WidgetPending.read(from: url).isEmpty)
    }

    func testAppAlreadyLoggedIgnoresWidgetPress() throws {
        let url: URL = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        _ = s.logToday()
        WidgetPending.add(habit: id, day: s.today, at: at, url: url)
        WidgetPending.add(habit: "沒有這個", day: s.today, at: at, url: url)
        XCTAssertEqual(s.takeWidgetPending(from: url), 0)
        XCTAssertEqual(s.state.records.filter { $0.isActive }.count, 1)
        XCTAssertEqual(s.state.records.last?.source, .hold, "app 裡按住的那一筆留著")
    }

    // MARK: 快照

    func testSnapshotListsEveryGrowingHabit() throws {
        let s = makeStore()
        XCTAssertNil(WidgetSnapshot.make(state: s.state, today: s.today).pets, "還沒開始養")
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let first: String = try XCTUnwrap(s.state.habit?.id)
        s.addingHabit = true
        s.plant(floor: "換上球鞋", trigger: "刷完牙")
        let second: String = try XCTUnwrap(s.state.habit?.id)

        let snap: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: s.today, full: true)
        let pets: [WidgetSnapshot.Pet] = try XCTUnwrap(snap.pets)
        XCTAssertEqual(Set(pets.map(\.id)), [first, second])
        XCTAssertEqual(pets.map(\.id), s.state.growing.map(\.id), "照種下去的先後")
        XCTAssertTrue(pets.allSatisfy { $0.canLog }, "兩隻今天都還沒做，各一顆按鈕")
        XCTAssertEqual(snap.habit, second, "上面那幾欄是現在看的那個")
        XCTAssertEqual(pets.first(where: { $0.id == first })?.floor, "讀一頁書")

        _ = s.logToday()
        let after: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: s.today, full: true)
        XCTAssertEqual(after.habit, first, "現在看的做了，換今天還沒做的那一隻")
        let done: WidgetSnapshot.Pet = try XCTUnwrap(after.pets?.first(where: { $0.id == second }))
        XCTAssertEqual(done.status, .done)
        XCTAssertEqual(done.nodes, 1)
        XCTAssertFalse(done.canLog, "做了就沒有按鈕")

        let back: WidgetSnapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(after))
        XCTAssertEqual(back, after)
    }

    // MARK: 小工具自己疊上去

    func testPressTurnsPetFedAndAddsOne() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        let t: DayKey = s.today
        let snap: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: t, full: true)

        let before: WidgetSnapshot = snap.resolved(today: t)
        XCTAssertEqual(before.status, .none)
        XCTAssertTrue(before.focus.canLog)
        XCTAssertEqual(before.slimeEgg, true)

        var pending: [WidgetPending] = WidgetPending.adding([], habit: id, day: t, at: at)
        pending = WidgetPending.adding(pending, habit: id, day: t, at: at)
        let after: WidgetSnapshot = snap.resolved(today: t, pending: pending)
        XCTAssertEqual(after.status, .done, "牠換成吃到的樣子")
        XCTAssertEqual(after.nodes, snap.nodes + 1, "數字加一，按兩次也只加一")
        XCTAssertEqual(after.slimeEgg, false, "做了第一天就孵出來")
        XCTAssertFalse(after.focus.canLog, "做了就沒有按鈕，也沒有復原")
        XCTAssertEqual(after.pets?.first?.status, .done)
        let lines = try XCTUnwrap(GlanceCopy.widgetSlime(name: after.slimeName ?? "", title: after.title ?? "",
                                                         nodes: after.nodes, status: after.status, egg: false))
        XCTAssertTrue(lines.asleep)
        XCTAssertEqual(lines.bottom, "做了 1 天")

        // app 讀走、重寫快照之後（那一筆已經在快照裡），小工具手上還有同一筆也不會算兩次
        _ = s.logToday(source: .widget)
        let written: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: t, full: true)
        let again: WidgetSnapshot = written.resolved(today: t, pending: pending)
        XCTAssertEqual(again.nodes, 1)
        XCTAssertEqual(again.status, .done)
    }

    func testSmallShowsFirstNotDoneToday() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        s.addingHabit = true
        s.plant(floor: "換上球鞋", trigger: "刷完牙")
        let t: DayKey = s.today
        let snap: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: t, full: true)
        let pets: [WidgetSnapshot.Pet] = try XCTUnwrap(snap.pets)
        XCTAssertEqual(pets.count, 2)
        let a: String = pets[0].id
        let b: String = pets[1].id

        XCTAssertEqual(snap.resolved(today: t).habit, a, "兩隻都還沒做：第一隻")
        var pending: [WidgetPending] = WidgetPending.adding([], habit: a, day: t, at: at)
        let one: WidgetSnapshot = snap.resolved(today: t, pending: pending)
        XCTAssertEqual(one.habit, b, "第一隻按了，換下一隻還沒做的")
        XCTAssertEqual(one.floor, pets[1].floor)
        XCTAssertTrue(one.focus.canLog)
        let mixed: [WidgetSnapshot.Status] = [WidgetSnapshot.Status.done, WidgetSnapshot.Status.none]
        XCTAssertEqual(one.pets?.map(\.status), mixed, "中尺寸：一隻一列，做了的那列沒有按鈕")

        pending = WidgetPending.adding(pending, habit: b, day: t, at: at)
        let both: WidgetSnapshot = snap.resolved(today: t, pending: pending)
        XCTAssertEqual(both.status, .done)
        XCTAssertFalse(both.focus.canLog)
        let fed: [WidgetSnapshot.Status] = [WidgetSnapshot.Status.done, WidgetSnapshot.Status.done]
        XCTAssertEqual(both.pets?.map(\.status), fed)
        XCTAssertEqual(both.pets?.map(\.nodes), [1, 1])
    }

    func testNewDayBringsButtonBack() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        let t: DayKey = s.today
        // 昨天在小工具上按了，app 一直沒打開：快照還是按之前的樣子
        let snap: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: t, full: true)
        let pending: [WidgetPending] = WidgetPending.adding([], habit: id, day: t, at: at)
        let next: WidgetSnapshot = snap.resolved(today: t.adding(1), pending: pending)
        XCTAssertEqual(next.status, .none, "換日了，今天還沒做")
        XCTAssertTrue(next.focus.canLog)
        XCTAssertEqual(next.nodes, 1, "昨天按的那一天照算")
        XCTAssertEqual(next.day, t.adding(1).string)

        // app 裡做了，隔天沒打開：做了變回還沒做，天數不變
        _ = s.logToday()
        let done: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: t, full: true)
        let tomorrow: WidgetSnapshot = done.resolved(today: t.adding(1), pending: pending)
        XCTAssertEqual(tomorrow.status, .none)
        XCTAssertEqual(tomorrow.nodes, 1, "快照那天本來就做了，那一筆不重複算")
        XCTAssertEqual(tomorrow.pets?.first?.canLog, true)
    }

    func testOldSnapshotHasNoButton() throws {
        // 加按鈕之前寫出去的快照：不知道是哪個習慣，畫得出字但不放按鈕
        let old = #"{"trigger":"上床前","floor":"讀一頁書","nodes":3,"status":"none","day":"2026-11-26","updated":0,"full":true}"#
        let snap: WidgetSnapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(old.utf8))
        XCTAssertNil(snap.pets)
        let shown: WidgetSnapshot = snap.resolved(today: DayKey(year: 2026, month: 11, day: 26),
                                                  pending: [WidgetPending(habit: "x", day: "2026-11-26", at: at)])
        XCTAssertEqual(shown.status, .none)
        XCTAssertEqual(shown.nodes, 3)
        XCTAssertFalse(shown.focus.canLog)
    }

    // MARK: 字、連結

    func testRowWords() {
        XCTAssertEqual(GlanceCopy.widgetRow(status: .done, nodes: 15), "做了 15 天")
        XCTAssertEqual(GlanceCopy.widgetRow(status: .leave, nodes: 15), "今天跳過")
        XCTAssertEqual(GlanceCopy.widgetRow(status: .letgo, nodes: 15), "不用記")
        XCTAssertEqual(GlanceCopy.widgetRow(status: .dug, nodes: 15), "畢業了")
        XCTAssertEqual(GlanceCopy.widgetRow(status: .none, nodes: 15), "", "還沒做放的是按鈕")
        XCTAssertEqual(GlanceCopy.t(.widgetLocked), "小工具在完整版裡")
        XCTAssertEqual(GlanceCopy.t(.widgetLogSpoken, ["title": "讀一頁書"]), "記讀一頁書今天做了")
        for status in [WidgetSnapshot.Status.done, .leave, .letgo, .dug] {
            XCTAssertFalse(GlanceCopy.widgetRow(status: status, nodes: 15).contains("連續"), "小工具上不寫連續天數")
        }
    }

    func testLockCardLinkOpensPaywall() throws {
        let link: URL = try XCTUnwrap(WidgetLink.paywall)
        XCTAssertEqual(link.absoluteString, "shuji://paywall?from=widget")
        let from: String = try XCTUnwrap(WidgetLink.paywallFrom(link))
        XCTAssertEqual(FullFeature(rawValue: from), .widget)
        XCTAssertEqual(WidgetLink.paywallFrom(try XCTUnwrap(URL(string: "shuji://paywall"))), "widget", "沒寫從哪來就當小工具")
        XCTAssertNil(WidgetLink.paywallFrom(try XCTUnwrap(URL(string: "shuji://today"))))
        XCTAssertNil(WidgetLink.paywallFrom(try XCTUnwrap(URL(string: "https://example.com/paywall?from=widget"))))
    }
}
