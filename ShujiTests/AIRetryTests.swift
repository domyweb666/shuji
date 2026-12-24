import XCTest
@testable import Shuji

/// 送去習慣史萊姆的伺服器：出錯怎麼重送、request_id 什麼時候換、時間補正、排隊。都不碰網路。
@MainActor
final class AIRetryTests: XCTestCase {
    // MARK: 每個錯誤代碼怎麼處理

    /// 金鑰被伺服器清掉：換新的再送，只換一次
    func testNotRegisteredRenewsKeyOnce() {
        var r = AIRetry()
        XCTAssertEqual(r.afterError("not_registered"), .newKey)
        XCTAssertEqual(r.afterError("not_registered"), .stop)
    }

    /// 簽章不過：同一把重簽、換金鑰、停
    func testAttestFailedSignsAgainBeforeRenewing() {
        var r = AIRetry()
        XCTAssertEqual(r.afterError("attest_failed"), .resend)
        XCTAssertEqual(r.afterError("attest_failed"), .newKey)
        XCTAssertEqual(r.afterError("attest_failed"), .stop)
    }

    /// 兩種驗證錯誤混著來，金鑰還是只換一次
    func testKeyIsRenewedOnlyOnceAcrossErrors() {
        var a = AIRetry()
        XCTAssertEqual(a.afterError("not_registered"), .newKey)
        XCTAssertEqual(a.afterError("attest_failed"), .resend)
        XCTAssertEqual(a.afterError("attest_failed"), .stop)

        var b = AIRetry()
        XCTAssertEqual(b.afterError("attest_failed"), .resend)
        XCTAssertEqual(b.afterError("not_registered"), .newKey)
        XCTAssertEqual(b.afterError("attest_failed"), .stop)
    }

    /// 上一次還在想：每 5 秒問一次，等滿 90 秒就停
    func testBusyWaitsThenGivesUp() {
        var r = AIRetry()
        var waited = 0
        for _ in 0..<AIRetry.busyLimit {
            XCTAssertEqual(r.afterError("busy"), .wait(seconds: 5))
            waited += 5
        }
        XCTAssertEqual(waited, 90)
        XCTAssertEqual(r.afterError("busy"), .stop)
    }

    /// 網路斷、逾時：再送一次就停
    func testLostConnectionResendsOnce() {
        var r = AIRetry()
        XCTAssertEqual(r.afterLost(), .resend)
        XCTAssertEqual(r.afterLost(), .stop)
    }

    /// 再送也一樣的、會再花一次錢的：直接給使用者看
    func testOtherErrorsStop() {
        let codes: [String?] = ["bad_request", "needs_full", "rate_limited", "bad_output", "unavailable", "沒看過的", nil]
        for code in codes {
            var r = AIRetry()
            XCTAssertEqual(r.afterError(code), .stop, code ?? "沒有代碼")
        }
    }

    /// 伺服器輪流回每一種錯，也一定會停
    func testAlwaysStops() {
        var r = AIRetry()
        var sent = 1
        let codes: [String] = ["busy", "not_registered", "attest_failed", "already_done", "request_mismatch"]
        for i in 0..<1000 {
            let step: AIRetry.Step
            switch i % 7 {
            case 5: step = r.afterLost()
            case 6: step = r.afterError("bad_request", now: 1)
            default: step = r.afterError(codes[i % 7])
            }
            if step != .stop { sent += 1 }
        }
        // 等 18 次、斷線 1、時間 1、重簽 1、換金鑰 1、換編號 1，加第一次
        XCTAssertEqual(sent, 24)
    }

    // MARK: request_id

    /// 伺服器只收標準的 UUID；按一次一個
    func testRequestIdIsNewForEveryPress() {
        let a = AIRetry()
        let b = AIRetry()
        XCTAssertNotNil(UUID(uuidString: a.requestId))
        XCTAssertNotEqual(a.requestId, b.requestId)
    }

    /// 自動重送沿用同一個，伺服器才不會重複扣次數
    func testRequestIdStaysForAutomaticResend() {
        var r = AIRetry()
        let first: String = r.requestId
        _ = r.afterLost()
        _ = r.afterError("busy")
        _ = r.afterError("attest_failed")
        _ = r.afterError("not_registered")
        _ = r.afterError("bad_request", now: 1_798_084_800)
        XCTAssertEqual(r.requestId, first)
    }

    /// 這個編號不能再用了：換新的再送，只換一次
    func testRequestIdChangesWhenServerSaysSo() {
        for code in ["already_done", "request_mismatch"] {
            var r = AIRetry()
            let first: String = r.requestId
            XCTAssertEqual(r.afterError(code), .resend, code)
            let second: String = r.requestId
            XCTAssertNotEqual(second, first, code)
            XCTAssertNotNil(UUID(uuidString: second), code)
            XCTAssertEqual(r.afterError(code), .stop, code)
            XCTAssertNotEqual(r.requestId, second, "\(code)：撞到的編號不留到下次按")
        }
    }

