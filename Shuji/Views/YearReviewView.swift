import SwiftUI
import UIKit

// 年度回顧的畫面（完整版第 8 項）。數字在 Core/YearReview.swift 算好，字在 YearReviewWords，這裡只畫。
// - YearReviewEntry：紀錄頁最上面那張卡「你的 2026」（12/20 到隔年 1/31）。沒買的人也看得到，點了開付費頁
// - YearReviewView：六頁左右滑的紙卡，整頁彈出來
// - YearSummaryCard：最後一頁存出去的那張圖（ImageRenderer 畫，ShareLink 交給系統的分享單，不用另外要相簿權限）

private enum YearSize {
    /// 養過的那一頁：一隻的位子多寬、最高多高
    /// 寬度加總（402 寬的手機，紙卡內 322）：三欄中間兩個 12，一欄 99，放得下 88
    static let slime: CGFloat = 88 // domy-ignore: 插畫尺寸
    static let slimeHeight: CGFloat = 80 // domy-ignore: 插畫尺寸
    /// 跳過那一頁字下面那一隻（跟牠的卡最上面那隻一樣大）
    static let big: CGFloat = 132 // domy-ignore: 插畫尺寸
    static let bigHeight: CGFloat = 120 // domy-ignore: 插畫尺寸
    /// 總表上面那一排小的
    static let small: CGFloat = 48 // domy-ignore: 插畫尺寸
    /// 每個月做了幾天的直條：31 天那條多高
    static let plot: CGFloat = 160 // domy-ignore: 圖表高度
    /// 存出去的圖多寬（點），存的時候放大三倍
    static let shareWidth: CGFloat = 360 // domy-ignore: 存出去的圖的寬
    static let shareScale: CGFloat = 3 // domy-ignore: 存出去的圖放大幾倍
    /// 明信片歪幾度（跟牠的卡一樣）
    static let tilt: Double = 1.5 // domy-ignore: 插畫位置
    /// 下面那排頁點
    static let dot: CGFloat = Sp.s2
}

// MARK: - 紀錄頁最上面那張卡

struct YearReviewEntry: View {
    @Environment(Store.self) private var store
    @State private var open: YearReview? = nil
    @State private var paywall: Bool = false
    private let purchases = Purchases.shared

    var body: some View {
        if let review = store.state.yearCard(today: store.today) {
            let full: Bool = purchases.can(.yearReview)
            Button {
                if full { open = review } else { paywall = true }
            } label: {
                face(review, full: full)
            }
            .buttonStyle(DomyPressStyle())
            .accessibilityLabel(YearReviewWords.title(review.year) + "，" + YearReviewWords.cardSub
                                + (full ? "" : "，" + YearReviewWords.locked))
            .sheet(item: $open) { r in YearReviewView(review: r) }
            .sheet(isPresented: $paywall) { PaywallSheet(from: .yearReview) }
        }
    }

    private func face(_ review: YearReview, full: Bool) -> some View {
        HStack(spacing: Sp.s3) {
            Image(systemName: "calendar")
                .font(Ty.title3.font)
                .foregroundStyle(Theme.strong)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(verbatim: YearReviewWords.title(review.year))
                    .domyType(Ty.headline)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(YearReviewWords.cardSub)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
            }
            Spacer(minLength: Sp.s2)
            if !full {
                Text(YearReviewWords.locked)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
            }
            Image(systemName: "chevron.right")
                .font(Ty.footnote.font.weight(.semibold))
                .foregroundStyle(Theme.faint)
                .accessibilityHidden(true)
        }
        .frame(minHeight: Sz.touch)
        .paperCard()
        .contentShape(Rectangle())
    }
}

// MARK: - 六頁

struct YearReviewView: View {
    var review: YearReview
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var page: Int
    /// 最後一頁要存的那張圖，打開時畫好
    @State private var shot: UIImage? = nil

    /// start：一打開停在第幾頁（0 起算；截圖用）
    init(review: YearReview, start: Int = 0) {
        self.review = review
        _page = State(initialValue: start)
    }

