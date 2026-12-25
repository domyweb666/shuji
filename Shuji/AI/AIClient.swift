import CryptoKit
import DeviceCheck
import Foundation
import Observation

/// AI 用戶端。兩條路，電腦優先：
/// - 電腦的 Claude：連了 server/bridge 就走這條，不做 App Attest（Bridge.swift）。
/// - 習慣史萊姆的中繼伺服器：金鑰不在 app 裡，app 只跟自己的伺服器說話，伺服器才去叫 Claude。
/// - 這台裝置第一次用時跟伺服器做一次 App Attest 註冊；之後每個請求都帶 assertion，簽的是整個 body。
/// - 模擬器沒有 App Attest：Debug 建置可以在設定頁測試區貼開發用通行碼。
/// - 任何失敗都回一句給人看的話，畫面接著回到手動流程。手動流程永遠可用。
@MainActor
@Observable
final class AIClient {
    static let shared = AIClient()

    enum Outcome<T> {
        case result(T)
        /// 護欄包第六節：不適合用這個 app，顯示固定轉介文字
        case unfit(category: String?, referral: String)
    }

    struct Failure: Error {
        var message: String
        var rateLimited = false
        /// 伺服器說要完整版才能用（402 needs_full）：畫面要給「看完整版」
        var needsFull = false
    }

    // 錯誤分三句（第 6 項改法 7）：沒網路、AI 想不出來、這不是習慣史萊姆的網址
    static let fallbackMessage = "現在想不出來，你先自己填，等一下再試。"
    static let offlineMessage = "現在沒網路，你先自己填，等一下再試。"
    static let unreachableMessage = "連不到電腦。看看電腦那頭有沒有開、是不是同一個 Wi-Fi、iPhone 設定裡習慣史萊姆的「區域網路」有沒有打開。"
    /// 電腦重開過：畫面旁邊直接給「重新掃描」，不叫人去設定（1-15）
    static let rescanMessage = "電腦重開過，密碼換了。"
    static let needsFullMessage = "這個要完整版才能用。"
    static let notBridgeMessage = "這不是習慣史萊姆的 QR code。"
    static let notBridgeLinkMessage = "這不是習慣史萊姆的網址。"

    /// 手機自己沒網路的那幾種
    private static let offlineCodes: [URLError.Code] = [
        .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff,
    ]

    /// 丟出來的錯誤換成給人看的一句：自己的 Failure 照它的字，手機沒網路一句，其他都算 AI 想不出來
    static func failureMessage(for error: Error) -> String {
        if let f = error as? Failure { return f.message }
        if let u = error as? URLError, offlineCodes.contains(u.code) { return offlineMessage }
        return fallbackMessage
    }

    // MARK: 設定

    private enum Keys {
        static let keyId = "shuji.ai.keyId"
        static let registered = "shuji.ai.registered"
        static let device = "shuji.ai.devDevice"
        static let devToken = "shuji.ai.devToken"
        static let baseOverride = "shuji.ai.baseURL"
    }

    @ObservationIgnored private let defaults = UserDefaults.standard
    /// 送去伺服器的請求一個一個來，簽名的計數器才不會亂掉
    @ObservationIgnored private let queue = SendQueue()
    @ObservationIgnored private var clock = ServerClock()

    /// 連著的電腦。畫面看得到它變，連上、斷開 AI 入口馬上跟著換
    private(set) var bridge: BridgeLink? = BridgeStore.load()

    /// 伺服器網址：Info.plist 的 ShujiAIBaseURL；Debug 建置可以在測試區蓋掉。空的就代表 AI 沒接上，按鈕都不出現。
    var baseURL: URL? {
        #if DEBUG
        if let s = defaults.string(forKey: Keys.baseOverride), !s.isEmpty, let u = URL(string: s) { return u }
        #endif
        guard let s = Bundle.main.object(forInfoDictionaryKey: "ShujiAIBaseURL") as? String, !s.isEmpty else { return nil }
        return URL(string: s)
    }

    /// 習慣史萊姆的伺服器能不能用
    var serverReady: Bool {
        guard baseURL != nil else { return false }
        return DCAppAttestService.shared.isSupported || devToken != nil
    }

    var isAvailable: Bool { bridge != nil || serverReady }

    /// 下一句會送去哪裡
    var destination: AIDestination? {
        AIDestination.pick(bridge: bridge, server: serverReady ? baseURL : nil)
    }

    /// 同意是對「送去這裡」的同意：換一台伺服器要再問；送到自己的電腦不問
    var hasConsented: Bool {
        get {
            guard let d = destination else { return false }
            return d.consentKey.map { defaults.bool(forKey: $0) } ?? true
        }
        set { if let key = destination?.consentKey { defaults.set(newValue, forKey: key) } }
    }

