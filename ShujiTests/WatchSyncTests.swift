import XCTest
@testable import Shuji

/// 手錶同步（docs/完整版買斷-規格.md「3 Apple Watch 按住記錄」）：
/// 待送、去重、手機回覆收到之後照手機的畫。規則在 WatchShared/WatchSync.swift，手機和手錶編同一份。
@MainActor
final class WatchSyncTests: XCTestCase {
    /// 可以往後撥的時鐘
    private final class Clock {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var c = DateComponents()
        c.year = y; c.month = m; c.day = d; c.hour = h; c.minute = min
        return Calendar.current.date(from: c)!
    }

    private func makeStore() -> (Store, Clock) {
        let clock = Clock(date(2026, 11, 26, 12))
        return (Store(now: { clock.now }, fileURL: nil, backupDir: nil), clock)
    }

    private func pet(_ id: String, _ status: WatchPet.Status) -> WatchPet {
        WatchPet(id: id, line: "如果刷完牙，我就翻開書。", name: "紫水晶", kind: "taro", egg: false, status: status)
    }

    private func state(full: Bool = true, day: String = "2026-11-26", _ pets: [WatchPet], acked: [String] = []) -> WatchState {
        WatchState(full: full, day: day, pets: pets, acked: acked)
    }

    private func entry(_ id: String, _ habit: String, _ day: String) -> WatchEntry {
        WatchEntry(id: id, habit: habit, day: day, at: 0)
    }

    // MARK: 日期

    func testDayStringFollowsPhoneRule() {
        for now in [date(2026, 11, 26, 3, 59), date(2026, 11, 26, 4), date(2026, 12, 31, 23, 59), date(2027, 1, 1, 2)] {
            XCTAssertEqual(WatchSync.dayString(now: now), DayKey.today(now: now).string, "凌晨四點換日要跟手機一樣")
        }
        XCTAssertEqual(WatchSync.dayString(now: date(2026, 11, 26, 3, 59)), "2026-11-25")
    }

    func testDaysBetween() {
        XCTAssertEqual(WatchSync.days(from: "2026-11-26", to: "2026-11-26"), 0)
        XCTAssertEqual(WatchSync.days(from: "2026-12-30", to: "2027-01-02"), 3)
        XCTAssertEqual(WatchSync.days(from: "2026-11-26", to: "2026-11-20"), -6)
        XCTAssertNil(WatchSync.days(from: "亂寫", to: "2026-11-26"))
    }

    // MARK: 手錶畫什麼

    func testPendingShowsDoneBeforePhoneAnswers() {
        let s = state([pet("a", .open), pet("b", .open)])
        let shown = WatchSync.shown(state: s, pending: [entry("e1", "a", "2026-11-26")], today: "2026-11-26")
        XCTAssertEqual(shown.map(\.status), [.done, .open], "手錶剛記的那隻先畫成做了")
    }

    func testYesterdayPendingDoesNotMarkToday() {
        let s = state([pet("a", .open)])
        let shown = WatchSync.shown(state: s, pending: [entry("e1", "a", "2026-11-25")], today: "2026-11-26")
        XCTAssertEqual(shown.map(\.status), [.open])
    }

    func testStaleStateResetsOnNewDay() {
        let s = state(day: "2026-11-25", [pet("a", .done), pet("b", .skip), pet("c", .rest)])
        let shown = WatchSync.shown(state: s, pending: [], today: "2026-11-26")
        XCTAssertEqual(shown.map(\.status), [.open, .open, .rest], "換日了手機還沒推：做了、跳過變回還沒記，不用記的照舊")
    }

    // MARK: 手錶記一筆

    func testRecordOncePerDay() {
        let s = state([pet("a", .open)])
        var pending: [WatchEntry] = []
        let first = WatchSync.record("a", state: s, pending: pending, today: "2026-11-26", id: "e1")
        XCTAssertEqual(first?.habit, "a")
        XCTAssertEqual(first?.day, "2026-11-26")
        pending.append(first!)
        XCTAssertNil(WatchSync.record("a", state: s, pending: pending, today: "2026-11-26", id: "e2"), "同一天同一隻只記一次")
        XCTAssertNotNil(WatchSync.record("a", state: s, pending: pending, today: "2026-11-27", id: "e3"), "隔天可以再記")
    }

