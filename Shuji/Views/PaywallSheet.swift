import SwiftUI

// 完整版的付費頁（docs/完整版買斷-規格.md「付費頁」）。
// 2026-12-25 重排：上面兩句；主打三樣各一張大卡（左邊小圖，右邊標題加一句說明）；其餘收成「還有」一段短清單。
// 從哪一項進來：是主打三樣之一，那張卡排第一、框起來；是「還有」裡的一項，那一行排第一、加粗上色。
//
// ⚠️ 草稿，多米逐字確認前可能改：
// - FullPromise 上半的承諾句（規格「承諾句草稿」1～13）。這一版的畫面只用到前兩句，3～13 留著對規格。
// - 主打三樣的標題與說明（FullPromise.Hero）、「還有」的每一行（FullPromise.moreLines）。
// 要改字只改 FullPromise 這一處，改之前先對規格。送審前一定要他逐字看過。

/// 付費頁上所有的字：上面兩句、承諾句、主打三樣、「還有」。
/// 草稿，多米逐字確認前可能改
enum FullPromise {
    // 上面兩句（草稿 1、2）
    static let once = "一次買斷，不訂閱。"
    static let free = "養史萊姆、週報一直免費。"

    // 每一項的整句（草稿 3～13）。畫面現在不直接放這幾句，留著跟規格對
    static let habits = "同時養到 5 隻（免費 2 隻）。"
    static let view = "窗外的風景自己挑，不挑就每週一自動換。"
    static let widget = "小工具：主畫面、鎖定畫面、待機模式，主畫面可以直接按完成。"
    static let watch = "Apple Watch 按住就記。"
    static let outfit = "幫牠換帽子和配件。"
    static let decor = "架子自己佈置。"
    static let health = "走路、睡眠讓健康 App 幫你記。"
    static let streak = "連續天數，請假不算斷。"
    static let yearReview = "每年一份年度回顧。"
    static let templates = "48 個習慣範本。"
    static let audit = "季稽核：一季一次，看要維持、加量、換情境或退場。"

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

    // MARK: 主打三樣（新字，草稿）

    /// 主打三樣，一樣一張大卡。順序就是畫面上的順序
    enum Hero: String, CaseIterable, Identifiable {
        case widgetWatch, dress, health

        var id: String { rawValue }

        /// 這張卡講的是哪幾項（從這幾項進來，這張卡排第一）
        var features: [FullFeature] {
            switch self {
            case .widgetWatch: return [.widget, .watch]
            case .dress: return [.outfit, .decor]
            case .health: return [.health]
            }
        }

        /// 標題
        var title: String {
            switch self {
            case .widgetWatch: return "小工具和 Apple Watch"
            case .dress: return "幫牠換裝、佈置架子"
            case .health: return "走路和睡覺自動打勾"
            }
        }

        /// 標題下面那一句
        var detail: String {
            switch self {
            case .widgetWatch: return "主畫面按一下、手錶按住，就記好了。鎖定畫面也看得到今天記了沒。"
            case .dress: return "帽子、眼鏡給牠戴，盆栽、小燈擺上架。"
            case .health: return "接上健康 App，走夠了、睡夠了就幫你記。"
            }
        }

        /// 這一項歸哪張卡。不在主打三樣裡的（在「還有」那一段）是 nil
        static func of(_ feature: FullFeature?) -> Hero? {
            guard let feature else { return nil }
            return allCases.first { $0.features.contains(feature) }
        }
    }

    /// 三張大卡的順序。from：從哪一項進來，它的那張卡排第一，其餘照原本的順序
    static func heroes(from: FullFeature? = nil) -> [Hero] {
        guard let first = Hero.of(from) else { return Hero.allCases }
        return [first] + Hero.allCases.filter { $0 != first }
    }

    // MARK: 還有（新字，草稿）

    /// 「還有」那一段的小標
    static let moreTitle = "還有"

    /// 「還有」的一行
    struct More: Identifiable, Equatable {
        var feature: FullFeature
        var text: String
        var id: String { feature.rawValue }
    }

