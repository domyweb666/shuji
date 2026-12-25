import SwiftUI

// 完整版的付費頁（docs/完整版買斷-規格.md「付費頁」）。不放史萊姆，也不放地瓜。
// 2026-12-25 九項做進來：上面兩句，下面一格一格的小圖加短標籤；從哪一項進來，那一格排第一、框起來。
//
// ⚠️ 草稿，多米逐字確認前可能改：FullPromise 裡的每一句（規格「承諾句草稿」1～13）和每一格的短標籤，
// 多米都還沒點頭。要改字只改 FullPromise 這一處，改之前先對規格。送審前一定要他逐字看過。

/// 付費頁上所有的字：上面兩句、每一項的整句（讀屏念這句）、每一格的短標籤與圖示。
/// 草稿，多米逐字確認前可能改
enum FullPromise {
    // 上面兩句（草稿 1、2）
    static let once = "一次買斷，不訂閱。"
    static let free = "養史萊姆、週報一直免費。"

    // 每一項的整句（草稿 3～13）
    static let habits = "同時養到 5 隻（免費 2 隻）。"
    static let view = "窗外的風景自己挑，不挑就每週一自動換。"
    static let widget = "小工具：主畫面、鎖定畫面、待機模式，主畫面可以直接按完成。"
    static let watch = "Apple Watch 按住就記。"
    static let outfit = "幫牠換帽子和配件。"
    static let decor = "大家頁自己佈置。"
    static let health = "走路、睡眠讓健康 App 幫你記。"
    static let streak = "連續天數，請假不算斷。"
    static let yearReview = "每年一份年度回顧。"
    static let templates = "48 個習慣範本。"
    static let audit = "季稽核：一季一次，看要維持、加量、換情境或退場。"

    /// 沒有指定從哪一項進來時的順序（照規格 3～13）
    static let order: [FullFeature] = [
        .fiveHabits, .homeView, .widget, .watch, .outfit, .decor, .health, .streak, .yearReview, .templates, .audit,
    ]

    /// 整句
    static func text(_ feature: FullFeature) -> String {
        switch feature {
        case .fiveHabits: return habits
        case .homeView: return view
        case .widget: return widget
        case .watch: return watch
        case .outfit: return outfit
        case .decor: return decor
        case .health: return health
        case .streak: return streak
        case .yearReview: return yearReview
        case .templates: return templates
        case .audit: return audit
        }
    }

    /// 格子上的短標籤（草稿）
    static func label(_ feature: FullFeature) -> String {
        switch feature {
        case .fiveHabits: return "養到 5 隻"
        case .homeView: return "風景自己挑"
        case .widget: return "小工具"
        case .watch: return "Apple Watch"
        case .outfit: return "帽子和配件"
        case .decor: return "佈置大家頁"
        case .health: return "健康 App 幫你記"
        case .streak: return "連續天數"
        case .yearReview: return "年度回顧"
        case .templates: return "48 個範本"
        case .audit: return "季稽核"
        }
    }

    /// 格子上的小圖（SF Symbol）
    static func icon(_ feature: FullFeature) -> String {
        switch feature {
        case .fiveHabits: return "square.grid.2x2"
        case .homeView: return "photo"
        case .widget: return "rectangle.3.group"
        case .watch: return "applewatch"
        case .outfit: return "tshirt"
        case .decor: return "books.vertical"
        case .health: return "heart"
        case .streak: return "flame"
        case .yearReview: return "calendar"
        case .templates: return "list.bullet.rectangle"
        case .audit: return "leaf"
        }
    }

    struct Tile: Identifiable, Equatable {
        var feature: FullFeature
        var icon: String
        var label: String
        var text: String
        var id: String { feature.rawValue }
    }

    /// 付費頁的格子。from：從哪一項進來，那一項排第一，其餘照原本的順序
    static func tiles(from: FullFeature? = nil) -> [Tile] {
        var list: [FullFeature] = order
        if let from, let i = list.firstIndex(of: from) {
            list.remove(at: i)
            list.insert(from, at: 0)
        }
        return list.map { Tile(feature: $0, icon: icon($0), label: label($0), text: text($0)) }
    }
}

