import Foundation
import UIKit
import Observation
import VeggieKit

// 蔬菜家族共用的成就系統（2026-12-10 先放在習慣史萊姆裡，規格見 docs/成就系統-共用規格.md）。
// 這個檔只放資料：成就、進度、成就本（解鎖記錄、新拿到的、提示排隊），不碰習慣史萊姆自己的型別和代號，
// 整檔搬進 VeggieKit 不用改內容（搬的時候把型別、init、方法加上 public）。
// 畫面（貼紙、成就頁、詳情、拿到那一條）2026-12-13 改成照豆鍵的貼紙樣子，各 app 自己畫：
// 習慣史萊姆的在同資料夾的 Achievement*.swift 與 StickerArt.swift。
//
// 各 app 只要做兩件事：
// 1. 列出自己的成就（VeggieAchievement 陣列）
// 2. 資料存檔之後，算出「現在已經達成的 id」丟給 book.sync(earned:)
// 原則：只數做了的，不數連續（不做連續天數、斷了就歸零那種；完整版例外，見 完整版買斷-規格 第 7 項，成就照舊不數連續）。

/// 一個成就
struct VeggieAchievement: Identifiable, Hashable {
    /// 存檔用的代號，定了就不要改（貼紙圖也用它：Assets 裡的 "Sticker-<id>"）
    let id: String
    /// 解鎖後顯示的名字
    let title: String
    /// 怎麼拿到（沒解鎖也看得到，除非 hidden）
    let detail: String
    /// SF Symbol（舊的徽章用；貼紙版不用，留著給還沒換貼紙的 app）
    let icon: String
    /// 成就頁分組的標題
    let group: String
    /// 驚喜型：解鎖前只顯示「？」
    var hidden = false
}

/// 累積型成就數到哪（進度環用）。目標 1 的（做過一次就算）不給進度
struct VeggieProgress: Hashable {
    var value: Int
    var goal: Int

    /// 0 到 100，數超過也只到 100
    var percent: Int {
        guard goal > 0 else { return 0 }
        return min(100, max(0, value) * 100 / goal)
    }

    /// 畫面上寫的數字：超過目標的只寫到目標
    var shownValue: Int { min(max(0, value), goal) }
}

/// 一個 app 的成就本：記哪些解鎖了、什麼時候、哪些還沒點開看過，負責排隊跳提示。
/// defaults 傳 nil 就只放在記憶體（測試用）
@MainActor
@Observable
final class VeggieAchievementBook {
    let app: String
    let all: [VeggieAchievement]
    /// 解鎖的 id → 解鎖時間
    private(set) var unlocked: [String: Date] = [:]
    /// 拿到了還沒點開看過（卡片右上角的「新」、詳情頁的「啪」貼上來）
    private(set) var fresh: Set<String> = []
    /// 現在要跳的那個提示
    private(set) var banner: VeggieAchievement? = nil
    @ObservationIgnored private var queue: [VeggieAchievement] = []
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var synced = false

    private var key: String { "veggie.achievements.\(app)" }
    private var syncedKey: String { "veggie.achievements.\(app).synced" }
    private var freshKey: String { "veggie.achievements.\(app).fresh" }

    init(app: String, all: [VeggieAchievement], defaults: UserDefaults? = .standard) {
        self.app = app
        self.all = all
        self.defaults = defaults
        if let d = defaults {
            synced = d.bool(forKey: syncedKey)
            if let raw = d.dictionary(forKey: key) as? [String: Double] {
                unlocked = raw.mapValues { Date(timeIntervalSince1970: $0) }
            }
            if let list = d.stringArray(forKey: freshKey) {
                fresh = Set(list)
            }
        }
    }

    var count: Int { all.filter { unlocked[$0.id] != nil }.count }
    var total: Int { all.count }
    var summary: String { "\(count)/\(total)" }

    func isUnlocked(_ id: String) -> Bool { unlocked[id] != nil }
    func unlockedAt(_ id: String) -> Date? { unlocked[id] }
    func isFresh(_ id: String) -> Bool { fresh.contains(id) }

    /// 分組，照 all 的順序
    var groups: [(title: String, items: [VeggieAchievement])] {
        var order: [String] = []
        var map: [String: [VeggieAchievement]] = [:]
        for a in all {
            if map[a.group] == nil { order.append(a.group) }
            map[a.group, default: []].append(a)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    /// 把現在達成的丟進來，新解鎖的記下時間、排隊跳提示、標成「新」。
    /// 第一次同步（剛更新、剛裝好）只記不跳也不標新，免得舊使用者一次跳一整排
    func sync(earned: Set<String>, now: Date = Date()) {
        let newly = all.filter { earned.contains($0.id) && unlocked[$0.id] == nil }
        guard !newly.isEmpty || !synced else { return markSynced() }
        for a in newly { unlocked[a.id] = now }
        if synced {
            fresh.formUnion(newly.map(\.id))
            queue.append(contentsOf: newly)
            if banner == nil { showNext() }
        }
        markSynced()
        persist()
    }

    /// 點開看過了：拿掉「新」
    func markSeen(_ id: String) {
        guard fresh.remove(id) != nil else { return }
        defaults?.set(Array(fresh).sorted(), forKey: freshKey)
    }

    /// 提示收掉，換下一個
    func dismissBanner() {
        banner = nil
        showNext()
    }

    /// 清掉（app 的「全部清除」用）
    func reset() {
        unlocked = [:]
        fresh = []
        queue = []
        banner = nil
        persist()
    }

    /// 設定頁那一排：新拿到的、最近拿到的幾張、快拿到的幾張（照豆鍵的原型）。
    /// 什麼都還沒有（剛開始用）就放最前面幾張還沒拿到的，那一排才不會空著
    func strip(progress: [String: VeggieProgress], each limit: Int = 3) -> [VeggieAchievement] {
        let newOnes = all.filter { fresh.contains($0.id) && unlocked[$0.id] != nil }
        let recent = all
            .filter { unlocked[$0.id] != nil && !fresh.contains($0.id) }
            .sorted { (unlocked[$0.id] ?? .distantPast) > (unlocked[$1.id] ?? .distantPast) }
            .prefix(limit)
        let near = all
            .filter { unlocked[$0.id] == nil && !$0.hidden && (progress[$0.id]?.percent ?? 0) > 0 }
            .sorted { (progress[$0.id]?.percent ?? 0) > (progress[$1.id]?.percent ?? 0) }
            .prefix(limit)
        let list = newOnes + Array(recent) + Array(near)
        if !list.isEmpty { return list }
        return Array(all.filter { unlocked[$0.id] == nil && !$0.hidden }.prefix(limit))
    }

    private func showNext() {
        guard banner == nil, !queue.isEmpty else { return }
        banner = queue.removeFirst()
        if VeggieHaptics.isEnabled { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }

    private func markSynced() {
        guard !synced else { return }
        synced = true
        defaults?.set(true, forKey: syncedKey)
    }

    private func persist() {
        defaults?.set(unlocked.mapValues { $0.timeIntervalSince1970 }, forKey: key)
        defaults?.set(Array(fresh).sorted(), forKey: freshKey)
    }
}