    /// 「還有」的每一行，照畫面上的順序。名字跟 app 裡叫的一樣（窗外風景、連續天數、看這一季、這一年的回顧），
    /// 數字從程式拿：幾隻、幾個範本、養滿幾天
    @MainActor
    static var moreLines: [More] {
        [
            More(feature: .fiveHabits, text: "同時養 \(Store.fullHabits) 隻，免費是 \(Store.freeHabits) 隻"),
            More(feature: .homeView, text: "窗外風景自己挑"),
            More(feature: .streak, text: "連續天數，跳過不算斷"),
            More(feature: .templates, text: "\(HabitTemplates.all.count) 個習慣範本，選一個就能開始養"),
            More(feature: .audit, text: "\(SeasonWords.entry)：養滿 \(SeasonRule.window) 天，看看要加量還是照舊"),
            More(feature: .yearReview, text: "\(YearReviewWords.cardSub)，每年年底一份"),
        ]
    }

    /// 「還有」那一段的順序。from：從哪一項進來，那一行排第一，其餘照原本的順序
    @MainActor
    static func moreList(from: FullFeature? = nil) -> [More] {
        var list: [More] = moreLines
        if let from, let i = list.firstIndex(where: { $0.feature == from }) {
            let picked: More = list.remove(at: i)
            list.insert(picked, at: 0)
        }
        return list
    }
}

/// 付費頁小圖的固定數字
private enum PaywallSize {
    /// 三張小圖一樣大：方的
    static let picture: CGFloat = 72 // domy-ignore: 插畫尺寸
    /// 換裝那張：牠多寬（上面還要留帽子的高度）、旁邊那盆多高
    static let slime: CGFloat = 48 // domy-ignore: 插畫尺寸
    /// 換裝那張：牠的身體最高多少（比這個高的品種照高縮）
    static let slimeTall: CGFloat = 38 // domy-ignore: 插畫尺寸
    static let decor: CGFloat = 20 // domy-ignore: 插畫尺寸
    /// 小工具那張：那一小塊小工具多大
    static let widget: CGFloat = 36 // domy-ignore: 插畫尺寸
}

struct PaywallSheet: View {
    /// 從哪一項進來（點了換裝、佈置、鎖著的範本⋯⋯）。nil 是從設定的「完整版」進來，照原本的順序
    var from: FullFeature?
    private let purchases = Purchases.shared
    @Environment(\.dismiss) private var dismiss

    init(from: FullFeature? = nil) {
        self.from = from
    }

