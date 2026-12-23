import XCTest
@testable import Shuji

/// 帶東西出門：東西、氣球、便當、到家、沒做的日子（docs/史萊姆-帶東西出門-規格.md）
@MainActor
final class TripTests: XCTestCase {
    private let id = "hab-a"
    private let D = DayKey("2026-11-26")!

    /// 手上有貝殼和葉子，還沒出過門
    private func ready() -> AppState {
        var s = AppState()
        s.habit = Habit(floor: "打開檔案寫一句", trigger: "刷完牙", planted: D.adding(-20), id: id)
        s.outings = [Outing(habit: id, day: D.adding(-9), spot: "haibian.shell"),
                     Outing(habit: id, day: D.adding(-2), spot: "daotian.palm")]
        return s
    }

    private func feed(_ s: inout AppState, _ day: DayKey, _ source: RecordSource = .hold) {
        s.records.append(DayRecord(id: "rec-\(day.string)", habit: id, kind: .done, day: day, at: nil, tz: nil, source: source))
    }

    private func go(_ s: inout AppState, _ place: HomeView = .jingyu, on day: DayKey? = nil) {
        s.trips.append(Trip(habit: id, start: day ?? D, place: place.rawValue))
    }

    // MARK: 表

    func testTables() {
        let spots = Set(HomeSpot.all.map(\.id))
        for k in Keepsake.allCases {
            XCTAssertTrue((k.spot == nil) != (k.from == nil), k.rawValue)
            if let s = k.spot { XCTAssertTrue(spots.contains(s), s) }
        }
        var lines = Set<String>()
        for place in TripRule.places {
            let stories = Keepsake.allCases.compactMap { FarStories.story($0, at: place) }
            XCTAssertEqual(stories.count, 9, place.rawValue)
            for story in stories + (0..<3).compactMap({ FarStories.plain(place, $0) }) {
                XCTAssertEqual(HomeSpot.find(story.spot)?.view, place, story.line)
                XCTAssertTrue(lines.insert(story.line).inserted, story.line)
            }
            XCTAssertNotNil(Keepsake.gift(of: place))
        }
        XCTAssertEqual(lines.count, 24)
    }

    // MARK: 東西與氣球

    func testKeepsakeArrivesTheNextDay() {
        let s = ready()
        XCTAssertEqual(s.keepsakes(today: D.adding(-9)), [])
        XCTAssertEqual(s.keepsakes(today: D.adding(-8)), [.shell])
        XCTAssertEqual(s.keepsakes(today: D), [.shell, .leaf])
        XCTAssertNil(s.keepsakeLeft(at: "haibian.shell"), "撿過就不畫了")
        XCTAssertEqual(s.keepsakeLeft(at: "yundao.sea"), .cloud)
    }

    func testBalloonNeedsTwoThingsAndSkipsWhatIsOutside() {
        let s = ready()
        XCTAssertEqual(s.tripPlaces(today: D.adding(-3), outside: .haibian), [], "只有一樣")
        XCTAssertEqual(s.tripPlaces(today: D, outside: .haibian), [.jingyu, .shancheng])
        XCTAssertEqual(s.tripPlaces(today: D, outside: .jingyu), [.shancheng])
    }

    func testBalloonIsAnnouncedOnce() {
        let s = ready()
        XCTAssertFalse(s.balloonCame(today: D.adding(-2), outside: .haibian))
        XCTAssertTrue(s.balloonCame(today: D.adding(-1), outside: .haibian), "第二樣東西到家那天")
        XCTAssertFalse(s.balloonCame(today: D, outside: .haibian))
    }

    func testPackedThingLeavesTheSillForOneDay() {
        var s = ready()
        go(&s)
        feed(&s, D.adding(1))
        s.trips[0].packs = [Lunch(day: D.adding(1), item: .shell)]
        XCTAssertEqual(s.packedToday(D.adding(1)), .shell)
        XCTAssertNil(s.packedToday(D.adding(2)))
    }

    // MARK: 一趟

    func testWholeTrip() {
        var s = ready()
        feed(&s, D)
        go(&s)
        XCTAssertTrue(s.isTraveling(id, today: D))
        XCTAssertFalse(s.canFling(id, today: D))
        XCTAssertFalse(s.lunchWaiting(id, today: D), "出發那天不用便當")

        let one = D.adding(1), two = D.adding(2), home = D.adding(3)
        XCTAssertFalse(s.lunchWaiting(id, today: one), "還沒做")
        feed(&s, one)
        XCTAssertTrue(s.lunchWaiting(id, today: one))
        XCTAssertEqual(s.lunchChoices(today: one), [.shell, .leaf])
        s.trips[0].packs.append(Lunch(day: one, item: .shell))
        XCTAssertFalse(s.lunchWaiting(id, today: one))
        XCTAssertEqual(s.farCards(today: one), [], "今天寄的明天才有")

        XCTAssertEqual(s.newFarCard(id, today: two)?.item, .shell)
        feed(&s, two)
        XCTAssertEqual(s.lunchChoices(today: two), [.leaf, .shell], "帶去過的排後面")
        XCTAssertTrue(s.isTraveling(id, today: two))

        XCTAssertFalse(s.isTraveling(id, today: home))
        XCTAssertFalse(s.rodeHome(id, today: home), "照常回家不說順路")
        XCTAssertEqual(s.keepsakes(today: home), [.shell, .leaf, .star])
        let last = s.newFarCard(id, today: home)
        XCTAssertNil(last?.item, "沒挑就是只放果凍")
        XCTAssertEqual(last?.story, FarStories.plain(.jingyu, 0))
        XCTAssertEqual(last.flatMap { s.giftWith($0, today: home) }, .star)

        XCTAssertEqual(s.tripPlaces(today: home.adding(13), outside: .haibian), [])
        XCTAssertEqual(s.tripPlaces(today: home.adding(14), outside: .haibian), [.jingyu, .shancheng])
    }