    // MARK: 電腦的 Claude

    /// 連上就存起來。回傳有沒有存進鑰匙圈；連不上丟 Failure；按了取消丟 CancellationError、不存。
    /// scanned：掃 QR code 來的（認不得就說 QR code）；false 是貼網址（認不得就說網址）
    func connect(_ raw: String, scanned: Bool = true) async throws -> Bool {
        guard var link = BridgeLink.parse(raw) else {
            throw Failure(message: scanned ? Self.notBridgeMessage : Self.notBridgeLinkMessage)
        }
        // 第一次連，iPhone 會跳出「區域網路」的詢問，按允許之前那一下一定連不到，多試幾次
        for attempt in 0..<4 {
            do {
                link.name = try await ping(link)
                break
            } catch let f as Failure where f.message == Self.unreachableMessage && attempt < 3 {
                try await Task.sleep(for: .seconds(2))
            }
        }
        try Task.checkCancellation()
        bridge = link
        return BridgeStore.save(link)
    }

    func disconnect() {
        BridgeStore.clear()
        bridge = nil
    }

    private struct Pong: Decodable { var name: String? }

    /// 電腦在不在。先問這一下，電腦沒開時幾秒就知道，不用等 180 秒
    private func ping(_ link: BridgeLink) async throws -> String {
        let (data, status) = try await reach(URLRequest(url: link.url("ping"), timeoutInterval: 6))
        if status == 401 { throw Failure(message: Self.rescanMessage) }
        guard status == 200, let pong = try? JSONDecoder().decode(Pong.self, from: data) else {
            throw Failure(message: Self.unreachableMessage)
        }
        let name = pong.name ?? ""
        return name.isEmpty ? link.name : name
    }

