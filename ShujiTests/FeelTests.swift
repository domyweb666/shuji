@testable import Shuji
import XCTest

/// 手感六點的算式（Shuji/Core/FeelMath.swift）：三段震動的時間、橡皮筋、拔地瓜、四問量表、花瓣、指尖的藤
final class FeelTests: XCTestCase {
    func testThreeBeatsEndExactlyWhenTheHoldEnds() {
        XCTAssertEqual((1...FeelMath.holdBeats).map(FeelMath.beatTime), [0.5, 1.0, 1.5])
        XCTAssertEqual(FeelMath.beatTime(FeelMath.holdBeats), FeelMath.holdSeconds)
    }

    func testRubberGetsHeavierAndNeverReachesTheLimit() {
        XCTAssertEqual(FeelMath.rubber(0, limit: 90), 0)
        XCTAssertEqual(FeelMath.rubber(-20, limit: 90), 0)
        var last = 0.0
        var step = Double.infinity
        for d in stride(from: 10.0, through: 400, by: 10) {
            let now = FeelMath.rubber(d, limit: 90)
            XCTAssertGreaterThan(now, last)
            XCTAssertLessThan(now - last, step, "越往上要越重")
            XCTAssertLessThan(now, 90)
            step = now - last
            last = now
        }
    }

    func testScaleFollowsTheFinger() {
        XCTAssertEqual(FeelMath.cell(at: -30, width: 350, count: 7), 1)
        XCTAssertEqual(FeelMath.cell(at: 0, width: 350, count: 7), 1)
        XCTAssertEqual(FeelMath.cell(at: 175, width: 350, count: 7), 4)
        XCTAssertEqual(FeelMath.cell(at: 349, width: 350, count: 7), 7)
        XCTAssertEqual(FeelMath.cell(at: 500, width: 350, count: 7), 7)
        XCTAssertEqual(FeelMath.cell(at: 10, width: 0, count: 7), 1)
    }

    func testScaleStretchesOnlyPastTheEnds() {
        XCTAssertEqual(FeelMath.overshoot(175, width: 350, edge: 22), 0)
        XCTAssertEqual(FeelMath.overshoot(2, width: 350, edge: 22), -20)
        XCTAssertEqual(FeelMath.overshoot(358, width: 350, edge: 22), 30)
        // 往右拉：左邊那格不動，右邊那格動最多，順序不會亂
        let right = (1...7).map { FeelMath.cellShift($0, count: 7, over: 30) }
        XCTAssertEqual(right[0], 0)
        XCTAssertEqual(right, right.sorted())
        XCTAssertGreaterThan(right[6], 0)
        XCTAssertLessThan(right[6], 18)
        let left = (1...7).map { FeelMath.cellShift($0, count: 7, over: -30) }
        XCTAssertEqual(left[6], 0, accuracy: 0.0001)
        XCTAssertEqual(left[0], -right[6], accuracy: 0.0001)
        XCTAssertEqual(FeelMath.cellShift(3, count: 7, over: 0), 0)
    }

    func testPetalsOpenOneAfterAnotherWithinTheTime() {
        for k in 0..<5 {
            XCTAssertEqual(FeelMath.petal(k, of: 5, at: 0), 0)
            XCTAssertEqual(FeelMath.petal(k, of: 5, at: FeelMath.bloomSeconds), 1, accuracy: 0.0001)
        }
        let half = (0..<5).map { FeelMath.petal($0, of: 5, at: 0.4) }
        XCTAssertEqual(half, half.sorted(by: >))
        XCTAssertGreaterThan(half[0], half[4])
    }

    func testTendrilStartsAtTheFingerAndEndsAtTheNode() {
        let finger = CGPoint(x: -40, y: 12)
        let node = CGPoint(x: 96, y: -230)
        let start = Tendril.point(0, from: finger, to: node)
        let end = Tendril.point(1, from: finger, to: node)
        XCTAssertEqual(Double(start.x), -40, accuracy: 0.0001)
        XCTAssertEqual(Double(start.y), 12, accuracy: 0.0001)
        XCTAssertEqual(Double(end.x), 96, accuracy: 0.0001)
        XCTAssertEqual(Double(end.y), -230, accuracy: 0.0001)
    }
}
