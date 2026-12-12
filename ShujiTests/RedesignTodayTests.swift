import XCTest
@testable import Shuji

/// 改版 1209（.uiux/改版研究-2026-11-28/03-改善項目.md）：今天頁、根畫面與核心資料
@MainActor
final class RedesignTodayTests: XCTestCase {
    private func makeStore(backupDir: URL? = nil) -> Store {
        var c = DateComponents()
        c.year = 2026; c.month = 11; c.day = 28; c.hour = 12
        let now = Calendar.current.date(from: c)!
        let s = Store(now: { now }, fileURL: nil, backupDir: backupDir)
        s.screenReaderOn = { false }
        return s
    }

    private func add(_ s: Store, _ floor: String, name: String = "") {
        s.addingHabit = true
        s.plant(floor: floor, trigger: "刷完牙", name: name)
    }

    // MARK: 1. 提示條

    func testToastSecondsFollowLength() {
        XCTAssertEqual(Store.toastSeconds("還原好了", hasAction: false), 2, "短句最少 2 秒")
        XCTAssertEqual(Store.toastSeconds("還原好了", hasAction: true), 4, "帶按鈕至少 4 秒")
        XCTAssertGreaterThan(Store.toastSeconds(String(repeating: "字", count: 27), hasAction: false), 6)
        XCTAssertEqual(Store.toastSeconds(String(repeating: "字", count: 200), hasAction: true), 8, "最多 8 秒")
    }

    func testToastWithActionRunsOnceAndClears() {
        let s = makeStore()
        var ran = 0
        s.show("收進全部習慣了", icon: "tray.and.arrow.down", action: "復原") { ran += 1 }
        XCTAssertEqual(s.toast, "收進全部習慣了")
        XCTAssertEqual(s.toastIcon, "tray.and.arrow.down")
        XCTAssertEqual(s.toastAction, "復原")
        s.tapToastAction()
        XCTAssertEqual(ran, 1)
        XCTAssertNil(s.toast)
        XCTAssertNil(s.toastAction)
        s.tapToastAction()
        XCTAssertEqual(ran, 1, "收掉之後按不到")
    }

    func testOldToastCallStillWorks() {
        let s = makeStore()
        let before = s.toastSerial
        s.show("改好了。")
        XCTAssertEqual(s.toast, "改好了。")
        XCTAssertNil(s.toastIcon)
        XCTAssertNil(s.toastAction, "沒給動作就沒有按鈕")
        XCTAssertEqual(s.toastSerial, before + 1)
        s.show("只有字", action: "復原")
        XCTAssertNil(s.toastAction, "有字沒動作也不出按鈕")
    }

    // MARK: 2. 收起、復原、空狀態

