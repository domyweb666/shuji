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

    func run<I: Encodable, O: Decodable>(_ task: AITask, input: I, habitId: String? = nil, as type: O.Type) async throws -> Outcome<O> {
        // 電腦那條不算次數，不送帳號，也不送購買紀錄
        if let link = bridge {
            let ts = Int(Date().timeIntervalSince1970)
            let body = try JSONEncoder().encode(AIEnvelope(ts: ts, habit_id: habitId, account: nil, full_jws: nil, input: input))
            return try await runOnComputer(link, task, body: body, as: O.self)
        }
        // 剛打開 app 還沒問完 Apple 的話等一下，買過的人才不會被當成免費
        await Purchases.shared.ready()
        try Task.checkCancellation()
        let ts = Int(Date().timeIntervalSince1970)
        let envelope = AIEnvelope(ts: ts, habit_id: habitId, account: CreditAccount.id,
                                  full_jws: Purchases.shared.jws, input: input)
        let body = try JSONEncoder().encode(envelope)
        let (data, status) = try await serverPost("v1/task/\(task.rawValue)", body: body)
        if status == 200 { return try decode(data, as: O.self) }
        throw Self.serverFailure(data, status: status)
    }

    /// 伺服器說不行：照它的字，它沒寫就用自己的
    static func serverFailure(_ data: Data, status: Int) -> Failure {
        let err: ErrorBody? = try? JSONDecoder().decode(ErrorBody.self, from: data)
        let needsFull: Bool = status == 402 || err?.error == "needs_full"
        let spare: String = needsFull ? needsFullMessage : fallbackMessage
        return Failure(message: err?.message ?? spare, rateLimited: status == 429, needsFull: needsFull)
    }

    /// 簽好 App Attest 送去伺服器，回內容和狀態碼。網路斷掉重試一次；裝置沒註冊（伺服器資料被清掉）就重新註冊一次
    func serverPost(_ path: String, body: Data, timeout: TimeInterval = 60) async throws -> (data: Data, status: Int) {
        guard let base = baseURL else { throw Failure(message: Self.fallbackMessage) }
        let url = base.appendingPathComponent(path)
        var lastError: Error = Failure(message: Self.fallbackMessage)
        for attempt in 0..<2 {
            do {
                var req = URLRequest(url: url, timeoutInterval: timeout)
                req.httpMethod = "POST"
                req.setValue("application/json", forHTTPHeaderField: "content-type")
                req.httpBody = body
                try await sign(&req, body: body, base: base)
                let (data, resp) = try await URLSession.shared.data(for: req)
                let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if status != 200, attempt == 0,
                   (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error == "not_registered" {
                    defaults.removeObject(forKey: Keys.registered)
                    continue
                }
                return (data, status)
            } catch let f as Failure {
                throw f
            } catch {
                // 畫面關掉取消的（URLError.cancelled、CancellationError）不重送
                if Task.isCancelled { throw CancellationError() }
                lastError = error
                if attempt == 0 { continue }
            }
        }
        throw Failure(message: Self.failureMessage(for: lastError))
    }

    private struct ErrorBody: Decodable {
        var error: String?
        var message: String?
    }

    private func decode<O: Decodable>(_ data: Data, as type: O.Type) throws -> Outcome<O> {
        let probe = try JSONDecoder().decode(AIProbe.self, from: data)
        if probe.result.type == "unfit" {
            return .unfit(category: probe.result.category, referral: probe.referral ?? Phrases.referralFallback)
        }
        return .result(try JSONDecoder().decode(AIResultBody<O>.self, from: data).result)
    }

    // MARK: App Attest

    private func sign(_ req: inout URLRequest, body: Data, base: URL) async throws {
        let service = DCAppAttestService.shared
        guard service.isSupported else {
            guard let token = devToken else { throw Failure(message: "這台裝置不支援 App 驗證，AI 先不能用。") }
            req.setValue(token, forHTTPHeaderField: "x-shuji-dev-token")
            req.setValue(devDevice, forHTTPHeaderField: "x-shuji-device")
            return
        }
        let keyId = try await registeredKey(base: base)
        let hash = Data(SHA256.hash(data: body))
        let assertion: Data
        do {
            assertion = try await service.generateAssertion(keyId, clientDataHash: hash)
        } catch {
            // key 失效（重灌、換機還原）：丟掉重來
            forgetKey()
            let fresh = try await registeredKey(base: base)
            assertion = try await service.generateAssertion(fresh, clientDataHash: hash)
            req.setValue(fresh, forHTTPHeaderField: "x-shuji-key")
            req.setValue(assertion.base64EncodedString(), forHTTPHeaderField: "x-shuji-assertion")
            return
        }
        req.setValue(keyId, forHTTPHeaderField: "x-shuji-key")
        req.setValue(assertion.base64EncodedString(), forHTTPHeaderField: "x-shuji-assertion")
    }

    private func forgetKey() {
        defaults.removeObject(forKey: Keys.keyId)
        defaults.removeObject(forKey: Keys.registered)
    }

    /// 拿到一把已經在伺服器註冊過的 key；沒有就產生、跟伺服器要挑戰、做 attestation、註冊
    private func registeredKey(base: URL) async throws -> String {
        let service = DCAppAttestService.shared
        if let id = defaults.string(forKey: Keys.keyId), defaults.bool(forKey: Keys.registered) { return id }
        let keyId: String
        if let id = defaults.string(forKey: Keys.keyId) {
            keyId = id
        } else {
            keyId = try await service.generateKey()
            defaults.set(keyId, forKey: Keys.keyId)
        }

        struct Challenge: Decodable { var challenge: String }
        var creq = URLRequest(url: base.appendingPathComponent("v1/attest/challenge"), timeoutInterval: 30)
        creq.httpMethod = "POST"
        creq.httpBody = Data("{}".utf8)
        let (cdata, _) = try await URLSession.shared.data(for: creq)
        let challenge = try JSONDecoder().decode(Challenge.self, from: cdata).challenge

        let attestation: Data
        do {
            attestation = try await service.attestKey(keyId, clientDataHash: Data(SHA256.hash(data: Data(challenge.utf8))))
        } catch {
            // 這把 key 已經 attest 過或壞了：換一把
            forgetKey()
            throw Failure(message: Self.fallbackMessage)
        }

        struct Register: Encodable { var keyId: String; var attestation: String; var challenge: String }
        var rreq = URLRequest(url: base.appendingPathComponent("v1/attest/register"), timeoutInterval: 30)
        rreq.httpMethod = "POST"
        rreq.setValue("application/json", forHTTPHeaderField: "content-type")
        rreq.httpBody = try JSONEncoder().encode(Register(keyId: keyId, attestation: attestation.base64EncodedString(), challenge: challenge))
        let (_, rresp) = try await URLSession.shared.data(for: rreq)
        guard (rresp as? HTTPURLResponse)?.statusCode == 200 else {
            forgetKey()
            throw Failure(message: "這台裝置驗證不過，AI 先不能用。")
        }
        defaults.set(true, forKey: Keys.registered)
        return keyId
    }
}


// 泛型函式裡不能宣告巢狀型別，放在檔案層級
struct AIEnvelope<X: Encodable>: Encodable {
    var ts: Int
    var habit_id: String?
    /// 匿名帳號，伺服器照這個記免費的次數。nil 就不送（電腦那條）
    var account: String?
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