    private var pages: Int { YearReviewWords.captions.count }

    /// 牠們那一年年底的樣子（還沒過完的年就是今天的樣子）
    private var lookDay: DayKey {
        min(store.today, DayKey(year: review.year, month: 12, day: 31))
    }

    private func look(_ habitID: String) -> SlimeLook? {
        store.state.slimeProfile(habitID, today: lookDay)?.look
    }

    private func name(_ habitID: String) -> String? {
        store.state.slimeProfile(habitID, today: lookDay)?.name
    }

    var body: some View {
        VStack(spacing: Sp.s3) {
            top
            TabView(selection: $page) {
                ForEach(0..<pages, id: \.self) { i in
                    paper(i)
                        .padding(.horizontal, Sz.screenMargin)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            dots
        }
        .padding(.top, Sp.s5)
        .padding(.bottom, Sp.s5)
        .fullSheet()
        .task {
            if shot == nil { shot = renderShot() }
        }
    }

    // MARK: 上面那一列、下面的頁點

    private var top: some View {
        HStack(spacing: Sp.s3) {
            Text(verbatim: YearReviewWords.title(review.year))
                .domyType(Ty.title2)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            RoundIconButton("xmark", label: YearReviewWords.close) { dismiss() }
        }
        .padding(.horizontal, Sz.screenMargin)
    }

    private var dots: some View {
        HStack(spacing: Sp.s2) {
            ForEach(0..<pages, id: \.self) { i in
                Circle()
                    .fill(i == page ? Theme.accent : Theme.paper)
                    .frame(width: YearSize.dot, height: YearSize.dot)
            }
        }
        .frame(height: Sp.s5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(YearReviewWords.pageSpoken(page))
    }

    // MARK: 一頁紙卡

    /// 內容比紙卡矮就上下置中（minHeight 給紙卡的高）；比紙卡高照舊從上面開始、可以捲
    private func paper(_ i: Int) -> some View {
        GeometryReader { geo in
            paperScroll(i, height: geo.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .environment(\.domyOnPaper, true)
    }

    private func paperScroll(_ i: Int, height: CGFloat) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Sp.s6) {
                VStack(alignment: .leading, spacing: Sp.s2) {
                    Text(YearReviewWords.captions[i])
                        .domyType(Ty.footnote)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.strong)
                    Text(verbatim: head(i))
                        .domyType(Ty.title1)
                        .monospacedDigit()
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    if let line = sub(i) {
                        Text(verbatim: line)
                            .domyType(Ty.body)
                            .monospacedDigit()
                            .foregroundStyle(Theme.sub)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                art(i)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s5)
            .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func head(_ i: Int) -> String {
        switch i {
        case 0: return YearReviewWords.daysHead(review)
        case 1: return YearReviewWords.raisedHead(review)
        case 2: return YearReviewWords.graduatedHead(review)
        case 3: return YearReviewWords.skipHead(review)
        case 4: return YearReviewWords.placesHead(review)
        default: return YearReviewWords.title(review.year)
        }
    }

    private func sub(_ i: Int) -> String? {
        switch i {
        case 0: return YearReviewWords.daysSub(review)
        case 2: return YearReviewWords.graduatedSub(review)
        case 3: return YearReviewWords.skipSub(review)
        case 4: return YearReviewWords.placesSub(review)
        default: return nil
        }
    }

    @ViewBuilder
    private func art(_ i: Int) -> some View {
        switch i {
        case 0: monthBars
        case 1: slimeGrid(review.slimes)
        case 2: slimeGrid(review.slimes.filter { $0.graduated })
        case 3: skipSlime
        case 4: postcardGrid
        default: summary
        }
    }

    // MARK: 第 1 頁：十二個月各做了幾天

    private var monthBars: some View {
        VStack(spacing: Sp.s2) {
            HStack(alignment: .bottom, spacing: Sp.s1) {
                ForEach(0..<12, id: \.self) { m in
                    let days: Int = m < review.months.count ? review.months[m] : 0
                    RoundedRectangle(cornerRadius: Sp.s1, style: .continuous)
                        .fill(days > 0 ? Theme.accent : Theme.sunk)
                        .frame(maxWidth: .infinity)
                        .frame(height: max(Sp.s1, YearSize.plot * CGFloat(min(31, days)) / 31))
                }
            }
            .frame(height: YearSize.plot, alignment: .bottom)
            HStack(spacing: Sp.s1) {
                ForEach(0..<12, id: \.self) { m in
                    Text(verbatim: "\(m + 1)")
                        .domyType(Ty.caption)
                        .monospacedDigit()
                        .foregroundStyle(Theme.sub)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(monthsSpoken)
    }

    /// 讀屏：只念有做的月份
    private var monthsSpoken: String {
        var parts: [String] = []
        for (m, days) in review.months.enumerated() where days > 0 {
            parts.append("\(m + 1) 月 \(days) 天")
        }
        return parts.joined(separator: "，")
    }

    // MARK: 第 2、3 頁：牠們

    @ViewBuilder
    private func slimeGrid(_ list: [YearSlime]) -> some View {
        if !list.isEmpty {
            let columns: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: Sp.s3, alignment: .top), count: 3)
            LazyVGrid(columns: columns, spacing: Sp.s5) {
                ForEach(list) { s in
                    slimeCell(s)
                }
            }
        }
    }

    private func slimeCell(_ s: YearSlime) -> some View {
        let found: SlimeLook? = look(s.id)
        let called: String = name(s.id) ?? s.title
        return VStack(spacing: Sp.s2) {
            // 每一隻高矮不一：放進一樣高的框、腳貼底，下面的名字才會在同一條線上。
            // 框高是最高的那一隻再加頭上的配件、草帽高出位子的那一截
            ZStack(alignment: .bottom) {
                if let found {
                    SlimeView(look: found,
                              width: SlimeView.fitted(found.kind, width: YearSize.slime, height: YearSize.slimeHeight),
                              moving: false)
                }
            }
            .frame(height: YearSize.slimeHeight + YearSize.slime * SlimeView.headroom, alignment: .bottom)
            VStack(spacing: Sp.s1) {
                Text(called)
                    .domyType(Ty.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.ink)
                Text(s.title)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                Text(verbatim: YearReviewWords.raisedDays(s))
                    .domyType(Ty.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.sub)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(called)，\(s.title)，\(YearReviewWords.raisedDays(s))")
    }

    // MARK: 第 4 頁：字下面一隻打盹的

    /// 這一年最後開始養的那一隻（通常是現在在養的），閉著眼睛。只是畫，讀屏不念
    @ViewBuilder
    private var skipSlime: some View {
        if let found = review.slimes.last.flatMap({ look($0.id) }) {
            SlimeView(look: found,
                      width: SlimeView.fitted(found.kind, width: YearSize.big, height: YearSize.bigHeight),
                      asleep: true,
                      moving: false)
                // 頭上的配件、草帽高出位子的那一截
                .padding(.top, YearSize.big * SlimeView.headroom)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
        }
    }

    // MARK: 第 5 頁：明信片

    @ViewBuilder
    private var postcardGrid: some View {
        if !review.places.isEmpty {
            let columns: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: Sp.s3, alignment: .top), count: 2)
            LazyVGrid(columns: columns, spacing: Sp.s5) {
                ForEach(review.places) { card in
                    postcard(card)
                }
            }
        }
    }

    private func postcard(_ card: Postcard) -> some View {
        let found: SlimeLook? = store.state.slimeProfile(card.habit, today: card.day)?.look
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        return VStack(spacing: Sp.s2) {
            GeometryReader { geo in
                PostcardArt(spot: card.spot, look: found, width: geo.size.width)
            }
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .padding(Sp.s1)
            .background(Color.white, in: shape) // domy-ignore: 明信片的白邊，淺深同色
            .domyShadow(DomyTokens.Elevation.level1)
            .rotationEffect(.degrees(card.spot.tilt > 0 ? YearSize.tilt : -YearSize.tilt))
            Text(card.spot.name)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.sub)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.spot.name)
        .accessibilityAddTraits(.isImage)
    }

    // MARK: 第 6 頁：總表

    /// 總表上面那一排：這一年養過的，最多五隻
    private var summaryLooks: [SlimeLook] {
        Array(review.slimes.compactMap { look($0.id) }.prefix(5))
    }

    /// 存出去的那張圖。固定用淺色畫，誰收到都是同一個樣子。截圖測試也叫這一支，拍到的就是真的存出去的那張
    @MainActor
    static func shareImage(review: YearReview, looks: [SlimeLook]) -> UIImage? {
        let card = YearSummaryCard(review: review, looks: looks)
            .frame(width: YearSize.shareWidth)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = YearSize.shareScale
        return renderer.uiImage
    }

    /// 存出去的圖多寬（點）
    static let shareWidth: CGFloat = YearSize.shareWidth

    private var summary: some View {
        VStack(alignment: .leading, spacing: Sp.s5) {
            YearSummaryBody(review: review, looks: summaryLooks)
            if let shot {
                let image = Image(uiImage: shot)
                ShareLink(item: image, preview: SharePreview(YearReviewWords.title(review.year), image: image)) {
                    Text(YearReviewWords.save)
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: Sz.button)
                        .background(Theme.accent, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(DomyPressStyle())
            }
        }
    }

    @MainActor
    private func renderShot() -> UIImage? {
        YearReviewView.shareImage(review: review, looks: summaryLooks)
    }
}

// MARK: - 總表

/// 總表的內容：一排牠們、四個數字、最常跳過的原因。最後一頁和存出去的圖共用
struct YearSummaryBody: View {
    var review: YearReview
    var looks: [SlimeLook]

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s5) {
            if !looks.isEmpty {
                HStack(alignment: .bottom, spacing: Sp.s2) {
                    ForEach(Array(looks.enumerated()), id: \.offset) { _, look in
                        SlimeView(look: look,
                                  width: SlimeView.fitted(look.kind, width: YearSize.small, height: YearSize.small),
                                  moving: false)
                    }
                }
                .padding(.top, YearSize.small * SlimeView.headroom)
                .accessibilityHidden(true)
            }
            VStack(spacing: Sp.s3) {
                HStack(alignment: .top, spacing: Sp.s3) {
                    stat("\(review.doneDays)", YearReviewWords.unitDays, YearReviewWords.statDone)
                    stat("\(review.slimes.count)", YearReviewWords.unitSlimes, YearReviewWords.statRaised)
                }
                HStack(alignment: .top, spacing: Sp.s3) {
                    stat("\(review.graduated)", YearReviewWords.unitSlimes, YearReviewWords.statGraduated)
                    stat("\(review.places.count)", YearReviewWords.unitPlaces, YearReviewWords.statPlaces)
                }
            }
            if let line = YearReviewWords.summarySkip(review) {
                Text(line)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 一格數字：紙上的凹色格
    private func stat(_ value: String, _ unit: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s1) {
                Text(verbatim: value)
                    .domyType(Ty.title1)
                    .monospacedDigit()
                    .foregroundStyle(Theme.ink)
                Text(unit)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
            }
            Text(label)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Sp.s3)
        .background(Theme.sunk, in: RoundedRectangle(cornerRadius: Rd.md, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(value) \(unit)")
    }
}

/// 存出去的那張圖：牆色底、一張紙卡，上面「你的 2026」，下面總表，右下角 app 名
struct YearSummaryCard: View {
    var review: YearReview
    var looks: [SlimeLook]

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s5) {
            Text(verbatim: YearReviewWords.title(review.year))
                .domyType(Ty.title1)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
            YearSummaryBody(review: review, looks: looks)
            Text(YearReviewWords.appName)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.sub)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(Sp.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .padding(Sp.s5)
        .background(Theme.wall)
    }
}