    func testCannotRecordWithoutFull() {
        let s = state(full: false, [pet("a", .open)])
        XCTAssertFalse(WatchSync.canRecord("a", state: s, pending: [], today: "2026-11-26"))
        XCTAssertNil(WatchSync.record("a", state: s, pending: [], today: "2026-11-26"))
    }

    func testCannotRecordDoneSkipRestOrUnknown() {
        let s = state([pet("a", .done), pet("b", .skip), pet("c", .rest)])
        for id in ["a", "b", "c", "沒有這隻"] {
            XCTAssertNil(WatchSync.record(id, state: s, pending: [], today: "2026-11-26"), id)
        }
    }

    // MARK: 待送

    func testPruneDropsAckedAndTooOld() {
        let pending = [
            entry("e1", "a", "2026-11-26"),
            entry("e2", "b", "2026-11-26"),
            entry("e3", "a", "2026-11-19"),
            entry("e4", "a", "2026-11-18"),
            entry("e5", "a", "壞掉的日期"),
        ]
        let kept = WatchSync.prune(pending, acked: ["e2"], today: "2026-11-26")
        XCTAssertEqual(kept.map(\.id), ["e1", "e3"], "回覆收到的、超過 7 天的、讀不出日期的都拿掉")
    }

    func testResendSkipsQueued() {
        let pending = [entry("e1", "a", "2026-11-26"), entry("e2", "b", "2026-11-26")]
        XCTAssertEqual(WatchSync.resend(pending, queued: ["e1"]).map(\.id), ["e2"])
        XCTAssertTrue(WatchSync.resend(pending, queued: ["e1", "e2"]).isEmpty)
    }

    func testRememberDedupesAndCaps() {
        var acked: [String] = []
        for i in 0..<(WatchSync.ackLimit + 5) { acked = WatchSync.remember(acked, "e\(i)") }
        XCTAssertEqual(acked.count, WatchSync.ackLimit)
        XCTAssertEqual(acked.last, "e\(WatchSync.ackLimit + 4)")
        XCTAssertEqual(WatchSync.remember(acked, acked[3]), acked, "記過的不重複加")
    }

    func testPackRoundTrip() {
        let s = state([pet("a", .open), pet("b", .done)], acked: ["e1"])
        XCTAssertEqual(WatchState.unpack(s.packed()), s)
        let e = WatchEntry(id: "e1", habit: "a", day: "2026-11-26", at: 1234.5)
        XCTAssertEqual(WatchEntry.unpack(e.packed()), e)
        XCTAssertNil(WatchState.unpack(["別的": 1]))
        XCTAssertNil(WatchEntry.unpack([:]))
    }

    // MARK: 手機這邊

    func testPhoneStateListsEveryGrowingHabit() {
        let (s, _) = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let first = s.state.habit!.id
        s.logToday()
        s.addingHabit = true
        s.plant(floor: "換上球鞋", trigger: "刷完牙")
        let second = s.state.habit!.id
        let w = WatchState.make(state: s.state, today: s.today, full: true, acked: ["e9"])
        XCTAssertEqual(w.pets.map(\.id), s.state.growing.map(\.id), "跟手機的切換選單同一個順序")
        // 兩隻同一天開始養，誰先誰後看編號，所以用編號找
        let a = w.pets.first { $0.id == first }
        let b = w.pets.first { $0.id == second }
        XCTAssertEqual(a?.status, .done)
        XCTAssertEqual(b?.status, .open)
        XCTAssertEqual(a?.line, "如果洗完臉，我就坐上蒲團。")
        XCTAssertEqual(b?.line, "如果刷完牙，我就換上球鞋。")
        XCTAssertEqual(w.day, s.today.string)
        XCTAssertTrue(w.full)
        XCTAssertEqual(w.acked, ["e9"])
        XCTAssertEqual(w.pets.filter { $0.kind.isEmpty }.count, 0, "每一隻都要帶種類，手錶才知道畫什麼顏色")
    }

    func testPhoneStateSkipAndEmpty() {
        let (s, _) = makeStore()
        XCTAssertTrue(WatchState.make(state: s.state, today: s.today, full: false).pets.isEmpty)
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        s.leaveToday(reason: "")
        XCTAssertEqual(WatchState.make(state: s.state, today: s.today, full: true).pets.map(\.status), [.skip])
    }

