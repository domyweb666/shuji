import SwiftUI
import UIKit
import Observation
import VeggieKit

// 蔬菜家族共用的成就系統（2026-12-10 先放在薯記裡，規格見 docs/成就系統-共用規格.md）。
// 這個檔只用 SwiftUI 和 VeggieKit 的 VeggieStyle／VeggieHaptics，不碰薯記自己的型別和代號，
// 整檔搬進 VeggieKit 不用改內容（搬的時候把型別、init、方法加上 public）。
//
// 各 app 只要做兩件事：
// 1. 列出自己的成就（VeggieAchievement 陣列）
// 2. 資料存檔之後，算出「現在已經達成的 id」丟給 book.sync(earned:)
// 解鎖提示、成就頁、存在哪裡、第一次同步不洗版，都在這裡處理好。
// 原則：只數做了的，不數連續（不做連續天數、斷了就歸零那種）。

/// 一個成就
struct VeggieAchievement: Identifiable, Hashable {
    /// 存檔用的代號，定了就不要改
    let id: String
    /// 解鎖後顯示的名字
    let title: String
    /// 怎麼拿到（沒解鎖也看得到，除非 hidden）
    let detail: String
    /// SF Symbol
    let icon: String
    /// 成就頁分組的標題
    let group: String
    /// 驚喜型：解鎖前只顯示「？」
    var hidden = false
}

/// 一個 app 的成就本：記哪些解鎖了、什麼時候，負責排隊跳提示。
/// defaults 傳 nil 就只放在記憶體（測試用）
@MainActor
@Observable
final class VeggieAchievementBook {
    let app: String
    let all: [VeggieAchievement]
    /// 解鎖的 id → 解鎖時間
    private(set) var unlocked: [String: Date] = [:]
    /// 現在要跳的那個提示
    private(set) var banner: VeggieAchievement? = nil
    @ObservationIgnored private var queue: [VeggieAchievement] = []
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var synced = false

    private var key: String { "veggie.achievements.\(app)" }
    private var syncedKey: String { "veggie.achievements.\(app).synced" }

    init(app: String, all: [VeggieAchievement], defaults: UserDefaults? = .standard) {
        self.app = app
        self.all = all
        self.defaults = defaults
        if let d = defaults {
            synced = d.bool(forKey: syncedKey)
            if let raw = d.dictionary(forKey: key) as? [String: Double] {
                unlocked = raw.mapValues { Date(timeIntervalSince1970: $0) }
            }
        }
    }

    var count: Int { all.filter { unlocked[$0.id] != nil }.count }
    var total: Int { all.count }
    var summary: String { "\(count)/\(total)" }

    func isUnlocked(_ id: String) -> Bool { unlocked[id] != nil }
    func unlockedAt(_ id: String) -> Date? { unlocked[id] }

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

    /// 把現在達成的丟進來，新解鎖的記下時間、排隊跳提示。
    /// 第一次同步（剛更新、剛裝好）只記不跳，免得舊使用者一次跳一整排
    func sync(earned: Set<String>, now: Date = Date()) {
        let fresh = all.filter { earned.contains($0.id) && unlocked[$0.id] == nil }
        guard !fresh.isEmpty || !synced else { return markSynced() }
        for a in fresh { unlocked[a.id] = now }
        if synced {
            queue.append(contentsOf: fresh)
            if banner == nil { showNext() }
        }
        markSynced()
        persist()
    }

    /// 提示收掉，換下一個
    func dismissBanner() {
        banner = nil
        showNext()
    }

    /// 清掉（app 的「全部清除」用）
    func reset() {
        unlocked = [:]
        queue = []
        banner = nil
        persist()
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
    }
}

// MARK: - 畫面

/// 間距、大小（套件裡沒有代號，照 VeggieKit 的 VeggieSpace 那幾種）
private enum AchievementLayout {
    static let small: CGFloat = 4
    static let medium: CGFloat = 12
    static let large: CGFloat = 16
    static let section: CGFloat = 24
    static let badge: CGFloat = 56
    static let bannerBadge: CGFloat = 36
    static let corner: CGFloat = 20
    static let minCell: CGFloat = 96
}

/// 一枚徽章：圓底＋圖示。沒解鎖是淡的，旁邊一把小鎖
struct VeggieAchievementBadge: View {
    var item: VeggieAchievement
    var on: Bool
    var size: CGFloat = AchievementLayout.badge
    @Environment(\.veggieStyle) private var style

    var body: some View {
        ZStack {
            Circle()
                .fill(on ? style.accent.opacity(0.16) : style.textTertiary.opacity(0.12))
            Circle()
                .strokeBorder(on ? style.accent : style.textTertiary.opacity(0.4), lineWidth: on ? 2 : 1)
            Image(systemName: on || !item.hidden ? item.icon : "questionmark")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(on ? style.accent : style.textTertiary)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if !on {
                Image(systemName: "lock.fill")
                    .font(.system(size: size * 0.2, weight: .bold))
                    .foregroundStyle(style.textTertiary)
                    .padding(size * 0.06)
                    .background(style.surface, in: Circle())
            }
        }
        .accessibilityHidden(true)
    }
}