    func testSecondTripBringsNoSecondGift() {
        var s = ready()
        for (i, start) in [D, D.adding(20)].enumerated() {
            go(&s, on: start)
            feed(&s, start.adding(1))
            feed(&s, start.adding(2))
            let card = s.newFarCard(id, today: start.adding(3))
            XCTAssertEqual(card.flatMap { s.giftWith($0, today: start.adding(3)) }, i == 0 ? .star : nil)
        }
        XCTAssertEqual(s.keepsakes(today: D.adding(30)), [.shell, .leaf, .star])
    }

    // MARK: 沒做的日子

    func testMissedDaysOnlyMakeItLonger() {
        var s = ready()
        go(&s)
        feed(&s, D.adding(3))
        XCTAssertTrue(s.isTraveling(id, today: D.adding(8)))
        feed(&s, D.adding(8))
        XCTAssertTrue(s.isTraveling(id, today: D.adding(8)))
        XCTAssertFalse(s.isTraveling(id, today: D.adding(9)))
        XCTAssertEqual(s.farCards(today: D.adding(9)).count, 2)
    }

    func testLongAbsenceComesHomeAfterOneLunch() {
        var s = ready()
        go(&s)
        let back = D.adding(TripRule.tooLong + 1)
        XCTAssertTrue(s.isTraveling(id, today: back))
        feed(&s, back)
        XCTAssertFalse(s.isTraveling(id, today: back.adding(1)))
        XCTAssertTrue(s.keepsakes(today: back.adding(1)).contains(.star), "東西照樣帶回來")
        XCTAssertTrue(s.rodeHome(id, today: back.adding(1)))
        XCTAssertFalse(s.rodeHome(id, today: back.adding(2)), "只在到家那天說")
    }

    func testBackfillIsNotALunch() {
        var s = ready()
        go(&s)
        feed(&s, D.adding(1), .backfill)
        feed(&s, D.adding(2))
        XCTAssertTrue(s.isTraveling(id, today: D.adding(3)))
    }

    func testShelvedHabitEndsTheTrip() {
        var s = ready()
        go(&s)
        s.pastHabits = [s.habit!]
        s.habit = nil
        XCTAssertNil(s.currentTrip(today: D.adding(1)))
        XCTAssertFalse(s.keepsakes(today: D.adding(9)).contains(.star))
        XCTAssertFalse(s.tripPlaces(today: D.adding(1), outside: .haibian).isEmpty, "氣球不會卡在外面")
    }

    // MARK: 存檔與復原

    func testOldSaveAndRoundTrip() throws {
        var s = ready()
        go(&s)
        s.trips[0].packs = [Lunch(day: D.adding(1), item: .shell), Lunch(day: D.adding(2), item: nil)]
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: data).trips, s.trips)
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        old["trips"] = nil
        let read = try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertEqual(read.trips, [])
        XCTAssertEqual(read.outings, s.outings)
    }

    func testUndoTakesTheLunchBackAndRestoreReturnsIt() {
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let now = Stamp.date("2026-11-26T04:00:00Z")!
        let store = Store(now: { now }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        store.state = ready()
        store.state.ensureSlimes()
        let yesterday: DayKey = store.today.adding(-1)
        go(&store.state, on: yesterday)
        store.logToday()
        store.packLunch(id, .shell)
        XCTAssertEqual(store.state.trips[0].packs, [Lunch(day: store.today, item: .shell)])
        let records = store.state.records
        let far = store.state.trips[0]
        store.undoToday()
        XCTAssertEqual(store.state.trips.count, 1)
        XCTAssertEqual(store.state.trips[0].packs, [])
        store.restore(records, far: far)
        XCTAssertEqual(store.state.trips[0].packs, [Lunch(day: store.today, item: .shell)])
    }

    /// 撤掉一個看過明信片的便當：補上來的那張還要跳
    func testRemovingASeenLunchLetsTheNextCardShow() {
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let now = Stamp.date("2026-11-26T04:00:00Z")!
        let store = Store(now: { now }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        store.state = ready()
        store.state.ensureSlimes()
        let start: DayKey = store.today.adding(-2)
        go(&store.state, on: start)
        store.state.trips[0].seen = 1
        store.logToday()
        store.undoToday()
        XCTAssertEqual(store.state.trips[0].seen, 0)
    }

    func testStartNeedsFeedingAndUndoCancelsIt() {
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let now = Stamp.date("2026-11-26T04:00:00Z")!
        let store = Store(now: { now }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        store.state = ready()
        store.state.ensureSlimes()
        guard let place = store.tripPlaces.first else { return XCTFail("氣球應該來了") }
        store.startTrip(id, to: place)
        XCTAssertEqual(store.state.trips, [], "還沒做")
        store.logToday()
        store.startTrip(id, to: place)
        XCTAssertEqual(store.state.trips.count, 1)
        store.undoToday()
        XCTAssertEqual(store.state.trips, [])
    }
}