    // MARK: 再試一次

    /// 假的伺服器：做完一次就扣一次，同一個編號不重複扣
    private struct FakeServer {
        var charged: Set<String> = []
        mutating func done(_ requestId: String) { charged.insert(requestId) }
    }

    private func floorInput(_ goal: String) -> PlanInput {
        PlanInput(step: .floor, goal: goal, floor: "", trigger: "", exclude: [])
    }

    /// 伺服器做完了但手機沒收到，按「再試一次」不會多扣；成功之後再按才是新的一次
    func testRetryAfterLostAnswerIsNotChargedTwice() throws {
        let unfinished = OpenRequests()
        var server = FakeServer()

        // 第一次按：兩次都做完了，回覆都沒到
        let first: Data = try OpenRequests.content(.plan, floorInput("每天看書"))
        var a = AIRetry(requestId: unfinished.requestId(for: first))
        server.done(a.requestId)
        XCTAssertEqual(a.afterLost(), .resend)
        server.done(a.requestId)
        XCTAssertEqual(a.afterLost(), .stop)
        unfinished.finish(first, requestId: a.requestId, answered: false)

        // 再試一次：內容重新組，還是認得出來是同一次
        let again: Data = try OpenRequests.content(.plan, floorInput("每天看書"))
        let b = AIRetry(requestId: unfinished.requestId(for: again))
        XCTAssertEqual(b.requestId, a.requestId)
        server.done(b.requestId)
        unfinished.finish(again, requestId: b.requestId, answered: true)
        XCTAssertEqual(server.charged.count, 1)

        let c = AIRetry(requestId: unfinished.requestId(for: again))
        server.done(c.requestId)
        XCTAssertEqual(server.charged.count, 2, "成功過再按，是新的一次")
    }

    /// 等太久、AI 或伺服器出錯：再按一次都沿用
    func testRetryKeepsIdAfterServerTrouble() throws {
        let content: Data = try OpenRequests.content(.plan, floorInput("每天看書"))
        for code in ["busy", "bad_output", "unavailable"] {
            let unfinished = OpenRequests()
            var r = AIRetry(requestId: unfinished.requestId(for: content))
            while r.afterError(code) != .stop {}
            unfinished.finish(content, requestId: r.requestId, answered: false)
            XCTAssertEqual(unfinished.requestId(for: content), r.requestId, code)
        }
    }

    /// 按了取消又馬上再按：前一次還沒收尾，也是同一個編號
    func testPressAgainRightAfterCancelKeepsId() throws {
        let unfinished = OpenRequests()
        let content: Data = try OpenRequests.content(.plan, floorInput("每天看書"))
        let first: String = unfinished.requestId(for: content)
        XCTAssertEqual(unfinished.requestId(for: content), first)
    }

    /// 改了內容、換了任務是新的；換過編號的，下次用換過的那個
    func testRetryIdFollowsContent() throws {
        let unfinished = OpenRequests()
        let read: Data = try OpenRequests.content(.plan, floorInput("每天看書"))
        let run: Data = try OpenRequests.content(.plan, floorInput("每天跑步"))
        XCTAssertNotEqual(read, run)
        XCTAssertNotEqual(read, try OpenRequests.content(.plant, floorInput("每天看書")))

        var r = AIRetry(requestId: unfinished.requestId(for: read))
        let old: String = r.requestId
        XCTAssertEqual(r.afterError("already_done"), .resend)
        _ = r.afterLost()
        _ = r.afterLost()
        unfinished.finish(read, requestId: r.requestId, answered: false)
        XCTAssertNotEqual(unfinished.requestId(for: read), old)
        XCTAssertEqual(unfinished.requestId(for: read), r.requestId)
        XCTAssertNotEqual(unfinished.requestId(for: run), r.requestId)
    }

    // MARK: 手機有購買紀錄，伺服器說沒買

    /// 重拿一次交易就好，編號沿用；還是不行就停，畫面照舊給「看完整版」
    func testPurchaseIsCheckedOnce() {
        var r = AIRetry()
        let first: String = r.requestId
        XCTAssertEqual(r.afterError("needs_full", bought: true), .checkPurchase)
        XCTAssertEqual(r.afterError("needs_full", bought: true), .stop)
        XCTAssertEqual(r.requestId, first)

        var free = AIRetry()
        XCTAssertEqual(free.afterError("needs_full", bought: false), .stop, "本來就沒買，不用重拿")
    }

    func testOnlyDifferentPurchaseIsWorthResending() {
        XCTAssertTrue(AIRetry.isNewPurchase("new", sent: "old"))
        XCTAssertFalse(AIRetry.isNewPurchase("old", sent: "old"))
        XCTAssertFalse(AIRetry.isNewPurchase(nil, sent: "old"), "退款了")
    }