/// 成就頁：上面「已解鎖 N／M」和進度條，下面分組三欄徽章
struct VeggieAchievementsView: View {
    var book: VeggieAchievementBook
    @Environment(\.veggieStyle) private var style
    private let columns = [GridItem(.adaptive(minimum: AchievementLayout.minCell), spacing: AchievementLayout.medium, alignment: .top)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AchievementLayout.section) {
                header
                ForEach(book.groups, id: \.title) { g in
                    VStack(alignment: .leading, spacing: AchievementLayout.medium) {
                        Text(g.title)
                            .font(style.headline)
                            .foregroundStyle(style.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: columns, alignment: .leading, spacing: AchievementLayout.large) {
                            ForEach(g.items) { cell($0) }
                        }
                        .padding(AchievementLayout.large)
                        .background(style.surface, in: RoundedRectangle(cornerRadius: AchievementLayout.corner, style: .continuous))
                    }
                }
                Text("只數做了的，不數連續。斷了也不會拿走。")
                    .font(style.footnote)
                    .foregroundStyle(style.textSecondary)
            }
            .padding(.horizontal, AchievementLayout.section - AchievementLayout.small)
            .padding(.vertical, AchievementLayout.large)
        }
        .background(style.canvas)
        .navigationTitle("成就")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: AchievementLayout.medium) {
            HStack(alignment: .firstTextBaseline) {
                Text("已解鎖")
                    .font(style.subheadline)
                    .foregroundStyle(style.textSecondary)
                Spacer()
                Text("\(book.count) / \(book.total)")
                    .font(style.headline)
                    .monospacedDigit()
                    .foregroundStyle(style.textPrimary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(style.textTertiary.opacity(0.2))
                    Capsule().fill(style.accent)
                        .frame(width: book.total == 0 ? 0 : geo.size.width * CGFloat(book.count) / CGFloat(book.total))
                }
            }
            .frame(height: 8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("已解鎖 \(book.count) 個，共 \(book.total) 個")
    }

    private func cell(_ a: VeggieAchievement) -> some View {
        let on = book.isUnlocked(a.id)
        let secret = a.hidden && !on
        return VStack(spacing: AchievementLayout.small * 2) {
            VeggieAchievementBadge(item: a, on: on)
            Text(secret ? "？？？" : a.title)
                .font(style.subheadline.weight(.semibold))
                .foregroundStyle(on ? style.textPrimary : style.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(secret ? "做著做著就知道了" : a.detail)
                .font(style.footnote)
                .foregroundStyle(style.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let d = book.unlockedAt(a.id) {
                Text(d.formatted(.dateTime.year().month().day()))
                    .font(style.footnote)
                    .monospacedDigit()
                    .foregroundStyle(style.textTertiary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(on ? "已解鎖：\(a.title)，\(a.detail)" : (secret ? "還沒解鎖的驚喜成就" : "還沒解鎖：\(a.title)，\(a.detail)"))
    }
}

/// 解鎖時從上面滑下來的提示，三秒自己收，點一下也收
struct VeggieAchievementBannerModifier: ViewModifier {
    var book: VeggieAchievementBook
    @Environment(\.veggieStyle) private var style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let a = book.banner {
                banner(a)
                    .padding(.horizontal, AchievementLayout.large)
                    .padding(.top, AchievementLayout.small)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    .task(id: a.id) {
                        try? await Task.sleep(for: .seconds(3))
                        withAnimation(.smooth) { book.dismissBanner() }
                    }
                    .zIndex(10)
            }
        }
        .animation(.smooth, value: book.banner?.id)
    }

    private func banner(_ a: VeggieAchievement) -> some View {
        Button {
            withAnimation(.smooth) { book.dismissBanner() }
        } label: {
            HStack(spacing: AchievementLayout.medium) {
                VeggieAchievementBadge(item: a, on: true, size: AchievementLayout.bannerBadge)
                VStack(alignment: .leading, spacing: AchievementLayout.small / 2) {
                    Text("解鎖成就")
                        .font(style.footnote)
                        .foregroundStyle(style.textSecondary)
                    Text(a.title)
                        .font(style.headline)
                        .foregroundStyle(style.textPrimary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, AchievementLayout.large)
            .padding(.vertical, AchievementLayout.medium)
            .background(style.surface, in: Capsule())
            .overlay(Capsule().strokeBorder(style.accent.opacity(0.35), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("解鎖成就：\(a.title)")
        .accessibilityHint("點兩下收起來")
    }
}

extension View {
    /// 在畫面最外層掛一次：有新成就就從上面跳提示
    func veggieAchievementBanner(_ book: VeggieAchievementBook) -> some View {
        modifier(VeggieAchievementBannerModifier(book: book))
    }
}
