import SwiftUI

/// 所有成就（照豆鍵）：拿到幾張、分類格子（拿到的是貼紙、沒拿到的是白剪影，累積型疊進度環、秘密的疊問號）。
/// 從設定頁最上面那張卡、田的獎盃推進來；深梅紫底、奶油字。
/// 名字和參數照舊（RootView 的 RouteView 用 VeggieAchievementsView(book:)），進度從 Store 算
struct VeggieAchievementsView: View {
    var book: VeggieAchievementBook

    @Environment(Store.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var detail: VeggieAchievement?
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var stickerSize: CGFloat = 116

    var body: some View {
        let progress = ShujiAchievements.progress(store.state, today: store.today)
        ScrollView {
            VStack(alignment: .leading, spacing: Sp.s6) {
                score
                ForEach(book.groups, id: \.title) { g in
                    AchievementGroupSection(
                        book: book, title: g.title, items: g.items, progress: progress,
                        stickerSize: stickerSize, oneColumn: typeSize.isAccessibilitySize
                    ) { detail = $0 }
                }
                Text(AchievementText.footnote)
                    .domyType(Ty.footnote)
                    .foregroundStyle(AchievementPalette.creamSecondary)
                    .padding(.horizontal, Sp.s1)
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, Sp.s2)
            .padding(.bottom, Sp.s8)
            .frame(maxWidth: Theme.contentMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .background { AchievementPalette.background.ignoresSafeArea() }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AchievementPalette.top, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .fullScreenCover(item: $detail) { a in
            AchievementDetailView(book: book, item: a, progress: AchievementGroupSection.ring(a, book: book, progress: progress),
                                  fresh: book.isFresh(a.id))
        }
    }

    private var score: some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            Text(AchievementText.title)
                .domyType(Ty.largeTitle)
                .foregroundStyle(AchievementPalette.cream)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
                Text(verbatim: "\(book.count)")
                    .font(.system(size: scoreSize, weight: .bold)) // domy-ignore: 大數字，照豆鍵 64
                    .monospacedDigit()
                    .foregroundStyle(AchievementPalette.cream)
                Text(verbatim: "／\(book.total) 張")
                    .font(Ty.title2.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AchievementText.score(book.count, of: book.total))
        }
    }
}

/// 一個分類：標題、小字、拿到幾張，下面兩欄格子（字放很大時改一欄）
private struct AchievementGroupSection: View {
    let book: VeggieAchievementBook
    let title: String
    let items: [VeggieAchievement]
    let progress: [String: VeggieProgress]
    let stickerSize: CGFloat
    let oneColumn: Bool
    let open: (VeggieAchievement) -> Void

    /// 進度環只給沒拿到的累積型
    static func ring(_ a: VeggieAchievement, book: VeggieAchievementBook, progress: [String: VeggieProgress]) -> VeggieProgress? {
        guard !book.isUnlocked(a.id), !a.hidden, let p = progress[a.id], p.goal > 1 else { return nil }
        return p
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            header
            if oneColumn {
                VStack(spacing: Sp.s3) {
                    ForEach(items) { a in
                        cell(a)
                    }
                }
            } else {
                Grid(horizontalSpacing: Sp.s3, verticalSpacing: Sp.s3) {
                    ForEach(Self.pairs(items), id: \.self) { pair in
                        GridRow {
                            ForEach(pair) { a in
                                cell(a)
                            }
                        }
                    }
                }
            }
        }
    }

    private var header: some View {
        let got = items.filter { book.isUnlocked($0.id) }.count
        return HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
            Text(title)
                .font(Ty.title3.font)
                .foregroundStyle(AchievementPalette.cream)
                .accessibilityAddTraits(.isHeader)
            if let note = ShujiAchievements.groupNotes[title] {
                Text(note)
                    .font(Ty.subheadline.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
            }
            Spacer(minLength: Sp.s2)
            Text(verbatim: "\(got)／\(items.count)")
                .font(Ty.subheadline.font)
                .monospacedDigit()
                .foregroundStyle(AchievementPalette.creamSecondary)
        }
        .padding(.horizontal, Sp.s1)
    }

    /// 一格：貼紙、名稱、條件。條件不截斷，同一排兩格一樣高
    private func cell(_ a: VeggieAchievement) -> some View {
        let date = book.unlockedAt(a.id)
        let ring = Self.ring(a, book: book, progress: progress)
        let fresh = book.isFresh(a.id)
        return Button {
            open(a)
        } label: {
            AchievementCellLabel(item: a, date: date, ring: ring, fresh: fresh, stickerSize: stickerSize)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(AchievementText.spoken(a, date: date, progress: ring))
        .accessibilityValue(fresh ? AchievementText.newTag : "")
    }

    /// 兩張一組（一排兩格）
    private static func pairs(_ items: [VeggieAchievement]) -> [[VeggieAchievement]] {
        stride(from: 0, to: items.count, by: 2).map { Array(items[$0 ..< min($0 + 2, items.count)]) }
    }
}

private struct AchievementCellLabel: View {
    let item: VeggieAchievement
    let date: Date?
    let ring: VeggieProgress?
    let fresh: Bool
    let stickerSize: CGFloat

    var body: some View {
        VStack(spacing: Sp.s1) {
            StickerView(item: item, got: date != nil, size: stickerSize, progress: ring)
                .padding(.bottom, Sp.s1)
            Text(AchievementText.shownName(item, got: date != nil))
                .font(Ty.headline.font)
                .foregroundStyle(date != nil ? AchievementPalette.cream : AchievementPalette.creamSecondary)
            Text(AchievementText.shownCondition(item, got: date != nil))
                .domyType(Ty.subheadline)
                .foregroundStyle(AchievementPalette.creamSecondary)
            if let date {
                Text(AchievementText.day(date))
                    .font(Ty.caption.font)
                    .monospacedDigit()
                    .foregroundStyle(AchievementPalette.gold)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Sp.s2 + Sp.s1 / 2)
        .padding(.top, Sp.s3)
        .padding(.bottom, Sp.s3 + Sp.s1 / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AchievementPalette.card, in: RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if fresh {
                AchievementNewTag()
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: Rd.xxl, style: .continuous))
    }
}
