import os
import SwiftUI

/// 更新提示的狀態與規則。畫面只看這一個物件；網路、時間、存檔都從外面傳進來，測試才換得掉
@MainActor
final class UpdateNotice: ObservableObject {
    /// 要提示的新版本
    struct Found: Equatable, Identifiable {
        let id = UUID()
        let version: String
        let page: URL
        /// 測試鈕做出來的：不記成「提示過」，免得真的出那一版時不跳
        let pretend: Bool
    }

    /// 查到、還沒關掉的新版本
    @Published private(set) var found: Found?
    /// 正在顯示的「新功能」頁
    @Published var whatsNew: WhatsNewEntry?
    /// 設定頁「產品更新」。只管查新版本和提示；「新功能」頁不連網，不受這個開關影響
    @Published private(set) var enabled: Bool

    let config: UpdateNoticeConfig
    private let entries: [WhatsNewEntry]
    private let defaults: UserDefaults
    private let now: @MainActor () -> Date
    private let load: @MainActor (URLRequest) async throws -> Data
    private let log: Logger
    private var checked = false

    #if DEBUG
        private static let debug = true
    #else
        private static let debug = false
    #endif

    /// 測試區要不要出現：開發版，或收據是 sandbox 的（TestFlight；App 審查裝的也是 sandbox）。App Store 下載的看不到
    static let testable = debug || Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"

    init(
        config: UpdateNoticeConfig, entries: [WhatsNewEntry], defaults: UserDefaults,
        now: @escaping @MainActor () -> Date, load: @escaping @MainActor (URLRequest) async throws -> Data
    ) {
        self.config = config
        self.entries = entries
        self.defaults = defaults
        self.now = now
        self.load = load
        log = Logger(subsystem: config.bundleID, category: "update-notice")
        enabled = !defaults.bool(forKey: config.offKey)
    }

    // MARK: 打開 app

    /// 打開 app 時叫一次：更新後第一次打開、這一版又有寫內容，就跳「新功能」；不管跳不跳都把這一版記成看過。
    /// canShow＝這次有沒有別的框要跳（一次只跳一個）
    func opened(freshInstall: Bool, canShow: Bool) {
        let version = config.version
        guard !version.isEmpty else { return }
        let seen = defaults.string(forKey: config.seenKey)
        if seen != version {
            defaults.set(version, forKey: config.seenKey)
        }
        guard !freshInstall, canShow else { return }
        // 沒有紀錄但不是剛裝好：加這一包之前就在用的人，照樣顯示
        if let seen, !AppVersion.isNewer(version, than: seen) {
            return
        }
        if let entry = entry(for: version) {
            whatsNew = entry
        }
    }

    /// 打開 app（冷啟動）時叫一次，回到前景不用叫。一天最多查一次，查不到就安靜略過
    func checkOnLaunch() async {
        guard !checked else { return }
        checked = true
        guard enabled else {
            log.notice("開關關著，跳過")
            return
        }
        let today = UpdateDay.stamp(now())
        guard defaults.string(forKey: config.dayKey) != today else {
            log.notice("今天查過了，跳過")
            return
        }
        guard let request = UpdateLookup.request(bundleID: config.bundleID, country: config.country) else {
            log.error("查詢網址組不出來")
            return
        }
        defaults.set(today, forKey: config.dayKey) // 查之前就記：失敗也算今天查過
        log.notice("開始查新版本")
        do {
            let data = try await load(request)
            guard let release = UpdateLookup.parse(data, country: config.country) else {
                log.notice("App Store 沒有回可以用的版本，略過")
                return
            }
            offer(release)
        } catch {
            log.notice("沒查到，略過：\(String(describing: type(of: error)), privacy: .public)")
        }
    }

    private func offer(_ release: UpdateRelease) {
        let latest = release.version
        log.notice("查到版本 \(latest, privacy: .public)")
        // 查的途中把開關關掉：不跳
        guard enabled, AppVersion.isNewer(latest, than: config.version) else { return }
        if let prompted = defaults.string(forKey: config.promptedKey), !AppVersion.isNewer(latest, than: prompted) {
            log.notice("這個版本提示過了，不再跳")
            return
        }
        found = Found(version: latest, page: release.page, pretend: false)
    }

    // MARK: 提示卡

    /// 卡片真的出現在畫面上時叫：這個版本算提示過了，按更新或關掉都不再跳
    func shown(_ found: Found) {
        guard !found.pretend else { return }
        defaults.set(found.version, forKey: config.promptedKey)
    }

    func dismiss() {
        found = nil
    }

    func setEnabled(_ value: Bool) {
        enabled = value
        defaults.set(!value, forKey: config.offKey)
        if !value {
            found = nil
        }
    }

    // MARK: 測試鈕

    /// 假裝 App Store 上比現在高一版。不看開關、不看今天查過沒、不看提示過沒，也不連網
    func pretendUpdate() {
        guard let page = UpdateLookup.storePage(config.storeID, country: config.country) else { return }
        found = Found(version: AppVersion.bumped(config.version), page: page, pretend: true)
    }

    /// 假裝剛從舊版更新上來
    func pretendUpdated() {
        whatsNew = entry(for: config.version) ?? WhatsNewEntry(version: config.version, points: UpdateNoticeText.demoPoints)
    }

    /// 回到「沒查過、沒提示過、沒看過新功能」；「產品更新」開關不動
    func clearRecords() {
        for key in [config.dayKey, config.promptedKey, config.seenKey] {
            defaults.removeObject(forKey: key)
        }
    }

    /// 這一版有寫內容才有；寫了版本但沒有句子也當作沒寫
    private func entry(for version: String) -> WhatsNewEntry? {
        entries.first { AppVersion.compare($0.version, version) == .orderedSame && !$0.points.isEmpty }
    }
}

/// 「今天」是哪一天：手機現在的時區，固定用西曆（手機設成佛曆、日本曆也一樣）
enum UpdateDay {
    static func stamp(_ date: Date, zone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
