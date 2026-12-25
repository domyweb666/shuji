import XCTest
@testable import Shuji

/// 一碰就陷、可以拎（Core/SlimeSoft.swift）：純算式，不用畫面
final class SlimeSoftTests: XCTestCase {
    private let room = SlimeSoft.Bounds(left: 120, right: 120, up: 200)
    private let tick: Double = 1.0 / 60

    private func make() -> SlimeSoft { SlimeSoft(width: 200, height: 180, foot: 0.9) }

    /// 一直算到停下來，回傳算了幾格（最多十秒）
    @discardableResult
    private func run(_ soft: inout SlimeSoft, bounds: SlimeSoft.Bounds, events: inout [SlimeSoft.Event]) -> Int {
        var count: Int = 0
        while !soft.isResting && count < 600 {
            events.append(contentsOf: soft.step(tick, bounds: bounds))
            count += 1
        }
        return count
    }

    private func isFinite(_ p: SlimeSoft.Pose) -> Bool {
        p.dx.isFinite && p.dy.isFinite && p.wide.isFinite && p.tall.isFinite && p.lean.isFinite
            && p.dentX.isFinite && p.dentY.isFinite && p.dent.isFinite
    }

    func testUntouchedIsExactlyTheRestPose() {
        var soft = make()
        XCTAssertTrue(soft.isResting)
        XCTAssertEqual(soft.pose, SlimeSoft.Pose.rest)
        for _ in 0..<30 {
            XCTAssertTrue(soft.step(tick, bounds: room).isEmpty)
        }
        XCTAssertTrue(soft.isResting)
        XCTAssertEqual(soft.pose, SlimeSoft.Pose.rest)
        XCTAssertEqual(soft.pose.wide, 1)
        XCTAssertEqual(soft.pose.tall, 1)
        XCTAssertEqual(soft.pose.dent, 0)
    }

    func testTouchSinksAtOnce() {
        for canLift in [false, true] {
            var soft = make()
            soft.grab(x: 60, y: 50, canLift: canLift)
            // 還沒算下一格就已經陷下去
            XCTAssertFalse(soft.isResting)
            XCTAssertLessThan(soft.pose.tall, 0.9)
            XCTAssertGreaterThan(soft.pose.wide, 1.1)
            XCTAssertGreaterThan(soft.pose.dent, 0.5)
            // 按著不動，穩下來還是陷 15% 以上
            for _ in 0..<60 { soft.step(tick, bounds: room) }
            XCTAssertLessThan(soft.pose.tall, 0.86)
            XCTAssertEqual(soft.pose.dent, 1, accuracy: 0.01)
            XCTAssertFalse(soft.pose.lifted)
        }
    }

    func testDentSitsUnderTheFinger() {
        var soft = make()
        soft.grab(x: 60, y: 50, canLift: false)
        XCTAssertLessThan(soft.pose.dentX, 0.5)
        XCTAssertLessThan(soft.pose.dentY, 0.5)
        var right = make()
        right.grab(x: 150, y: 120, canLift: false)
        XCTAssertGreaterThan(right.pose.dentX, 0.5)
        XCTAssertGreaterThan(right.pose.dentY, soft.pose.dentY)
        // 按在位子外面也夾回身上
        var out = make()
        out.grab(x: -500, y: 900, canLift: false)
        XCTAssertGreaterThanOrEqual(out.pose.dentX, 0)
        XCTAssertLessThanOrEqual(out.pose.dentY, 0.9)
    }

    func testPinchOnlyNeverLeavesHome() {
        var soft = make()
        soft.grab(x: 100, y: 60, canLift: false)
        soft.drag(dx: 900, dy: -900)
        for _ in 0..<120 {
            XCTAssertTrue(soft.step(tick, bounds: room).isEmpty)
            XCTAssertEqual(soft.pose.dx, 0)
            XCTAssertEqual(soft.pose.dy, 0)
            XCTAssertFalse(soft.pose.lifted)
        }
        // 往上拉變高、往右拉頭往右偏
        XCTAssertGreaterThan(soft.pose.tall, 1)
        XCTAssertGreaterThan(soft.pose.lean, 0)
        soft.drag(dx: 0, dy: 300)
        for _ in 0..<120 { soft.step(tick, bounds: room) }
        XCTAssertLessThan(soft.pose.tall, 0.7)
    }