    func testWatchRecordCountsOncePerDay() {
        let (s, _) = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let id = s.state.habit!.id
        XCTAssertTrue(s.recordExternal(habitId: id, day: s.today, source: .watch))
        XCTAssertFalse(s.recordExternal(habitId: id, day: s.today, source: .watch), "同一天重複送只算一次")
        let mine = s.state.records.filter { $0.habit == id && $0.isActive && $0.day == s.today }
        XCTAssertEqual(mine.count, 1)
        XCTAssertEqual(mine.first?.source, .watch)
        XCTAssertEqual(s.state.log(on: s.today)?.t, .done)
    }

    func testPhoneRecordWinsOverWatch() {
        let (s, _) = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let id = s.state.habit!.id
        s.logToday()
        XCTAssertFalse(s.recordExternal(habitId: id, day: s.today, source: .watch), "手機先記了，手錶晚到的不再加")
        XCTAssertEqual(s.state.records.filter { $0.isActive && $0.day == s.today }.map(\.source), [.hold])
    }

    func testOfflineEntryArrivesLater() {
        let (s, clock) = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let id = s.state.habit!.id
        let planted = s.today
        clock.now = date(2026, 11, 28, 12)
        s.refreshToday()
        // 27 號在手錶上按的，28 號才連上
        let day = planted.adding(1)
        XCTAssertTrue(s.recordExternal(habitId: id, day: day, source: .watch))
        XCTAssertFalse(s.recordExternal(habitId: id, day: day, source: .watch))
        XCTAssertNil(s.state.log(on: s.today), "補的是那一天，今天還是沒記")
        XCTAssertFalse(s.recordExternal(habitId: id, day: s.today.adding(1), source: .watch), "還沒到的日子不記")
        XCTAssertFalse(s.recordExternal(habitId: id, day: planted.adding(-1), source: .watch), "開始養之前不記")
        XCTAssertFalse(s.recordExternal(habitId: "沒有這隻", day: day, source: .watch))
    }

    func testWatchCanRecordTheOtherHabit() {
        let (s, _) = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let first = s.state.habit!.id
        s.addingHabit = true
        s.plant(floor: "換上球鞋", trigger: "刷完牙")
        let second = s.state.habit!.id
        XCTAssertTrue(s.recordExternal(habitId: first, day: s.today, source: .watch))
        XCTAssertEqual(s.state.habit?.id, second, "不會換掉今天頁在看的那個")
        XCTAssertTrue(s.state.didLog(first, on: s.today))
        XCTAssertNil(s.state.log(on: s.today))
    }

    /// 整條走一遍：手錶沒連線時按了 → 連上送到手機（系統重送了一次）→ 手機回覆 → 手錶清掉待送、照手機的畫
    func testOfflineThenSyncRoundTrip() {
        let (s, _) = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let id = s.state.habit!.id
        let today = s.today.string
        var acked: [String] = []
        let before = WatchState.make(state: s.state, today: s.today, full: true, acked: acked)

        // 手錶：沒連線，先記在本機
        var pending: [WatchEntry] = []
        let e = WatchSync.record(id, state: before, pending: pending, today: today, id: "e1")!
        pending.append(e)
        XCTAssertEqual(WatchSync.shown(state: before, pending: pending, today: today).map(\.status), [.done])
        XCTAssertNil(WatchSync.record(id, state: before, pending: pending, today: today, id: "e2"))

        // 手機：同一筆到了兩次
        for _ in 0..<2 {
            acked = WatchSync.remember(acked, e.id)
            s.recordExternal(habitId: e.habit, day: DayKey(e.day)!, source: .watch)
        }
        XCTAssertEqual(s.state.records.filter { $0.isActive && $0.day == s.today }.count, 1)
        XCTAssertEqual(acked, ["e1"])

        // 手錶：收到手機的新狀態
        let after = WatchState.make(state: s.state, today: s.today, full: true, acked: acked)
        pending = WatchSync.prune(pending, acked: after.acked, today: today)
        XCTAssertTrue(pending.isEmpty)
        XCTAssertEqual(WatchSync.shown(state: after, pending: pending, today: today).map(\.status), [.done])

        // 手機上復原了：手錶照手機的，變回還沒記，可以再按一次
        s.undoToday()
        let undone = WatchState.make(state: s.state, today: s.today, full: true, acked: acked)
        XCTAssertEqual(WatchSync.shown(state: undone, pending: pending, today: today).map(\.status), [.open])
        XCTAssertNotNil(WatchSync.record(id, state: undone, pending: pending, today: today, id: "e3"))
    }
}