    // MARK: 手機時間不準

    func testClockIsFixedOnce() {
        var r = AIRetry()
        XCTAssertEqual(r.afterError("bad_request", now: 1_798_084_800), .fixClock(now: 1_798_084_800))
        XCTAssertEqual(r.afterError("bad_request", now: 1_798_084_801), .stop)
    }

    func testClockFollowsServer() {
        var clock = ServerClock()
        let phone = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(clock.ts(phone), 1_000_000)
        // 手機慢一小時
        clock.set(server: 1_003_600, phone: phone)
        XCTAssertEqual(clock.ts(phone), 1_003_600)
        XCTAssertEqual(clock.ts(phone.addingTimeInterval(10)), 1_003_610)
        // 使用者把手機時間調好了：照新的差距算，不是疊上去
        let fixed = Date(timeIntervalSince1970: 1_003_700)
        clock.set(server: 1_003_700, phone: fixed)
        XCTAssertEqual(clock.offset, 0)
    }

    // MARK: 送出去的 JSON

    private func json(ts: Int, id: String) throws -> [String: Any] {
        let input = PlanInput(step: .floor, goal: "每天看書", floor: "", trigger: "", exclude: [])
        let envelope = AIEnvelope(ts: ts, habit_id: "hab-1", account: "a", request_id: id, full_jws: "x.y.z", input: input)
        let raw: Any = try JSONSerialization.jsonObject(with: JSONEncoder().encode(envelope))
        return try XCTUnwrap(raw as? [String: Any])
    }

    func testBodyFields() throws {
        let body: [String: Any] = try json(ts: 1_798_084_800, id: "b")
        XCTAssertEqual(Set(body.keys), ["ts", "habit_id", "account", "request_id", "full_jws", "input"])
        XCTAssertEqual(body["ts"] as? Int, 1_798_084_800)
        XCTAssertEqual(body["request_id"] as? String, "b")
        XCTAssertEqual(body["account"] as? String, "a")
        XCTAssertEqual(body["full_jws"] as? String, "x.y.z")
        let input: [String: Any] = try XCTUnwrap(body["input"] as? [String: Any])
        XCTAssertEqual(Set(input.keys), ["step", "goal", "floor", "trigger", "rival", "exclude"])
        XCTAssertEqual(input["goal"] as? String, "每天看書")
    }

    /// 409 等到最後還是不行，用伺服器的那句
    func testBusyMessageComesFromServer() {
        let body = Data(#"{"ok":false,"error":"busy","message":"上一次還在想，等一下再試。"}"#.utf8)
        let f = AIClient.serverFailure(body, status: 409)
        XCTAssertEqual(f.message, "上一次還在想，等一下再試。")
        XCTAssertFalse(f.needsFull)
        XCTAssertFalse(f.rateLimited)
    }

    // MARK: 排隊

    @MainActor
    private final class Record {
        var seen: [Int] = []
    }

    /// 等到排隊的人數對了再往下
    private func waitForLine(_ count: Int, _ queue: SendQueue) async {
        for _ in 0..<1000 {
            if queue.waitingCount == count { return }
            await Task.yield()
        }
        XCTFail("排隊的人數一直不是 \(count)")
    }

    private func line(_ n: Int, _ queue: SendQueue, _ record: Record) -> Task<Void, Error> {
        Task { @MainActor in
            try await queue.enter()
            record.seen.append(n)
            await Task.yield()
            queue.leave()
        }
    }

    func testQueueGoesOneByOneInOrder() async throws {
        let queue = SendQueue()
        let record = Record()
        try await queue.enter()
        let a = line(1, queue, record)
        await waitForLine(1, queue)
        let b = line(2, queue, record)
        await waitForLine(2, queue)
        XCTAssertEqual(record.seen, [], "前面的還沒回來，後面的不能進去")
        queue.leave()
        try await a.value
        try await b.value
        XCTAssertEqual(record.seen, [1, 2])
        // 都走完了，下一個直接進
        try await queue.enter()
        XCTAssertEqual(queue.waitingCount, 0)
        queue.leave()
    }

    /// 排隊時按取消：馬上離開，不用等前面的；後面的照樣輪得到
    func testCancelLeavesTheLine() async throws {
        let queue = SendQueue()
        let record = Record()
        try await queue.enter()
        let a = line(1, queue, record)
        await waitForLine(1, queue)
        let b = line(2, queue, record)
        await waitForLine(2, queue)
        a.cancel()
        do {
            try await a.value
            XCTFail("取消了就不該進去")
        } catch {
            XCTAssertTrue(error is CancellationError)
        }
        XCTAssertEqual(queue.waitingCount, 1)
        queue.leave()
        try await b.value
        XCTAssertEqual(record.seen, [2])
    }
}