struct PaywallSheet: View {
    /// 從哪一項進來（點了換裝、佈置、鎖著的範本⋯⋯）。nil 是從設定的「完整版」進來，照原本的順序
    var from: FullFeature?
    private let purchases = Purchases.shared
    @Environment(\.dismiss) private var dismiss

    init(from: FullFeature? = nil) {
        self.from = from
    }

    /// 一排三格，格與格隔 12
    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Sp.s3, alignment: .top), count: 3)
    }
    /// 一格至少多高：圖 44、字兩行、上下各 12
    private static let tileHeight: CGFloat = Sp.s12 * 2 + Sp.s4

    var body: some View {
        SheetFrame(full: true, close: true) {
            // 標題那一塊和格子隔 20；標題與兩句之間 8
            VStack(spacing: Sp.s5) {
                VStack(spacing: Sp.s2) {
                    SheetTitle("習慣史萊姆完整版")
                    Text(FullPromise.once)
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                    Text(FullPromise.free)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                LazyVGrid(columns: columns, spacing: Sp.s3) {
                    ForEach(FullPromise.tiles(from: from)) { item in
                        tile(item)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        // 內容捲動，購買和恢復固定在底部
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom }
        .onAppear { purchases.notice = nil }
        .task { await purchases.loadProduct() }
        .onChange(of: purchases.isFull) { _, full in
            if full { Haptic.bloom() }
        }
    }

    /// 一格：紙卡上一個小圖、一行短標籤。進來的那一項圖底換梅紫淡底、外面一圈梅紫框。讀屏念整句
    private func tile(_ item: FullPromise.Tile) -> some View {
        let picked: Bool = item.feature == from
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        return VStack(spacing: Sp.s2) {
            Image(systemName: item.icon)
                .font(Ty.callout.font)
                .foregroundStyle(Theme.strong)
                .frame(width: Sz.touch, height: Sz.touch)
                // 圖後面的圓在紙卡上用凹色；梅紫淡底只給進來的那一項
                .background(picked ? Theme.soft : Theme.sunk, in: Circle())
            Text(item.label)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Sp.s2)
        .padding(.vertical, Sp.s3)
        .frame(maxWidth: .infinity, minHeight: Self.tileHeight, alignment: .top)
        .background(Theme.paper, in: shape)
        .overlay {
            if picked {
                shape.strokeBorder(Theme.accent, lineWidth: Sp.s1 / 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.text)
    }

    // MARK: 底部

    private var bottom: some View {
        VStack(spacing: Sp.s3) {
            message
            if purchases.isFull {
                DomyButton("好", size: .large) { dismiss() }
            } else {
                VStack(spacing: Sp.s2) {
                    DomyButton(buyTitle, size: .large, disabled: waiting) { tapBuy() }
                    DomyButton("恢復購買", variant: .quiet, size: .compact, disabled: purchases.busy) {
                        Task { await purchases.restore() }
                    }
                }
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.vertical, Sp.s3)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity)
        .background(Theme.wall)
    }

    /// 出了問題用提醒框，其他是灰字
    @ViewBuilder
    private var message: some View {
        if let notice = purchases.notice {
            switch notice {
            case .info(let text): DomyInfoStrip(text: text)
            case .problem(let text): WarnBox { Text(text) }
            }
        } else if purchases.isFull {
            DomyInfoStrip(text: "已經是完整版了。")
        } else if purchases.priceMissing {
            WarnBox { Text("現在連不到 App Store，還讀不到價格。") }
        }
    }

    private var waiting: Bool {
        purchases.busy || (purchases.product == nil && !purchases.priceMissing)
    }

    private var buyTitle: String {
        if purchases.busy { return "處理中⋯" }
        if let p = purchases.product { return "購買 \(p.displayPrice)" }
        return purchases.priceMissing ? "點一下重試" : "讀取價格⋯"
    }

    /// 價格還沒讀到就再讀一次，不跳付款
    private func tapBuy() {
        Task {
            if purchases.product == nil {
                await purchases.loadProduct()
            } else {
                await purchases.buy()
            }
        }
    }
}

/// AI 說要完整版才能用時，失敗那句下面這一顆
struct FullVersionButton: View {
    @State private var showing = false

    var body: some View {
        DomyButton("看完整版", variant: .secondary) { showing = true }
            .sheet(isPresented: $showing) { PaywallSheet() }
    }
}
