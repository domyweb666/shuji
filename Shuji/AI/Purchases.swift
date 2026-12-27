import Foundation
import Observation
import StoreKit

/// 完整版才有的每一項。新功能要問「現在能不能用」一律走 `Purchases.shared.can(_:)`，不要自己讀 isFull。
/// 付費頁也用它記「從哪一項進來」（PaywallSheet(from:)）。每一項的圖示與字在 PaywallSheet.swift 的 FullPromise
enum FullFeature: String, CaseIterable, Identifiable, Hashable {
    /// 小工具（主畫面、鎖定畫面、待機模式）
    case widget
    /// Apple Watch 按住記錄
    case watch
    /// 牠的外觀：帽子、頭上、臉上。12 件裡 8 件要這個；另外 4 件玩得到，不看這個（Core/WearRule.swift）
    case outfit
    /// 大家頁佈置
    case decor
    /// 健康 App 自動打勾
    case health
    /// 連續天數與請假
    case streak
    /// 年度回顧
    case yearReview
    /// 習慣範本全部（免費每一類看得到 2 個）
    case templates
    /// 季稽核
    case audit
    /// 同時養到 5 隻（免費 2 隻）
    case fiveHabits
    /// 窗外風景自己挑
    case homeView

    var id: String { rawValue }
}

/// 完整版：一次買斷，不訂閱（docs/完整版買斷-規格.md）。整個 app 只賣這一個。
/// 商品要先在 App Store Connect 建好：非消耗型，Product ID 跟下面一樣。價格只用 Apple 回傳的字串。
/// 買了沒不存在手機上，每次問 Apple；沒問到過就當沒買，問到過的先維持原樣。
/// 2026-12-25：買了沒只看手機上 StoreKit 的結果，交易不再留著、也不再送去伺服器驗。
@MainActor
@Observable
final class Purchases {
    static let shared = Purchases()
    static let productID = "org.domyweb.shuji.full"

    /// 付費頁上要講的一句
    enum Notice: Equatable {
        case info(String)
        case problem(String)
    }

    enum Restored { case found, nothing, unknown, cancelled }

    private(set) var owned = false
    private(set) var product: Product?
    /// 價格讀不到（試了兩次）：按鈕改成「點一下重試」
    private(set) var priceMissing = false
    private(set) var busy = false
    var notice: Notice?

    /// 測試區「假裝買了完整版」，只有 Debug 建置有用
    var debugFull: Bool = UserDefaults.standard.bool(forKey: "shuji.debugFull") {
        didSet {
            UserDefaults.standard.set(debugFull, forKey: "shuji.debugFull")
            onChange?(isFull)
        }
    }

    var isFull: Bool {
        #if DEBUG
        return owned || debugFull
        #else
        return owned
        #endif
    }

    /// 這個功能現在能不能用。現在每一項都跟著完整版；以後哪一項要改成免費或另外賣，只改這裡
    func can(_ feature: FullFeature) -> Bool {
        isFull
    }

    /// 完整版狀態變了（買了、退款），小工具的快照跟著重寫
    @ObservationIgnored var onChange: ((Bool) -> Void)?
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var first: Task<Void, Never>?
    @ObservationIgnored private var loading = false
    /// 買成功、退款時直接改過幾次。查到一半被改過，那次查的結果就不算
    @ObservationIgnored private var settled = 0