    func testDragFarStaysInsideBounds() {
        var soft = make()
        soft.grab(x: 100, y: 60, canLift: true)
        soft.drag(dx: 5000, dy: -5000)
        for _ in 0..<300 {
            soft.step(tick, bounds: room)
            XCTAssertLessThanOrEqual(soft.pose.dx, room.right)
            XCTAssertGreaterThanOrEqual(soft.pose.dy, -room.up)
        }
        XCTAssertTrue(soft.pose.lifted)
        XCTAssertGreaterThan(soft.pose.dx, room.right * 0.9)
        XCTAssertLessThan(soft.pose.dy, -room.up * 0.9)
        soft.drag(dx: -5000, dy: 5000)
        for _ in 0..<300 {
            soft.step(tick, bounds: room)
            XCTAssertGreaterThanOrEqual(soft.pose.dx, -room.left)
            XCTAssertLessThanOrEqual(soft.pose.dy, 0)
        }
        // 手指壓回窗台下面：放回去了，腳不會比窗台低
        XCTAssertFalse(soft.pose.lifted)
        XCTAssertEqual(soft.pose.dy, 0, accuracy: 0.001)
    }

    func testLiftPopsOnceThenFallsHome() {
        var soft = make()
        var events: [SlimeSoft.Event] = []
        soft.grab(x: 100, y: 60, canLift: true)
        // 拉一點點還黏著，只是變高
        soft.drag(dx: 0, dy: -20)
        for _ in 0..<30 { events.append(contentsOf: soft.step(tick, bounds: room)) }
        XCTAssertTrue(events.isEmpty)
        XCTAssertFalse(soft.pose.lifted)
        XCTAssertEqual(soft.pose.dy, 0)
        // 拉過頭：啵一聲，只一聲
        soft.drag(dx: 90, dy: -150)
        for _ in 0..<90 { events.append(contentsOf: soft.step(tick, bounds: room)) }
        XCTAssertEqual(events, [SlimeSoft.Event.unstick])
        XCTAssertTrue(soft.pose.lifted)
        XCTAssertLessThan(soft.pose.dy, -60)
        XCTAssertGreaterThan(soft.pose.dx, 30)
        XCTAssertGreaterThan(soft.pose.tall, 1)
        // 放開：掉回窗台、有落地、有限格內回到家
        soft.release()
        events = []
        let frames: Int = run(&soft, bounds: room, events: &events)
        XCTAssertLessThan(frames, 600)
        XCTAssertTrue(soft.isResting)
        XCTAssertEqual(soft.pose, SlimeSoft.Pose.rest)
        let landings: [SlimeSoft.Event] = events.filter { $0 != SlimeSoft.Event.unstick }
        XCTAssertFalse(landings.isEmpty)
        XCTAssertEqual(landings.count, events.count, "掉下來不會再啵")
        if case .land(let power)? = landings.first {
            XCTAssertGreaterThan(power, 0)
            XCTAssertLessThanOrEqual(power, 1)
        } else {
            XCTFail("第一個應該是落地")
        }
    }

    func testReleaseAlwaysComesToRest() {
        let drags: [(Double, Double, Bool)] = [
            (0, 0, false), (60, 80, false), (-300, -200, false), (0, 0, true), (0, 400, true), (-80, -10, true), (200, -400, true),
        ]
        for (dx, dy, canLift) in drags {
            var soft = make()
            var events: [SlimeSoft.Event] = []
            soft.grab(x: 100, y: 60, canLift: canLift)
            soft.drag(dx: dx, dy: dy)
            for _ in 0..<45 { soft.step(tick, bounds: room) }
            soft.release()
            let frames: Int = run(&soft, bounds: room, events: &events)
            XCTAssertLessThan(frames, 600, "\(dx), \(dy), \(canLift)")
            XCTAssertEqual(soft.pose, SlimeSoft.Pose.rest, "\(dx), \(dy), \(canLift)")
        }
    }

    func testOddStepsDoNotBlowUp() {
        var soft = make()
        soft.grab(x: 100, y: 60, canLift: true)
        soft.drag(dx: 70, dy: -180)
        let odd: [Double] = [0, -1, Double.nan, Double.infinity, 5, 1.0e-9, 0.5, 1.0 / 3]
        for _ in 0..<40 {
            for dt in odd {
                soft.step(dt, bounds: room)
                XCTAssertTrue(isFinite(soft.pose), "dt \(dt)")
                XCTAssertLessThanOrEqual(soft.pose.dx, room.right)
                XCTAssertGreaterThanOrEqual(soft.pose.dy, -room.up)
            }
        }
        // 不是數字的拖動、空的範圍也不會壞
        soft.drag(dx: Double.nan, dy: Double.infinity)
        soft.step(tick, bounds: SlimeSoft.Bounds.none)
        XCTAssertTrue(isFinite(soft.pose))
        XCTAssertEqual(soft.pose.dx, 0)
        XCTAssertEqual(soft.pose.dy, 0)
        soft.release()
        var events: [SlimeSoft.Event] = []
        run(&soft, bounds: room, events: &events)
        XCTAssertEqual(soft.pose, SlimeSoft.Pose.rest)
        // dt 是 0 的時候什麼都不變
        var still = make()
        still.grab(x: 100, y: 60, canLift: false)
        let before: SlimeSoft.Pose = still.pose
        still.step(0, bounds: room)
        XCTAssertEqual(still.pose, before)
    }