    func testShelveIsImmediateAndUndoable() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉", name: "冥想")
        let first = s.state.habit!.id
        add(s, "換上球鞋", name: "健身")
        let second = s.state.habit!.id
        s.shelveHabit()
        XCTAssertEqual(s.state.habit?.id, first, "換到下一個")
        XCTAssertEqual(s.toast, "收進全部習慣了")
        XCTAssertEqual(s.toastAction, "復原")
        XCTAssertEqual(s.state.unfinished.map(\.id), [second], "沒記過一節也進種到一半的")
        s.tapToastAction()
        XCTAssertEqual(s.state.habit?.id, second, "復原：回到剛剛在看的那個")
        XCTAssertEqual(s.state.others.map(\.id), [first])
        XCTAssertTrue(s.state.pastHabits.isEmpty)
        XCTAssertTrue(s.state.unfinished.isEmpty)
    }

    func testShelveLastKeepsTabsAndUndoRestoresLetGo() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        s.startLetGo()
        s.shelveHabit()
        XCTAssertNil(s.state.habit)
        XCTAssertFalse(s.state.isFirstRun, "收起最後一個不是第一次用：三頁照舊在，今天頁是空狀態")
        s.undoShelve()
        XCTAssertNotNil(s.state.habit)
        XCTAssertNotNil(s.state.letgo, "放手中收起再復原，放手照舊")
        XCTAssertTrue(AppState().isFirstRun)
    }

    func testUndoTodayRestoresOriginalTime() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        s.logToday()
        let original = s.state.activeRecords.last!
        s.undoToday()
        XCTAssertNil(s.state.log(on: s.today))
        XCTAssertEqual(s.toast, "撤掉這一節了")
        XCTAssertEqual(s.toastAction, "還原")
        s.tapToastAction()
        let back = s.state.activeRecords.last!
        XCTAssertEqual(s.state.log(on: s.today)?.t, .done)
        XCTAssertEqual(back.at, original.at, "還原用原本的時間")
        XCTAssertEqual(back.source, original.source)
        XCTAssertNotEqual(back.id, original.id, "撤銷那筆留著，加回一筆")
    }

    func testImportCanBeUndone() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("shuji-\(UUID().uuidString)")
        let s = makeStore(backupDir: dir)
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let before = s.state.habit!.id
        XCTAssertTrue(s.importJSON("{\"habit\":{\"floor\":\"讀一頁書\",\"trigger\":\"刷完牙\",\"planted\":\"2026-11-01\"},\"logs\":{\"2026-11-02\":{\"t\":\"done\"}}}"))
        XCTAssertEqual(s.state.habit?.floor, "讀一頁書")
        XCTAssertEqual(s.toast, "還原好了")
        XCTAssertEqual(s.toastAction, "復原")
        s.tapToastAction()
        XCTAssertEqual(s.state.habit?.id, before, "讀還原前的備份回來")
        try? FileManager.default.removeItem(at: dir)
    }

    func testPlantNextWithNothingLeftOpensPlanting() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        s.dig()
        s.plantNext()
        XCTAssertNil(s.state.habit)
        XCTAssertTrue(s.plantRequested)
        XCTAssertFalse(s.state.isFirstRun)
    }

    func testSwitchAwayFromDugDropsTheDugOne() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        let first = s.state.habit!.id
        add(s, "換上球鞋")
        let second = s.state.habit!.id
        s.dig()
        s.switchHabit(to: first)
        XCTAssertNil(s.state.justDug)
        XCTAssertEqual(s.state.habit?.id, first)
        XCTAssertFalse(s.state.growing.contains { $0.id == second }, "挖出來的在竹籃，不回到在養的")
    }

    // MARK: 3. 自動問的時機

    func testAskOnlyAfterLoggedAndOncePerOpen() {
        let s = makeStore()
        s.state = AppState.demo(today: s.today)
        // 問過沒有記在 UserDefaults，鍵跟著習慣編號走：每次用新的編號
        let old = s.state.habit!.id
        let id = "hab-ask-\(UUID().uuidString)"
        s.state.habit?.id = id
        s.state.records = s.state.records.map { r in
            var c = r
            if c.habit == old { c.habit = id }
            return c
        }
        s.state.drop(s.today.adding(-1).string)
        XCTAssertEqual(s.nextAsk(), .back)
        XCTAssertNil(s.takeAsk(), "還沒記好不跳，不擋地瓜")
        s.logToday()
        s.readyToAsk()
        XCTAssertEqual(s.askSignal, 1)
        XCTAssertEqual(s.takeAsk(), .back)
        XCTAssertNil(s.takeAsk(), "這次打開最多一張")
        s.endOpen()
        XCTAssertFalse(s.askedThisOpen)
    }

    // MARK: 4. 多習慣

    func testLoggableAndSiriPicksTheOneLeft() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉", name: "冥想")
        let first = s.state.habit!.id
        add(s, "換上球鞋", name: "健身")
        let second = s.state.habit!.id
        XCTAssertEqual(s.loggableHabits.count, 2)
        s.logToday()
        XCTAssertEqual(s.loggableHabits.map(\.id), [first])
        XCTAssertTrue(s.shortcutLog().hasPrefix("記好了。坐上蒲團"), "只剩一個沒記就記那個")
        XCTAssertTrue(s.state.didLog(first, on: s.today))
        XCTAssertEqual(s.state.habit?.id, second, "Siri 記別的不換今天頁在看的")
        XCTAssertEqual(s.shortcutLog(), "今天已經記過了。")
        XCTAssertEqual(s.shortcutLog(habitID: first), "今天已經記過了。")
    }

    func testWidgetFollowsTheOneNotLogged() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        add(s, "換上球鞋")
        s.logToday()
        let snap = WidgetSnapshot.make(state: s.state, today: s.today)
        XCTAssertEqual(snap.floor, "坐上蒲團", "挑今天還沒記的那個")
        XCTAssertEqual(snap.status, .none)
        _ = s.shortcutLog()
        let all = WidgetSnapshot.make(state: s.state, today: s.today)
        XCTAssertEqual(all.floor, "換上球鞋", "全記了就現在這個")
        XCTAssertEqual(all.status, .done)
    }

    func testRemindersPerHabit() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        add(s, "換上球鞋")
        s.state.settings.check = true
        let early = s.today.date(hour: 8, minute: 0)!
        let plans = CheckNotification.plan(state: s.state, today: s.today, now: early)
        XCTAssertEqual(plans.count, 2, "每個習慣各排一則")
        XCTAssertEqual(Set(plans.map(\.body)), ["洗完臉，坐上蒲團。做完回來按住一下。", "刷完牙，換上球鞋。做完回來按住一下。"])
        XCTAssertEqual(Set(plans.map(\.id)).count, 2)
    }

    func testHabitTitleFallsBackToFloor() {
        XCTAssertEqual(Habit(floor: "坐上蒲團", trigger: "a", planted: DayKey("2026-11-01")!).title, "坐上蒲團")
        XCTAssertEqual(Habit(floor: "坐上蒲團", trigger: "a", planted: DayKey("2026-11-01")!, name: "冥想").title, "冥想")
    }

    // MARK: 5. 小項

    func testLetGoEndText() {
        let s = makeStore()
        s.plant(floor: "坐上蒲團", trigger: "洗完臉")
        s.startLetGo()
        XCTAssertEqual(s.state.letgoEndDay, s.today.adding(14))
        XCTAssertEqual(s.state.letgoEndText, "12月12日結束")
    }
}
