import XCTest
@testable import Shuji

/// 健康 App 幫忙記（完整版第 6 項）的規則：達標判定、睡眠歸到哪一天、去掉重疊、
/// 復原後不再自動記、補算 7 天、放手期間不記。全部用假資料，不碰真的 HealthKit。
@MainActor
final class HealthSyncTests: XCTestCase {
    private let today = DayKey(year: 2026, month: 12, day: 25)
    private let habitID = "hab-walk"
    private let otherID = "hab-sleep"

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Taipei") ?? TimeZone.current
        return c
    }

    /// 台北時間的某一刻
    private func at(_ day: DayKey, _ hour: Int, _ minute: Int = 0) -> Date {
        day.date(hour: hour, minute: minute, calendar: calendar) ?? Date(timeIntervalSince1970: 0)
    }

    private func span(_ from: DayKey, _ fh: Int, _ fm: Int, _ to: DayKey, _ th: Int, _ tm: Int) -> HealthSpan {
        HealthSpan(start: at(from, fh, fm), end: at(to, th, tm))
    }

    /// 今天固定 2026-12-25 中午（照這台機器的時區），不存檔
    private func makeStore(_ state: AppState) -> Store {
        var c = DateComponents()
        c.year = 2026; c.month = 12; c.day = 25; c.hour = 12
        let now: Date = Calendar.current.date(from: c) ?? Date()
        let s = Store(now: { now }, fileURL: nil, backupDir: nil)
        s.screenReaderOn = { false }
        s.state = state
        return s
    }

    /// 一個 12/1 種下的習慣，交給健康 App 記走路滿 8000 步
    private func walkState(since: DayKey? = nil) -> AppState {
        var s = AppState()
        var h = Habit(floor: "出門走一圈", trigger: "吃完晚餐", planted: DayKey(year: 2026, month: 12, day: 1), id: habitID)
        h.health = HealthLink(kind: .steps, goal: 8000, since: since)
        s.habit = h
        return s
    }

    private func steps(_ value: Double, days: Int = 10) -> HealthData {
        var data = HealthData()
        for i in 0..<days { data.steps[today.adding(-i)] = value }
        return data
    }

    // MARK: 達標判定

    func testStepsMetAtGoal() {
        let link = HealthLink(kind: .steps, goal: 8000)
        let hit = HealthData(steps: [today: 8000])
        let miss = HealthData(steps: [today: 7999])
        XCTAssertTrue(HealthSync.met(link, day: today, data: hit, calendar: calendar))
        XCTAssertFalse(HealthSync.met(link, day: today, data: miss, calendar: calendar))
        XCTAssertFalse(HealthSync.met(link, day: today, data: HealthData(), calendar: calendar), "沒讀到就是沒達標")
        XCTAssertFalse(HealthSync.met(link, day: today.adding(-1), data: hit, calendar: calendar), "別天的步數不算")
    }

    func testSleepMetAtGoal() {
        let link = HealthLink(kind: .sleep, goal: 7)
        let y = today.adding(-1)
        let seven = HealthData(sleep: [span(y, 23, 0, today, 6, 0)])
        let short = HealthData(sleep: [span(y, 23, 30, today, 6, 0)])
        XCTAssertTrue(HealthSync.met(link, day: today, data: seven, calendar: calendar))
        XCTAssertFalse(HealthSync.met(link, day: today, data: short, calendar: calendar))
    }

    func testZeroGoalNeverMet() {
        let link = HealthLink(kind: .steps, goal: 0)
        XCTAssertFalse(HealthSync.met(link, day: today, data: HealthData(steps: [today: 100]), calendar: calendar))
    }

    func testLabels() {
        XCTAssertEqual(HealthSync.label(.steps, goal: 8000), "走路滿 8000 步")
        XCTAssertEqual(HealthSync.label(.sleep, goal: 7), "睡滿 7 小時")
        XCTAssertEqual(HealthSync.label(HealthLink(kind: .sleep, goal: 7.5)), "睡滿 7.5 小時")
        XCTAssertEqual(HealthSync.choices(.steps), [3000, 5000, 8000, 10000])
        XCTAssertEqual(HealthSync.choices(.sleep), [6, 7, 8])
    }

    // MARK: 睡眠歸到哪一天

    func testSleepWindowIsNoonToNoon() throws {
        let w = try XCTUnwrap(HealthSync.sleepWindow(today, calendar: calendar))
        XCTAssertEqual(w.start, at(today.adding(-1), 12))
        XCTAssertEqual(w.end, at(today, 12))
        XCTAssertEqual(w.end.timeIntervalSince(w.start), 24 * 3600, accuracy: 1)
    }

    func testLastNightBelongsToWakeDay() {
        let y = today.adding(-1)
        // 12/24 23:00 睡到 12/25 06:30
        let night = [span(y, 23, 0, today, 6, 30)]
        XCTAssertEqual(HealthSync.sleepHours(night, day: today, calendar: calendar), 7.5, accuracy: 0.001)
        XCTAssertEqual(HealthSync.sleepHours(night, day: y, calendar: calendar), 0, accuracy: 0.001, "不算在睡著那一天")
    }

    func testAfternoonNapBelongsToNextDay() {
        // 12/25 下午 1 點到 2 點的午覺，算進 12/26
        let nap = [span(today, 13, 0, today, 14, 0)]
        XCTAssertEqual(HealthSync.sleepHours(nap, day: today, calendar: calendar), 0, accuracy: 0.001)
        XCTAssertEqual(HealthSync.sleepHours(nap, day: today.adding(1), calendar: calendar), 1, accuracy: 0.001)
    }

    func testSleepAcrossNoonIsCut() {
        // 早上 10 點睡到下午 2 點：中午前的 2 小時算今天，後面 2 小時算明天
        let late = [span(today, 10, 0, today, 14, 0)]
        XCTAssertEqual(HealthSync.sleepHours(late, day: today, calendar: calendar), 2, accuracy: 0.001)
        XCTAssertEqual(HealthSync.sleepHours(late, day: today.adding(1), calendar: calendar), 2, accuracy: 0.001)
    }

    // MARK: 去掉重疊

    func testOverlappingSourcesCountOnce() {
        let y = today.adding(-1)
        // 手錶 23:00–06:00、手機 23:30–06:30，合起來是 23:00–06:30
        let both = [span(y, 23, 0, today, 6, 0), span(y, 23, 30, today, 6, 30)]
        XCTAssertEqual(HealthSync.sleepHours(both, day: today, calendar: calendar), 7.5, accuracy: 0.001)
        // 一模一樣的兩段只算一次
        let twice = [span(y, 23, 0, today, 6, 0), span(y, 23, 0, today, 6, 0)]
        XCTAssertEqual(HealthSync.sleepHours(twice, day: today, calendar: calendar), 7, accuracy: 0.001)
    }

    func testSleepStagesAddUpAndGapsAreNotCounted() {
        let y = today.adding(-1)
        // 一段接一段的睡眠階段加起來；中間醒著的 01:00–02:00 不算。順序亂的也一樣
        let stages = [
            span(today, 2, 0, today, 6, 0),
            span(y, 23, 0, today, 0, 0),
            span(today, 0, 0, today, 1, 0),
        ]
        XCTAssertEqual(HealthSync.sleepHours(stages, day: today, calendar: calendar), 6, accuracy: 0.001)
        XCTAssertEqual(HealthSync.sleepHours([], day: today, calendar: calendar), 0, accuracy: 0.001)
    }

    // MARK: 哪幾天該記

    func testBackfillCoversSevenDays() {
        XCTAssertEqual(HealthSync.days(today: today), (0..<7).map { today.adding($0 - 6) })
        // 十天都達標，只補最近 7 天
        let due = HealthSync.due(state: walkState(), today: today, data: steps(9000), calendar: calendar)
        XCTAssertEqual(due.map(\.day), (0..<7).map { today.adding($0 - 6) })
        XCTAssertEqual(Set(due.map(\.habit)), [habitID])
    }

    func testOnlyDaysThatMetAreDue() {
        var data = HealthData()
        data.steps[today] = 8200
        data.steps[today.adding(-1)] = 3000
        data.steps[today.adding(-2)] = 12000
        let due = HealthSync.due(state: walkState(), today: today, data: data, calendar: calendar)
        XCTAssertEqual(due.map(\.day), [today.adding(-2), today])
    }

    func testNothingBeforeLinkedOrPlanted() {
        // 12/23 才交給健康 App：之前的日子不補
        let linked = HealthSync.due(state: walkState(since: today.adding(-2)), today: today, data: steps(9000), calendar: calendar)
        XCTAssertEqual(linked.map(\.day), [today.adding(-2), today.adding(-1), today])
        // 12/24 才種下去
        var fresh = walkState()
        fresh.habit?.planted = today.adding(-1)
        let planted = HealthSync.due(state: fresh, today: today, data: steps(9000), calendar: calendar)
        XCTAssertEqual(planted.map(\.day), [today.adding(-1), today])
    }

    func testDaysAlreadyLoggedAreSkipped() {
        var s = walkState()
        // 昨天自己按了、前天跳過
        s.records.append(DayRecord(id: "r1", habit: habitID, kind: .done, day: today.adding(-1), at: nil, tz: nil, source: .hold))
        s.records.append(DayRecord(id: "r2", habit: habitID, kind: .leave, day: today.adding(-2), at: nil, tz: nil,
                                   source: .hold, reason: "太累"))
        let due = HealthSync.due(state: s, today: today, data: steps(9000), calendar: calendar)
        XCTAssertFalse(due.contains(HealthDue(habit: habitID, day: today.adding(-1))))
        XCTAssertFalse(due.contains(HealthDue(habit: habitID, day: today.adding(-2))))
        XCTAssertEqual(due.count, 5)
    }

    func testHabitWithoutLinkIsIgnored() {
        var s = walkState()
        s.habit?.health = nil
        XCTAssertTrue(HealthSync.due(state: s, today: today, data: steps(9000), calendar: calendar).isEmpty)
        XCTAssertTrue(HealthSync.kinds(s).isEmpty)
    }

    func testOtherHabitIsAlsoChecked() {
        var s = walkState()
        var sleeper = Habit(floor: "十一點躺平", trigger: "刷完牙", planted: DayKey(year: 2026, month: 12, day: 10), id: otherID)
        sleeper.health = HealthLink(kind: .sleep, goal: 7)
        s.others = [sleeper]
        XCTAssertEqual(HealthSync.kinds(s), [.steps, .sleep])
        let data = HealthData(sleep: [span(today.adding(-1), 23, 0, today, 6, 30)])
        let due = HealthSync.due(state: s, today: today, data: data, calendar: calendar)
        XCTAssertEqual(due, [HealthDue(habit: otherID, day: today)], "走路沒資料不記，睡覺的那個記今天")
    }

    // MARK: 記下去（Store.recordExternal）

    func testRecordExternalCountsOncePerDay() {
        let s = makeStore(walkState())
        XCTAssertTrue(s.recordExternal(habitId: habitID, day: s.today, source: .health))
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: s.today, source: .health), "同一天第二次不算")
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: s.today, source: .watch), "別的來源也一樣")
        let mine = s.state.records.filter { $0.habit == habitID && $0.day == s.today && $0.isActive }
        XCTAssertEqual(mine.count, 1)
        XCTAssertEqual(mine.first?.source, .health)
        XCTAssertEqual(mine.first?.kind, .done)
        XCTAssertTrue(s.state.healthFed(habitID, on: s.today))
    }

    func testManualDayIsNotRecordedAgain() {
        let s = makeStore(walkState())
        s.logToday()
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: s.today, source: .health))
        XCTAssertFalse(s.state.healthFed(habitID, on: s.today), "自己按的那天不算健康 App 記的")
        XCTAssertEqual(s.state.records.filter { $0.isActive }.count, 1)
    }

    func testRecordExternalRejectsBadDays() {
        let s = makeStore(walkState())
        XCTAssertFalse(s.recordExternal(habitId: "沒有這個", day: s.today, source: .health))
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: s.today.adding(1), source: .health), "還沒到的日子")
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: DayKey(year: 2026, month: 11, day: 30), source: .health),
                       "種下去之前")
        XCTAssertTrue(s.state.records.isEmpty)
    }

    func testUndoneHealthDayIsNotRecordedAgain() {
        let s = makeStore(walkState())
        let t: DayKey = s.today
        XCTAssertTrue(s.recordExternal(habitId: habitID, day: t, source: .health))
        s.undo(day: t)
        XCTAssertNil(s.state.log(on: t), "復原了")
        XCTAssertTrue(HealthSync.wasUndone(s.state.records, habit: habitID, day: t))
        // 再補算一次：那天不在該記的裡面，硬叫也記不進去
        let due = HealthSync.due(state: s.state, today: t, data: steps(9000, days: 1), calendar: calendar)
        XCTAssertTrue(due.isEmpty)
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: t, source: .health))
        XCTAssertNil(s.state.log(on: t))
        // 自己還是可以按
        s.logToday()
        XCTAssertEqual(s.state.log(on: t)?.t, .done)
        XCTAssertFalse(s.state.healthFed(habitID, on: t))
    }

    func testUndoneManualDayCanStillBeRecorded() {
        let s = makeStore(walkState())
        let t: DayKey = s.today
        s.logToday()
        s.undo(day: t)
        XCTAssertFalse(HealthSync.wasUndone(s.state.records, habit: habitID, day: t), "按錯撤掉的不擋")
        XCTAssertTrue(s.recordExternal(habitId: habitID, day: t, source: .health))
    }

    func testLetGoDaysAreNotRecorded() {
        var state = walkState()
        // 12/22 開始放手
        state.marks.append(Mark(id: "m1", habit: habitID, kind: .letgoStart, day: today.adding(-3), at: nil, tz: nil, prior: 10))
        let s = makeStore(state)
        let due = HealthSync.due(state: s.state, today: s.today, data: steps(9000), calendar: calendar)
        XCTAssertEqual(due.map(\.day), [today.adding(-6), today.adding(-5), today.adding(-4)], "放手之前的照補，放手之後不記")
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: s.today, source: .health))
        XCTAssertFalse(s.recordExternal(habitId: habitID, day: today.adding(-3), source: .health))
        XCTAssertTrue(s.recordExternal(habitId: habitID, day: today.adding(-4), source: .health))
    }

    func testBackfillThroughStoreRecordsSevenDaysOnce() {
        let s = makeStore(walkState())
        let data: HealthData = steps(9000)
        for item in HealthSync.due(state: s.state, today: s.today, data: data, calendar: calendar) {
            s.recordExternal(habitId: item.habit, day: item.day, source: .health)
        }
        XCTAssertEqual(s.state.records.count, 7)
        XCTAssertTrue(s.state.records.allSatisfy { $0.source == .health && $0.kind == .done })
        // 再打開一次 app：沒有新的要記
        XCTAssertTrue(HealthSync.due(state: s.state, today: s.today, data: data, calendar: calendar).isEmpty)
    }

    func testRecordsOtherHabitWithoutSwitching() {
        var state = walkState()
        var sleeper = Habit(floor: "十一點躺平", trigger: "刷完牙", planted: DayKey(year: 2026, month: 12, day: 10), id: otherID)
        sleeper.health = HealthLink(kind: .sleep, goal: 7)
        state.others = [sleeper]
        let s = makeStore(state)
        XCTAssertTrue(s.recordExternal(habitId: otherID, day: s.today, source: .health))
        XCTAssertEqual(s.state.habit?.id, habitID, "今天頁在看的那個不換")
        XCTAssertTrue(s.state.didLog(otherID, on: s.today))
        XCTAssertNil(s.state.log(on: s.today), "現在看的這個沒被記")
    }

    // MARK: 存檔

    func testSinceSurvivesSaveAndOldLinkStillDecodes() throws {
        let link = HealthLink(kind: .steps, goal: 5000, since: today)
        let data: Data = try JSONEncoder().encode(link)
        XCTAssertEqual(try JSONDecoder().decode(HealthLink.self, from: data), link)
        let old = Data(#"{"kind":"sleep","goal":7}"#.utf8)
        let back = try JSONDecoder().decode(HealthLink.self, from: old)
        XCTAssertEqual(back, HealthLink(kind: .sleep, goal: 7))
        XCTAssertNil(back.since)
    }
}
