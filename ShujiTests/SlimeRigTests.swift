import XCTest
@testable import Shuji

/// 窗台那隻接捏捏史萊姆的物理（Shuji/Rig）：量外形、對位置、要不要回家的純算式，加上物理本體跑不跑得動
final class SlimeRigTests: XCTestCase {
    /// 一張中間有一個實心圓的透明度圖
    private func disc(side: Int, radius: Double) -> [UInt8] {
        var alpha: [UInt8] = [UInt8](repeating: 0, count: side * side)
        let mid: Double = Double(side) / 2
        for y in 0..<side {
            for x in 0..<side where hypot(Double(x) - mid, Double(y) - mid) <= radius {
                alpha[y * side + x] = 255
            }
        }
        return alpha
    }

    func testCentreOfDisc() {
        let alpha = disc(side: 120, radius: 40)
        let mid = SlimeRigMath.centre(alpha: alpha, wide: 120, tall: 120)
        XCTAssertNotNil(mid)
        XCTAssertEqual(mid?.x ?? 0, 60, accuracy: 1)
        XCTAssertEqual(mid?.y ?? 0, 60, accuracy: 1)
        XCTAssertEqual(Double(mid?.bottom ?? 0), 100, accuracy: 1)
    }

    func testCentreOfEmptyIsNil() {
        let alpha: [UInt8] = [UInt8](repeating: 0, count: 100)
        XCTAssertNil(SlimeRigMath.centre(alpha: alpha, wide: 10, tall: 10))
        XCTAssertNil(SlimeRigMath.centre(alpha: [], wide: 10, tall: 10))
    }

    func testProfileOfDisc() {
        let alpha = disc(side: 120, radius: 40)
        let ring = SlimeRigMath.profile(alpha: alpha, wide: 120, tall: 120, cx: 60, cy: 60, rays: 72)
        XCTAssertEqual(ring.count, 72)
        for r in ring { XCTAssertEqual(r, 40, accuracy: 2) }
        // 平均半徑是 0.98 個 R
        XCTAssertEqual(SlimeRigMath.radius(ring), 40 / SlimeRigTune.shapeMean, accuracy: 2)
        let box = SlimeRigMath.box(ring)
        XCTAssertEqual(box.minX, -40, accuracy: 2)
        XCTAssertEqual(box.maxX, 40, accuracy: 2)
        XCTAssertEqual(box.minY, -40, accuracy: 2)
        XCTAssertEqual(box.maxY, 40, accuracy: 2)
    }

    func testProfileStopsAtGap() {
        // 圓外面隔一段再放一顆小點：不算進身體
        var alpha = disc(side: 160, radius: 30)
        for y in 78..<82 { for x in 150..<156 { alpha[y * 160 + x] = 255 } }
        let ring = SlimeRigMath.profile(alpha: alpha, wide: 160, tall: 160, cx: 80, cy: 80, rays: 36)
        XCTAssertEqual(ring[0], 30, accuracy: 2)
    }

    func testSmoothKeepsFlatRing() {
        let flat: [Double] = [Double](repeating: 5, count: 24)
        XCTAssertEqual(SlimeRigMath.smooth(flat, span: 3), flat)
        var spike = flat
        spike[4] = 50
        let out = SlimeRigMath.smooth(spike, span: 3)
        XCTAssertLessThan(out[4], 20)
        XCTAssertEqual(out[14], 5, accuracy: 0.001)
    }

    func testFit() {
        XCTAssertEqual(SlimeRigMath.fit(5, from: 0, 10, to: 100, 200), 150, accuracy: 0.001)
        XCTAssertEqual(SlimeRigMath.fit(0, from: 0, 10, to: 100, 200), 100, accuracy: 0.001)
        // 外框沒有寬度：放中間，不會除以零
        XCTAssertEqual(SlimeRigMath.fit(3, from: 2, 2, to: 100, 200), 150, accuracy: 0.001)
    }

    func testInsideAndTurning() {
        let square: [(x: Double, y: Double)] = [(x: 0, y: 0), (x: 10, y: 0), (x: 10, y: 10), (x: 0, y: 10)]
        XCTAssertTrue(SlimeRigMath.inside(5, 5, square))
        XCTAssertFalse(SlimeRigMath.inside(15, 5, square))
        XCTAssertFalse(SlimeRigMath.inside(5, 5, [(x: 0, y: 0), (x: 1, y: 1)]))
        XCTAssertGreaterThan(SlimeRigMath.turning(square), 0)
        XCTAssertLessThan(SlimeRigMath.turning(Array(square.reversed())), 0)
    }

    func testShouldHome() {
        XCTAssertFalse(SlimeRigMath.shouldHome(calm: 0.1, idle: 0.5, twin: false))
        XCTAssertTrue(SlimeRigMath.shouldHome(calm: SlimeRigTune.calmSeconds, idle: 1, twin: false))
        // 沒停穩也不會一直等
        XCTAssertTrue(SlimeRigMath.shouldHome(calm: 0, idle: SlimeRigTune.idleMost, twin: false))
        // 分成兩隻：等牠們自己合回去，等太久才收
        XCTAssertFalse(SlimeRigMath.shouldHome(calm: 5, idle: 5, twin: true))
        XCTAssertTrue(SlimeRigMath.shouldHome(calm: 0, idle: SlimeRigTune.twinMost, twin: true))
    }

