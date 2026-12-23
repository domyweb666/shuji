import XCTest
@testable import Shuji

/// 彈出窗外：落腳處、飛的路、出門紀錄、明信片
@MainActor
final class FlingTests: XCTestCase {
    private let id = "hab-a"
    private var clock = Stamp.date("2026-11-26T04:00:00Z")!

    private func makeStore() -> Store {
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let s = Store(now: { [unowned self] in self.clock }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        s.state.habit = Habit(floor: "打開檔案寫一句", trigger: "刷完牙", planted: s.today.adding(-20), id: id)
        s.state.ensureSlimes()
        return s
    }

    private func feed(_ s: Store, _ day: DayKey) {
        s.state.records.append(DayRecord(id: "rec-\(day.string)", habit: id, kind: .done, day: day, at: nil, tz: nil, source: .hold))
    }

    // MARK: 落腳處

    func testSpotTable() {
        XCTAssertEqual(HomeSpot.all.count, 50)
        XCTAssertEqual(Set(HomeSpot.all.map(\.id)).count, 50)
        for view in HomeView.allCases { XCTAssertEqual(HomeSpot.of(view).count, 5, view.rawValue) }
        for s in HomeSpot.all {
            // 頭不能切到、不能掉到窗台下面
            XCTAssertGreaterThan(s.y - s.size * 0.85 * FlingPath.aspect, 0.03, s.id)
            XCTAssertLessThanOrEqual(s.y, 0.9, s.id)
            XCTAssertFalse(s.first.isEmpty || s.again.isEmpty || s.first == s.again, s.id)
        }
    }

    // MARK: 飛

    /// 每一種拉法都會落在五個地方之一，每個地方都彈得到，不會飛太久
    func testEveryPullLandsAndEverySpotIsReachable() throws {
        for view in HomeView.allCases {
            let spots = HomeSpot.of(view)
            for y0 in [1.05, 1.09, 1.15] {
                var hit = Set<String>()
                for f in stride(from: 0.2, through: 1.0, by: 0.05) {
                    for a in stride(from: -1.0, through: 1.0, by: 0.1) {
                        let pull = FlingPull(dx: -sin(a) * f * 150, dy: cos(a) * f * 150)
                        guard pull.armed else { continue }
                        let path = try XCTUnwrap(FlingPath(pull, from: y0, home: 0.42, spots: spots))
                        hit.insert(path.spot.id)
                        XCTAssertLessThan(path.duration, 3.5)
                        let end = path.frame(at: 99)
                        XCTAssertEqual(end.x, path.spot.x, accuracy: 0.001)
                        XCTAssertEqual(end.y, path.spot.y, accuracy: 0.001)
                        XCTAssertEqual(end.width, path.spot.size, accuracy: 0.001)
                    }
                }
                XCTAssertEqual(hit.count, 5, "\(view.rawValue) 有彈不到的：\(spots.map(\.id).filter { !hit.contains($0) })")
            }
        }
    }

    func testPull() {
        // 往左下拉，往右飛
        XCTAssertGreaterThan(FlingPull(dx: -60, dy: 100).angle, 0)
        XCTAssertFalse(FlingPull(dx: 0, dy: 10).armed)
        XCTAssertFalse(FlingPull(dx: 0, dy: -100).armed)
        XCTAssertTrue(FlingPull(dx: 0, dy: 100).armed)
        XCTAssertEqual(FlingPull(dx: 0, dy: 900).force, 1, accuracy: 0.001)
        XCTAssertNil(FlingPath(FlingPull(dx: 0, dy: 100), from: 1.1, home: 0.4, spots: []))
    }

    /// 彈弓門檻：往下拉超過 80 點才算，不到的當成捏一下
    func testPullNeedsEightyPointsDown() {
        XCTAssertEqual(FlingRule.pullDown, 80)
        XCTAssertFalse(FlingPull(dx: 0, dy: 26).armed, "舊門檻 26 不算了")
        XCTAssertFalse(FlingPull(dx: 0, dy: 60).armed)
        XCTAssertFalse(FlingPull(dx: 0, dy: 80).armed, "剛好 80 還不算，要超過")
        XCTAssertTrue(FlingPull(dx: 0, dy: 81).armed)
        XCTAssertTrue(FlingPull(dx: 0, dy: FlingPull.full).armed)
        XCTAssertFalse(FlingPull(dx: 0, dy: -200).armed, "往上拉不算")
    }

    /// 往下的量要大於橫向的量：斜著拉太橫的是捏，不是彈
    func testPullMustBeMoreDownThanSideways() {
        XCTAssertTrue(FlingPull(dx: 60, dy: 100).armed)
        XCTAssertTrue(FlingPull(dx: -99, dy: 100).armed)
        XCTAssertFalse(FlingPull(dx: 100, dy: 100).armed, "一樣多不算")
        XCTAssertFalse(FlingPull(dx: -140, dy: 100).armed)
        XCTAssertFalse(FlingPull(dx: 200, dy: 90).armed)
        XCTAssertFalse(FlingPull(dx: 150, dy: 0).armed, "橫著拉不算")
        // 會飛的都不會歪超過 45 度
        for dx in stride(from: -150.0, through: 150, by: 10) {
            let pull = FlingPull(dx: dx, dy: 120)
            if pull.armed { XCTAssertLessThan(abs(pull.angle), Double.pi / 4 + 0.001, "\(dx)") }
        }
    }

    func testBellRings() throws {
        let bell = FlingPath.Bell(x: 0.5, y: 0.5, reach: 0.05)
        let path = try XCTUnwrap(FlingPath(FlingPull(dx: 0, dy: 150), from: 1.09, home: 0.42, spots: HomeSpot.of(.jingyu), bell: bell))
        XCTAssertEqual(path.events.filter { $0.bump == .bell }.count, 1)
    }

    // MARK: 出門、回來

    func testNeedsFeedingAndOnlyOncePerDay() {
        let s = makeStore()
        let spot = HomeSpot.of(.jingyu)[0]
        s.sendOut(id, to: spot)
        XCTAssertTrue(s.state.outings.isEmpty, "沒做不能出門")
        feed(s, s.today)
        s.sendOut(id, to: spot)
        s.sendOut(id, to: HomeSpot.of(.jingyu)[1])
        XCTAssertEqual(s.state.outings.map(\.spot), [spot.id])
        XCTAssertEqual(s.state.outSpot(id, today: s.today), spot)
        XCTAssertTrue(s.state.postcards(today: s.today).isEmpty, "明天才有明信片")
    }

    func testPostcardNextDayThenSeen() {
        let s = makeStore()
        let spot = HomeSpot.of(.jingyu)[0]
        feed(s, s.today)
        s.sendOut(id, to: spot)
        let went = s.today
        clock = clock.addingTimeInterval(86_400)
        s.refreshToday()
        XCTAssertNil(s.state.outSpot(id, today: s.today))
        XCTAssertEqual(s.state.newPostcard(id, today: s.today), Postcard(spot: spot, habit: id, day: went))
        XCTAssertNil(s.state.homecomingLine(id, today: s.today))
        s.markPostcardSeen(id)
        XCTAssertNil(s.state.newPostcard(id, today: s.today))
        XCTAssertEqual(s.state.postcards(today: s.today).count, 1)
    }

    // MARK: 玩三分鐘就回窗台

    /// 彈出去記下幾點出門；玩 FlingRule.playSeconds 就回來，明信片照舊隔天給
    func testComesHomeAfterThreeMinutes() throws {
        XCTAssertEqual(FlingRule.playSeconds, 180)
        let s = makeStore()
        let spot = HomeSpot.of(.jingyu)[0]
        feed(s, s.today)
        s.sendOut(id, to: spot)
        XCTAssertEqual(try XCTUnwrap(s.state.outings.last?.leftAt), clock.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(s.state.playingSpot(id, today: s.today, now: clock), spot)
        XCTAssertEqual(try XCTUnwrap(s.state.playLeft(id, today: s.today, now: clock)), 180, accuracy: 0.001)

        clock = clock.addingTimeInterval(179)
        XCTAssertEqual(s.state.playingSpot(id, today: s.today, now: clock), spot, "還沒滿三分鐘，還在外面")
        XCTAssertEqual(try XCTUnwrap(s.state.playLeft(id, today: s.today, now: clock)), 1, accuracy: 0.001)

        clock = clock.addingTimeInterval(1)
        XCTAssertNil(s.state.playingSpot(id, today: s.today, now: clock), "滿三分鐘回窗台")
        XCTAssertNil(s.state.playLeft(id, today: s.today, now: clock))
        XCTAssertEqual(s.state.outSpot(id, today: s.today), spot, "今天去過哪裡還記得，窗外那一扇不換")
        XCTAssertTrue(s.state.postcards(today: s.today).isEmpty, "明信片還是明天才有")
    }

    /// 回來之後可以捏（牠在窗台上）、不能再彈：一天只有一次
    func testBackHomeCannotFlingAgain() {
        let s = makeStore()
        let spots = HomeSpot.of(.jingyu)
        XCTAssertFalse(s.state.wentOut(id, today: s.today))
        feed(s, s.today)
        XCTAssertTrue(s.state.canFling(id, today: s.today), "做完才有「出去玩」")
        s.sendOut(id, to: spots[0])
        clock = clock.addingTimeInterval(FlingRule.playSeconds + 5)
        XCTAssertNil(s.state.playingSpot(id, today: s.today, now: clock), "牠回窗台了，捏得到")
        XCTAssertTrue(s.state.wentOut(id, today: s.today))
        XCTAssertFalse(s.state.canFling(id, today: s.today), "回來後沒有「出去玩」")
        s.sendOut(id, to: spots[1])
        XCTAssertEqual(s.state.outings.map(\.spot), [spots[0].id], "再送一次也不算")
    }

    /// 沒做今天的不能出去玩
    func testNotDoneCannotGoOut() {
        let s = makeStore()
        XCTAssertFalse(s.state.canFling(id, today: s.today))
        XCTAssertNil(s.state.playingSpot(id, today: s.today, now: clock))
    }

    /// 舊存檔的出門紀錄沒有時間：當成已經回窗台，欄位不寫也讀得進來
    func testOldOutingWithoutTimeCountsAsHome() throws {
        let s = makeStore()
        feed(s, s.today)
        s.state.outings = [Outing(habit: id, day: s.today, spot: "jingyu.whale")]
        XCTAssertNil(s.state.playingSpot(id, today: s.today, now: clock))
        XCTAssertFalse(s.state.canFling(id, today: s.today))
        let old = Data(#"{"habit":"hab-a","day":"2026-11-26","spot":"jingyu.whale"}"#.utf8)
        let outing = try JSONDecoder().decode(Outing.self, from: old)
        XCTAssertNil(outing.leftAt)
        XCTAssertEqual(outing.spot, "jingyu.whale")
        let plain = String(decoding: try JSONEncoder().encode(outing), as: UTF8.self)
        XCTAssertFalse(plain.contains("leftAt"), "沒有時間就不寫這一欄")
        // 有時間的存得進去、讀得回來
        var timed = outing
        timed.leftAt = 1_795_000_000
        XCTAssertEqual(try JSONDecoder().decode(Outing.self, from: JSONEncoder().encode(timed)), timed)
    }

    /// 手機時間被往回調很多：不會卡在外面一整天
    func testClockMovedBackDoesNotStrand() {
        let s = makeStore()
        feed(s, s.today)
        s.sendOut(id, to: HomeSpot.of(.jingyu)[0])
        XCTAssertNil(s.state.playingSpot(id, today: s.today, now: clock.addingTimeInterval(-3600)))
        XCTAssertNotNil(s.state.playingSpot(id, today: s.today, now: clock.addingTimeInterval(-2)), "差一點點的不算")
    }

    /// 又去同一個地方：不多一張，講另一句
    func testSecondVisitGivesLineNotCard() {
        let s = makeStore()
        let spot = HomeSpot.of(.jingyu)[0]
        s.state.outings = [Outing(habit: id, day: s.today.adding(-3), spot: spot.id, seen: true),
                           Outing(habit: id, day: s.today.adding(-1), spot: spot.id)]
        XCTAssertEqual(s.state.postcards(today: s.today).count, 1)
        XCTAssertNil(s.state.newPostcard(id, today: s.today))
        XCTAssertEqual(s.state.homecomingLine(id, today: s.today), spot.again)
    }

    /// 復原今天那一次：出的門一起收回；還原一起回來（出門時間也一起回來）
    func testUndoTakesTripBack() {
        let s = makeStore()
        feed(s, s.today)
        s.sendOut(id, to: HomeSpot.of(.jingyu)[2])
        s.undoToday()
        XCTAssertTrue(s.state.outings.isEmpty)
        s.tapToastAction()
        XCTAssertEqual(s.state.outings.count, 1)
        XCTAssertNotNil(s.state.outings.first?.leftAt)
        XCTAssertTrue(s.state.didLog(id, on: s.today))
    }

    // MARK: 存檔

    func testOldSaveAndRoundTrip() throws {
        let s = makeStore()
        s.state.outings = [Outing(habit: id, day: s.today, spot: "jingyu.whale")]
        let data = try JSONEncoder().encode(s.state)
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: data).outings, s.state.outings)
        var obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        obj["outings"] = nil
        let old = try JSONDecoder().decode(AppState.self, from: JSONSerialization.data(withJSONObject: obj))
        XCTAssertTrue(old.outings.isEmpty)
        XCTAssertEqual(old.habit?.id, id)
    }
}