    func testAreaStaysAndShapeStaysInsideLimits() {
        var soft = make()
        var events: [SlimeSoft.Event] = []
        soft.grab(x: 100, y: 60, canLift: true)
        let path: [(Double, Double)] = [(0, 0), (0, 600), (0, -30), (150, -300), (-400, -100), (0, 900)]
        for (dx, dy) in path {
            soft.drag(dx: dx, dy: dy)
            for _ in 0..<40 {
                events.append(contentsOf: soft.step(tick, bounds: room))
                let p: SlimeSoft.Pose = soft.pose
                XCTAssertEqual(p.wide * p.tall, 1, accuracy: 0.0001)
                XCTAssertGreaterThanOrEqual(p.tall, FeelMath.softFlat)
                XCTAssertLessThanOrEqual(p.tall, FeelMath.softTall)
                XCTAssertGreaterThanOrEqual(p.dent, 0)
                XCTAssertLessThanOrEqual(p.dent, 1)
            }
        }
        soft.release()
        var frames: Int = 0
        while !soft.isResting && frames < 600 {
            frames += 1
            soft.step(tick, bounds: room)
            let p: SlimeSoft.Pose = soft.pose
            XCTAssertEqual(p.wide * p.tall, 1, accuracy: 0.0001)
            XCTAssertGreaterThanOrEqual(p.tall, FeelMath.softFlat)
            XCTAssertLessThanOrEqual(p.tall, FeelMath.softTall)
        }
        XCTAssertTrue(soft.isResting)
    }

    func testSoftSquishHasWiderLimitsThanTheOldOne() {
        XCTAssertEqual(FeelMath.squishSoft(dx: 0, dy: 0, size: 190).tall, 1)
        XCTAssertEqual(FeelMath.squishSoft(dx: 40, dy: 80, size: 0).tall, 1)
        let flat = FeelMath.squishSoft(dx: 0, dy: 5000, size: 190)
        let tall = FeelMath.squishSoft(dx: 0, dy: -5000, size: 190)
        XCTAssertEqual(flat.tall, FeelMath.softFlat, accuracy: 0.01)
        XCTAssertGreaterThan(flat.tall, FeelMath.softFlat)
        XCTAssertEqual(tall.tall, FeelMath.softTall, accuracy: 0.02)
        XCTAssertLessThan(tall.tall, FeelMath.softTall)
        XCTAssertEqual(flat.wide * flat.tall, 1, accuracy: 0.0001)
        XCTAssertLessThan(FeelMath.softFlat, FeelMath.squishFlat)
        XCTAssertGreaterThan(FeelMath.softTall, FeelMath.squishTall)
    }

    func testSoftenNeverPassesTheLimit() {
        XCTAssertEqual(SlimeSoft.soften(0, limit: 100), 0)
        XCTAssertEqual(SlimeSoft.soften(50, limit: 0), 0)
        // 一開始幾乎一比一跟手
        XCTAssertEqual(SlimeSoft.soften(5, limit: 200), 5, accuracy: 0.1)
        var last: Double = 0
        for d in stride(from: 10.0, through: 3000, by: 10) {
            let now: Double = SlimeSoft.soften(d, limit: 200)
            XCTAssertGreaterThanOrEqual(now, last)
            XCTAssertLessThanOrEqual(now, 200)
            last = now
        }
    }

    func testScreenshotSamples() {
        let pinch = SlimeSoft.sample(.pinch, width: 200, height: 180, foot: 0.9, scale: 1, bounds: room)
        XCTAssertFalse(pinch.lifted)
        XCTAssertEqual(pinch.dy, 0)
        XCTAssertLessThan(pinch.tall, 0.9)
        XCTAssertGreaterThan(pinch.dent, 0.9)
        XCTAssertLessThan(pinch.dentX, 0.5)
        let lift = SlimeSoft.sample(.lift, width: 200, height: 180, foot: 0.9, scale: 1, bounds: room)
        XCTAssertTrue(lift.lifted)
        XCTAssertLessThan(lift.dy, -60)
        XCTAssertGreaterThan(lift.tall, 1)
    }
}