    func testIsTap() {
        XCTAssertTrue(SlimeRigMath.isTap(seconds: 0.1, travel: 2, fingers: 1))
        XCTAssertFalse(SlimeRigMath.isTap(seconds: 0.5, travel: 2, fingers: 1))
        XCTAssertFalse(SlimeRigMath.isTap(seconds: 0.1, travel: 30, fingers: 1))
        XCTAssertFalse(SlimeRigMath.isTap(seconds: 0.1, travel: 2, fingers: 2))
    }

    // MARK: 物理本體

    private final class Finger {}

    /// 圓的身體，窗台線在 400，左右牆在 2 和 398
    private func makeRig() -> SlimeRig {
        let rig = SlimeRig(params: SlimeRigTune.params())
        rig.labNoSave = true
        rig.hostShape = [Double](repeating: 1, count: 90)
        rig.hostR = 60
        rig.hostSill = (floor: 400, left: 2, right: 398)
        rig.setup(width: 400, height: 500)
        return rig
    }

    private func isFinite(_ rig: SlimeRig) -> Bool {
        let p = rig.labParticles()
        return p.x.allSatisfy { $0.isFinite } && p.y.allSatisfy { $0.isFinite }
    }

    func testRigStandsOnTheSill() {
        let rig = makeRig()
        XCTAssertGreaterThan(rig.N, 10)
        XCTAssertEqual(rig.R, 60, accuracy: 0.001)
        XCTAssertEqual(rig.skinTri.count % 3, 0)
        XCTAssertFalse(rig.skinTri.isEmpty)
        // 一開始就站在窗台線上、左右在正中間
        let p = rig.labParticles()
        let low: Double = rig.bnd.map { p.y[$0] }.max() ?? 0
        XCTAssertEqual(low, 400, accuracy: 1.5)
        let mid: Double = p.x.reduce(0, +) / Double(p.x.count)
        XCTAssertEqual(mid, 200, accuracy: 1.5)
        // 外形照給的那一圈：外緣離中心大約一個 R
        let rest = rig.skinRest
        for i in rig.bnd {
            XCTAssertEqual(hypot(rest.x[i], rest.y[i]), 60, accuracy: 6)
        }
    }

    func testRigSurvivesTwoFingerPull() {
        let rig = makeRig()
        let left = Finger()
        let right = Finger()
        let c = rig.centroid
        rig.touchBegan(ObjectIdentifier(left), x: c.x - 25, y: c.y, time: 0)
        rig.touchBegan(ObjectIdentifier(right), x: c.x + 25, y: c.y, time: 0)
        // 兩根手指往兩邊拉開、撐住
        for step in 0..<240 {
            let far: Double = min(120, Double(step) * 2)
            rig.touchMoved(ObjectIdentifier(left), x: c.x - 25 - far, y: c.y - far * 0.3,
                           predictedX: nil, predictedY: nil, distance: 2)
            rig.touchMoved(ObjectIdentifier(right), x: c.x + 25 + far, y: c.y - far * 0.3,
                           predictedX: nil, predictedY: nil, distance: 2)
            rig.update(1.0 / 60)
            XCTAssertTrue(isFinite(rig), "第 \(step) 格")
        }
        rig.touchEnded(ObjectIdentifier(left), time: 4)
        rig.touchEnded(ObjectIdentifier(right), time: 4)
        for _ in 0..<600 { rig.update(1.0 / 60) }
        XCTAssertTrue(isFinite(rig))
        XCTAssertEqual(rig.skinTri.count % 3, 0)
        // 放開之後不會掉到窗台線下面
        let p = rig.labParticles()
        let low: Double = rig.bnd.map { p.y[$0] }.max() ?? 0
        XCTAssertLessThan(low, 406)
    }

    func testRigLiftAndDrop() {
        let rig = makeRig()
        let finger = Finger()
        let c = rig.centroid
        rig.touchBegan(ObjectIdentifier(finger), x: c.x, y: c.y, time: 0)
        for step in 0..<90 {
            rig.touchMoved(ObjectIdentifier(finger), x: c.x + Double(step), y: c.y - Double(step) * 2.5,
                           predictedX: nil, predictedY: nil, distance: 3)
            rig.update(1.0 / 60)
        }
        rig.touchEnded(ObjectIdentifier(finger), time: 1.5)
        for _ in 0..<480 { rig.update(1.0 / 60) }
        XCTAssertTrue(isFinite(rig))
        let p = rig.labParticles()
        let low: Double = rig.bnd.map { p.y[$0] }.max() ?? 0
        XCTAssertLessThan(low, 406)
    }
}