    var body: some View {
        SheetFrame(full: true, close: true) {
            // 一塊一塊之間隔 20：標題、三張大卡、「還有」
            VStack(spacing: Sp.s5) {
                // 標題與兩句之間 8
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
                // 卡與卡隔 12
                VStack(spacing: Sp.s3) {
                    ForEach(FullPromise.heroes(from: from)) { hero in
                        heroCard(hero)
                    }
                }
                more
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

    // MARK: 主打三樣

    /// 一張大卡：紙卡上左邊一張小圖，右邊標題加一句說明（圖和字隔 12，卡內四邊 16）。
    /// 進來的那一項：小圖的底換梅紫淡底、卡外面一圈梅紫框
    private func heroCard(_ hero: FullPromise.Hero) -> some View {
        let picked: Bool = FullPromise.Hero.of(from) == hero
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        return HStack(alignment: .center, spacing: Sp.s3) {
            PaywallPicture(hero: hero, picked: picked)
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(hero.title)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(hero.detail)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Sp.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: shape)
        .overlay {
            if picked {
                shape.strokeBorder(Theme.accent, lineWidth: Sp.s1 / 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hero.title + "，" + hero.detail)
    }

    // MARK: 還有

    /// 「還有」：小標下面一張紙卡，一行一項（小標與卡隔 8，行與行隔 12，卡內四邊 16）
    private var more: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        return VStack(alignment: .leading, spacing: Sp.s2) {
            Text(FullPromise.moreTitle)
                .domyType(Ty.headline)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, Sp.s1)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: Sp.s3) {
                ForEach(FullPromise.moreList(from: from)) { line in
                    moreRow(line)
                }
            }
            .padding(Sp.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper, in: shape)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 一行：一個勾加一句。進來的那一項加粗、換梅紫
    private func moreRow(_ line: FullPromise.More) -> some View {
        let picked: Bool = line.feature == from
        return HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
            Image(systemName: "checkmark")
                .font(Ty.footnote.font)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.strong)
                .accessibilityHidden(true)
            Text(line.text)
                .domyType(Ty.subheadline)
                .fontWeight(picked ? .semibold : .regular)
                .foregroundStyle(picked ? Theme.strong : Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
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
        // 這一條的上緣往上 16 是一段牆色的淡出：捲動的內容到這裡是慢慢淡掉，不是被一刀切斷，看得出下面還有。
        // 捲到底時內容底下本來就留了 16（SheetFrame），最後一張卡整張在淡出的上面
        .overlay(alignment: .top) {
            LinearGradient(colors: [Theme.wall.opacity(0), Theme.wall], startPoint: .top, endPoint: .bottom)
                .frame(height: Sp.s4)
                .offset(y: -Sp.s4)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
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

/// 大卡左邊那張小圖。三張一樣大（72 見方、凹色圓角底），都用現成的東西拼：SF Symbols、牠的畫法、擺飾的圖。
/// 只是裝飾，讀屏不念（卡自己念標題和說明）
private struct PaywallPicture: View {
    var hero: FullPromise.Hero
    /// 進來的那一項：底換梅紫淡底
    var picked: Bool

    /// 換裝那張畫的牠：紫水晶成體（紫色那隻，跟其他畫面的主角同一隻），戴貝雷帽和墨鏡（Wardrobe 的 id）。
    /// 2026-12-27：毛線帽、圓眼鏡改成玩得到的，這裡換成完整版才有的兩件（WearRule.fullOnly）
    private static let model = SlimeLook(
        kind: .taro, stage: .adult, ease: 1, traits: [],
        outfit: SlimeOutfit(hat: "hat-beret", face: "face-shades"))

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        ZStack {
            shape.fill(picked ? Theme.soft : Theme.sunk)
            art
        }
        .frame(width: PaywallSize.picture, height: PaywallSize.picture)
        .clipShape(shape)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var art: some View {
        switch hero {
        case .widgetWatch: widgetWatch
        case .dress: dress
        case .health: health
        }
    }

    /// 一小塊小工具（紙色方塊裡一個打好的勾），旁邊一支手錶
    private var widgetWatch: some View {
        HStack(alignment: .bottom, spacing: Sp.s1) {
            Image(systemName: "checkmark.circle.fill")
                .font(Ty.title3.font)
                .foregroundStyle(Theme.accent)
                .frame(width: PaywallSize.widget, height: PaywallSize.widget)
                .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.sm, style: .continuous))
            Image(systemName: "applewatch")
                .font(Ty.title2.font)
                .foregroundStyle(Theme.strong)
        }
    }

    /// 戴著帽子和墨鏡的牠，旁邊一盆盆栽。沒買的人也要看得到穿戴，所以用試穿的畫法（tryOn）；不動
    private var dress: some View {
        // 牠是主角：站在中間偏左一點，盆栽小小的靠右下，兩個站在同一條底線上（離小圖底 12）。
        // 牠最高 38，上面帽子再高出寬的 0.24，整個還在小圖裡面
        let width: CGFloat = SlimeView.fitted(PaywallPicture.model.kind, width: PaywallSize.slime,
                                              height: PaywallSize.slimeTall)
        return ZStack(alignment: .bottom) {
            SlimeView(look: PaywallPicture.model, width: width, moving: false, tryOn: true)
                .offset(x: -Sp.s1)
            Image("Decor-Plant")
                .resizable()
                .scaledToFit()
                .frame(height: PaywallSize.decor)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, Sp.s1)
        }
        .padding(.bottom, Sp.s3)
        .frame(width: PaywallSize.picture, height: PaywallSize.picture, alignment: .bottom)
    }

    /// 走路、睡覺兩個小圖，右下角一個打好的勾
    private var health: some View {
        VStack(alignment: .trailing, spacing: Sp.s1) {
            HStack(alignment: .bottom, spacing: Sp.s2) {
                Image(systemName: "figure.walk")
                Image(systemName: "bed.double.fill")
            }
            .font(Ty.title3.font)
            .foregroundStyle(Theme.strong)
            Image(systemName: "checkmark.circle.fill")
                .font(Ty.footnote.font)
                .foregroundStyle(Theme.accent)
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