    private init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                guard case .verified(let t) = result else { continue }
                await t.finish()
                await self?.received(t)
            }
        }
        first = Task { [weak self] in
            _ = await self?.refresh()
        }
        Task { [weak self] in
            await self?.loadProduct()
        }
    }

    // MARK: 買了沒

    /// 等打開 app 那一次問完（最多 10 秒），買過的人才不會被當成沒買
    func ready() async {
        await first?.value
    }

    /// 別台買的、家長核准的、退款都從這裡進來
    private func received(_ t: Transaction) async {
        guard t.productID == Self.productID else { return }
        notice = nil
        settle(t.revocationDate == nil)
        // 退款了還可能有家人共享的那一筆，再問一次
        if t.revocationDate != nil { await refresh() }
    }

    private struct Entitlement {
        var owned: Bool
    }

    /// 問 Apple 買了沒。問到了回 true；10 秒沒讀完回 false，維持原樣
    @discardableResult
    func refresh() async -> Bool {
        let before: Int = settled
        let answer: Entitlement? = await withTimeout(seconds: 10) { await Purchases.readEntitlement() }
        guard let answer else { return false }
        if before == settled { apply(answer.owned) }
        return true
    }

    /// 只認驗證過、沒退款的那一筆
    private static func readEntitlement() async -> Entitlement {
        var found = false
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result else { continue }
            if t.productID == productID, t.revocationDate == nil { found = true }
        }
        return Entitlement(owned: found)
    }

    private func settle(_ has: Bool) {
        settled += 1
        apply(has)
    }

    private func apply(_ has: Bool) {
        let changed: Bool = has != owned
        owned = has
        if changed { onChange?(isFull) }
    }

    // MARK: 價格

    /// 一次最多等 10 秒，沒拿到再試一次
    func loadProduct() async {
        guard product == nil, !loading else { return }
        loading = true
        priceMissing = false
        defer { loading = false }
        let id: String = Self.productID
        for _ in 0..<2 {
            let found: [Product]? = await withTimeout(seconds: 10) {
                (try? await Product.products(for: [id])) ?? []
            }
            if let p = found?.first {
                product = p
                return
            }
        }
        priceMissing = true
    }

    // MARK: 買、恢復

    func buy() async {
        guard !busy, let product else { return }
        notice = nil
        guard AppStore.canMakePayments else {
            notice = .problem("沒有扣款。這支手機關掉了 App 內購買，到「螢幕使用時間」打開再試。")
            return
        }
        busy = true
        defer { busy = false }
        do {
            let result: Product.PurchaseResult = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let t) = verification, t.revocationDate == nil else {
                    notice = .problem("沒有完成購買，這筆交易驗證不過。如果已經扣款，按「恢復購買」。")
                    return
                }
                settle(true)
                notice = .info("買好了，現在是完整版。")
                await t.finish()
            case .pending:
                notice = .info("還沒扣款，在等核准。核准後會自動變成完整版。")
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            notice = .problem("沒有完成購買。如果已經扣款，按「恢復購買」。")
        }
    }

    /// 同步可能要使用者登入，不設時限；後面讀紀錄那一步有
    @discardableResult
    func restore() async -> Restored {
        guard !busy else { return .cancelled }
        notice = nil
        busy = true
        defer { busy = false }
        var synced = true
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            synced = false
        }
        let answered: Bool = await refresh()
        if owned {
            notice = .info("恢復好了，現在是完整版。")
            return .found
        }
        guard synced, answered else {
            notice = .problem("現在讀不到購買紀錄，等一下再試。")
            return .unknown
        }
        notice = .info("這個 Apple 帳號沒有買過完整版。用別的帳號買的話，先到 App Store 換成那個帳號再試。")
        return .nothing
    }
}

// MARK: 時限

/// 最多等幾秒，逾時回 nil。StoreKit 不理會取消，用 task group 等於沒設時限，
/// 所以兩個各自跑的工作搶著回覆，先到的算數（多米 iOS 開發準則 6-10，搬自豆鍵）
private func withTimeout<T>(seconds: Double, _ work: @escaping () async -> T) async -> T? {
    await withCheckedContinuation { (continuation: CheckedContinuation<T?, Never>) in
        let reply = ReplyOnce<T>(continuation)
        Task { await reply.send(work()) }
        Task {
            try? await Task.sleep(for: .seconds(seconds))
            reply.send(nil)
        }
    }
}

/// 只讓第一個回覆送出去（continuation 回覆兩次會閃退）
private final class ReplyOnce<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T?, Never>?

    init(_ continuation: CheckedContinuation<T?, Never>) {
        self.continuation = continuation
    }

    func send(_ value: T?) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}