    private func reach(_ req: URLRequest) async throws -> (Data, Int) {
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            return (data, (resp as? HTTPURLResponse)?.statusCode ?? 0)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Failure(message: Self.unreachableMessage)
        }
    }

    /// 電腦那頭最多想 170 秒，這裡等 180 秒。不重試：一句就是一次訂閱額度
    private func runOnComputer<O: Decodable>(_ link: BridgeLink, _ task: AITask, body: Data, as type: O.Type) async throws -> Outcome<O> {
        _ = try await ping(link)
        var req = URLRequest(url: link.url("v1/task/\(task.rawValue)"), timeoutInterval: 180)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = body
        let (data, status) = try await reach(req)
        if status == 200 { return try decode(data, as: O.self) }
        if status == 401 { throw Failure(message: Self.rescanMessage) }
        let err = try? JSONDecoder().decode(ErrorBody.self, from: data)
        throw Failure(message: err?.message ?? Self.fallbackMessage, rateLimited: status == 429)
    }

    #if DEBUG
    var devTokenSetting: String {
        get { defaults.string(forKey: Keys.devToken) ?? "" }
        set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.devToken) }
    }
    var baseURLOverride: String {
        get { defaults.string(forKey: Keys.baseOverride) ?? "" }
        set { defaults.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: Keys.baseOverride) }
    }
    #endif

    private var devToken: String? {
        #if DEBUG
        let t = defaults.string(forKey: Keys.devToken) ?? ""
        return t.isEmpty ? nil : t
        #else
        return nil
        #endif
    }

    private var devDevice: String {
        if let d = defaults.string(forKey: Keys.device) { return d }
        let d = UUID().uuidString
        defaults.set(d, forKey: Keys.device)
        return d
    }

    // MARK: 呼叫任務

    /// unfinished：畫面自己那份還沒成功的編號，「再試一次」才接得上；不給就是只問這一次
    func run<I: Encodable, O: Decodable>(_ task: AITask, input: I, habitId: String? = nil, unfinished: OpenRequests? = nil,
                                         as type: O.Type) async throws -> Outcome<O> {
        // 電腦那條不算次數，不送帳號，也不送購買紀錄
        if let link = bridge {
            let ts = Int(Date().timeIntervalSince1970)
            let body = try JSONEncoder().encode(AIEnvelope(ts: ts, habit_id: habitId, account: nil, request_id: nil, full_jws: nil, input: input))
            return try await runOnComputer(link, task, body: body, as: O.self)
        }
        // 剛打開 app 還沒問完 Apple 的話等一下，買過的人才不會被當成免費
        await Purchases.shared.ready()
        try Task.checkCancellation()
        let account: String = CreditAccount.id
        let content = try OpenRequests.content(task, input)
        var retry = AIRetry(requestId: unfinished?.requestId(for: content) ?? UUID().uuidString)
        var answered = false
        defer { unfinished?.finish(content, requestId: retry.requestId, answered: answered) }
        let (data, status) = try await serverPost("v1/task/\(task.rawValue)", retry: &retry) { ts, requestId, jws in
            try JSONEncoder().encode(AIEnvelope(ts: ts, habit_id: habitId, account: account, request_id: requestId,
                                                full_jws: jws, input: input))
        }
        guard status == 200 else { throw Self.serverFailure(data, status: status) }
        let outcome = try decode(data, as: O.self)
        answered = true
        return outcome
    }

    /// 伺服器說不行：照它的字，它沒寫就用自己的
    static func serverFailure(_ data: Data, status: Int) -> Failure {
        let err: ErrorBody? = try? JSONDecoder().decode(ErrorBody.self, from: data)
        let needsFull: Bool = status == 402 || err?.error == "needs_full"
        let spare: String = needsFull ? needsFullMessage : fallbackMessage
        return Failure(message: err?.message ?? spare, rateLimited: status == 429, needsFull: needsFull)
    }

    /// 簽好 App Attest 送去伺服器，回內容和狀態碼。出錯要不要再送看 AIRetry，每次重送都重新組 body（ts 會變）、重新簽。
    /// 伺服器一次最多想 45 秒、可能想兩次，所以等 100 秒。畫面隨時可以取消。
    func serverPost(_ path: String, retry: inout AIRetry, timeout: TimeInterval = 100,
                    body: (_ ts: Int, _ requestId: String, _ jws: String?) throws -> Data) async throws -> (data: Data, status: Int) {
        guard let base = baseURL else { throw Failure(message: Self.fallbackMessage) }
        let url = base.appendingPathComponent(path)
        // 2026-12-25：買了沒只看手機，交易不再送去伺服器驗。信封的 full_jws 一律不帶（整個鍵不送）
        var jws: String? = nil
        while true {
            var step: AIRetry.Step = .stop
            var usedKey: String?
            do {
                let requestId: String = retry.requestId
                let sent: String? = jws
                let reply = try await sendOnce(url, base: base, timeout: timeout) { ts in try body(ts, requestId, sent) }
                if reply.status == 200 { return (reply.data, reply.status) }
                let err: ErrorBody? = try? JSONDecoder().decode(ErrorBody.self, from: reply.data)
                step = retry.afterError(err?.error, now: err?.now, bought: sent != nil)
                if step == .checkPurchase {
                    // 只問這支手機上的紀錄，不會跳出 Apple 的登入
                    // 沒帶購買紀錄就走不到這裡（AIRetry 看 bought）；留著只為了編得過
                    await Purchases.shared.refresh()
                    jws = nil
                    step = AIRetry.isNewPurchase(jws, sent: sent) ? .resend : .stop
                }
                if step == .stop { return (reply.data, reply.status) }
                usedKey = reply.keyId
            } catch let f as Failure {
                throw f
            } catch {
                // 畫面關掉取消的（URLError.cancelled、CancellationError）不重送
                if Task.isCancelled { throw CancellationError() }
                step = retry.afterLost()
                if step == .stop { throw Failure(message: Self.failureMessage(for: error)) }
            }
            switch step {
            case .resend, .checkPurchase, .stop: break
            case .newKey: forgetKey(usedKey)
            case .fixClock(let now): clock.set(server: now, phone: Date())
            case .wait(let seconds): try await Task.sleep(for: .seconds(seconds))
            }
        }
    }

    private struct Reply {
        var data: Data
        var status: Int
        /// 這次用哪把金鑰簽的；模擬器是 nil
        var keyId: String?
    }

    /// 排隊、組 body、簽名、送出，等到回覆才讓下一個進來（理由寫在 SendQueue）
    private func sendOnce(_ url: URL, base: URL, timeout: TimeInterval,
                          body make: (_ ts: Int) throws -> Data) async throws -> Reply {
        try await queue.enter()
        defer { queue.leave() }
        // 排隊可能等很久，輪到了才看時間
        let body = try make(clock.ts(Date()))
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = body
        let keyId = try await sign(&req, body: body, base: base)
        let (data, resp) = try await URLSession.shared.data(for: req)
        return Reply(data: data, status: (resp as? HTTPURLResponse)?.statusCode ?? 0, keyId: keyId)
    }

    private struct ErrorBody: Decodable {
        var error: String?
        var message: String?
        /// 伺服器時間（秒），手機時間差太多才會有
        var now: Int?
    }

    private func decode<O: Decodable>(_ data: Data, as type: O.Type) throws -> Outcome<O> {
        let probe = try JSONDecoder().decode(AIProbe.self, from: data)
        if probe.result.type == "unfit" {
            return .unfit(category: probe.result.category, referral: probe.referral ?? Phrases.referralFallback)
        }
        return .result(try JSONDecoder().decode(AIResultBody<O>.self, from: data).result)
    }

    // MARK: App Attest

    /// 簽好放進標頭，回傳用了哪把金鑰（模擬器用通行碼，回 nil）
    private func sign(_ req: inout URLRequest, body: Data, base: URL) async throws -> String? {
        let service = DCAppAttestService.shared
        guard service.isSupported else {
            guard let token = devToken else { throw Failure(message: "這台裝置不支援 App 驗證，AI 先不能用。") }
            req.setValue(token, forHTTPHeaderField: "x-shuji-dev-token")
            req.setValue(devDevice, forHTTPHeaderField: "x-shuji-device")
            return nil
        }
        var keyId = try await registeredKey(base: base)
        let hash = Data(SHA256.hash(data: body))
        let assertion: Data
        do {
            assertion = try await service.generateAssertion(keyId, clientDataHash: hash)
        } catch {
            // key 失效（重灌、換機還原）：丟掉重來
            forgetKey(keyId)
            keyId = try await registeredKey(base: base)
            assertion = try await service.generateAssertion(keyId, clientDataHash: hash)
        }
        req.setValue(keyId, forHTTPHeaderField: "x-shuji-key")
        req.setValue(assertion.base64EncodedString(), forHTTPHeaderField: "x-shuji-assertion")
        return keyId
    }

    /// 只丟剛剛用的那把：排在前面的請求可能已經換好新的了
    private func forgetKey(_ used: String?) {
        guard let used, defaults.string(forKey: Keys.keyId) == used else { return }
        defaults.removeObject(forKey: Keys.keyId)
        defaults.removeObject(forKey: Keys.registered)
    }

    /// 拿到一把已經在伺服器註冊過的 key；沒有就產生、跟伺服器要挑戰、做 attestation、註冊。
    /// 註冊成功才存：一把 key 只能驗一次，半路失敗的留著也不能再用
    private func registeredKey(base: URL) async throws -> String {
        if let id = defaults.string(forKey: Keys.keyId), defaults.bool(forKey: Keys.registered) { return id }
        let service = DCAppAttestService.shared
        let keyId = try await service.generateKey()

        struct Challenge: Decodable { var challenge: String }
        let asked = try await attestPost("v1/attest/challenge", base: base, body: Data("{}".utf8))
        guard asked.status == 200 else { throw Self.serverFailure(asked.data, status: asked.status) }
        let challenge = try JSONDecoder().decode(Challenge.self, from: asked.data).challenge

        // 簽的是挑戰那串字的 UTF-8，不要先解 base64
        let attestation = try await service.attestKey(keyId, clientDataHash: Data(SHA256.hash(data: Data(challenge.utf8))))

        struct Register: Encodable { var keyId: String; var attestation: String; var challenge: String }
        let form = try JSONEncoder().encode(Register(keyId: keyId, attestation: attestation.base64EncodedString(), challenge: challenge))
        let done = try await attestPost("v1/attest/register", base: base, body: form)
        if done.status == 401 { throw Failure(message: "這台裝置驗證不過，AI 先不能用。") }
        guard done.status == 200 else { throw Self.serverFailure(done.data, status: done.status) }
        defaults.set(keyId, forKey: Keys.keyId)
        defaults.set(true, forKey: Keys.registered)
        return keyId
    }

    /// 註冊那兩步不用簽
    private func attestPost(_ path: String, base: URL, body: Data) async throws -> (data: Data, status: Int) {
        var req = URLRequest(url: base.appendingPathComponent(path), timeoutInterval: 30)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "content-type")
        req.httpBody = body
        let (data, resp) = try await URLSession.shared.data(for: req)
        return (data, (resp as? HTTPURLResponse)?.statusCode ?? 0)
    }
}


// 泛型函式裡不能宣告巢狀型別，放在檔案層級
struct AIEnvelope<X: Encodable>: Encodable {
    var ts: Int
    var habit_id: String?
    /// 匿名帳號，伺服器照這個記免費的次數。nil 就不送（電腦那條）
    var account: String?
    /// 這一次的編號（UUID）：自動重送沿用，伺服器才不會重複扣次數。電腦那條是 nil，不送
    var request_id: String?
    /// 完整版那筆交易的 jwsRepresentation。沒買、走電腦是 nil，整個鍵不送
    var full_jws: String?
    var input: X
}

private struct AIProbe: Decodable {
    var result: UnfitProbe
    var referral: String?
}

private struct AIResultBody<X: Decodable>: Decodable {
    var result: X
}
