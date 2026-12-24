import Foundation

// 送去習慣史萊姆的伺服器出錯之後，要不要再送、怎麼再送。這裡只做決定，不碰網路也不碰 App Attest，真的送在 AIClient。
// 錯誤代碼跟伺服器的 docs/手機要接的.md 對過。測試在 ShujiTests/AIRetryTests.swift。

/// 使用者按一次，就是一個 AIRetry：記著這次的 request_id，還有每種狀況重試過了沒。
/// 同一個 request_id 伺服器只算一次次數，所以自動重送都沿用；再按一次要不要沿用看 OpenRequests。
struct AIRetry {
    enum Step: Equatable {
        /// 重簽，再送一次
        case resend
        /// 丟掉這把金鑰、重新註冊，再送一次
        case newKey
        /// 手機時間不準：照伺服器的時間（秒）補正，再送一次
        case fixClock(now: Int)
        /// 上一次還在想：等幾秒再送
        case wait(seconds: Int)
        /// 手機有購買紀錄、伺服器說沒買：重拿一次交易，拿到不一樣的才再送
        case checkPurchase
        /// 不送了，把錯誤給使用者看
        case stop
    }

    static let busySeconds = 5
    /// 伺服器一次最多想 45 秒、最多想兩次，等滿 90 秒就不等了
    static let busyLimit = 18

    private(set) var requestId: String

    private var lostOnce = false
    private var clockFixed = false
    private var signedAgain = false
    private var keyRenewed = false
    private var idRenewed = false
    private var purchaseChecked = false
    private var busyCount = 0

    init(requestId: String = UUID().uuidString) {
        self.requestId = requestId
    }

    /// 沒收到回覆：網路斷了、逾時
    mutating func afterLost() -> Step {
        guard !lostOnce else { return .stop }
        lostOnce = true
        return .resend
    }

    /// 伺服器說不行。error 是它的代碼；now 是伺服器時間，手機時間差太多才會有；bought 是這次有沒有帶購買紀錄
    mutating func afterError(_ error: String?, now: Int? = nil, bought: Bool = false) -> Step {
        if let now {
            guard !clockFixed else { return .stop }
            clockFixed = true
            return .fixClock(now: now)
        }
        switch error {
        case "not_registered":
            return renewKey()
        case "attest_failed":
            // 多半是計數器晚到，同一把重簽就好；還是不行才換金鑰
            if signedAgain { return renewKey() }
            signedAgain = true
            return .resend
        case "busy":
            guard busyCount < AIRetry.busyLimit else { return .stop }
            busyCount += 1
            return .wait(seconds: AIRetry.busySeconds)
        case "already_done", "request_mismatch":
            // 這個編號不能再用了，就算不送也要換掉，下次按才不會又撞到
            requestId = UUID().uuidString
            guard !idRenewed else { return .stop }
            idRenewed = true
            return .resend
        case "needs_full":
            guard bought, !purchaseChecked else { return .stop }
            purchaseChecked = true
            return .checkPurchase
        default:
            // 次數用完、AI 想不出來、伺服器設定沒弄好：再送也一樣，或會再花一次錢
            return .stop
        }
    }

    /// 重拿的交易跟剛剛送的不一樣，才有再送的必要
    static func isNewPurchase(_ fresh: String?, sent: String?) -> Bool {
        guard let fresh else { return false }
        return fresh != sent
    }

    private mutating func renewKey() -> Step {
        guard !keyRenewed else { return .stop }
        keyRenewed = true
        return .newKey
    }
}

/// 一個畫面一份，記著還沒成功的請求用哪個 request_id，畫面關掉就沒了。
/// 伺服器可能做完了、手機沒收到：同樣的內容再按一次沿用同一個，才不會多扣一次。成功過、改了內容就是新的。
@MainActor
final class OpenRequests {
    private var ids: [Data: String] = [:]

    /// 拿來比內容有沒有變。鍵要排序，同樣的內容每次才會一樣
    static func content<I: Encodable>(_ task: AITask, _ input: I) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var data = Data("\(task.rawValue) ".utf8)
        let body: Data = try encoder.encode(input)
        data.append(body)
        return data
    }

    /// 馬上記下來：按了取消又立刻再按，前一次還沒收完尾也拿得到同一個
    func requestId(for content: Data) -> String {
        if let old = ids[content] { return old }
        let fresh: String = UUID().uuidString
        ids[content] = fresh
        return fresh
    }

    /// 這次結束了。沒成功（取消也算）就留著最後用的那個編號
    func finish(_ content: Data, requestId: String, answered: Bool) {
        ids[content] = answered ? nil : requestId
    }
}

/// 手機時間跟伺服器差幾秒。補正過一次，之後的請求都照著加
struct ServerClock {
    private(set) var offset = 0

    mutating func set(server: Int, phone: Date) {
        offset = server - Int(phone.timeIntervalSince1970)
    }

    func ts(_ phone: Date) -> Int {
        Int(phone.timeIntervalSince1970) + offset
    }
}

/// 一次只放一個請求進去，照先來後到。
/// 伺服器用計數器擋重放，計數器小的晚到就不收，所以簽名和送出不能交錯。
/// 要等上一個回來才放下一個：iOS 只知道資料交出去了，不知道伺服器先處理哪一個，只排到送出去不保證順序。
/// 按取消的馬上離開，不用等輪到。
@MainActor
final class SendQueue {
    private struct Waiter {
        var id: UUID
        var go: CheckedContinuation<Void, Error>
    }

    private var occupied = false
    private var waiting: [Waiter] = []

    var waitingCount: Int { waiting.count }

    /// 輪到了才回來，做完一定要叫 leave()。等的時候被取消就丟 CancellationError，不用叫 leave()
    func enter() async throws {
        try Task.checkCancellation()
        guard occupied else {
            occupied = true
            return
        }
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (go: CheckedContinuation<Void, Error>) in
                if Task.isCancelled {
                    go.resume(throwing: CancellationError())
                } else {
                    waiting.append(Waiter(id: id, go: go))
                }
            }
        } onCancel: {
            Task { @MainActor in self.drop(id) }
        }
    }

    func leave() {
        if waiting.isEmpty {
            occupied = false
        } else {
            // 位子直接交給下一個，中間不會有人插隊
            waiting.removeFirst().go.resume()
        }
    }

    private func drop(_ id: UUID) {
        guard let i = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: i).go.resume(throwing: CancellationError())
    }
}
