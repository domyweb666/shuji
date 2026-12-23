import SwiftUI

/// 設定頁最上面的「成就」（照豆鍵的入口 A）：紙卡（2026-12-23 從深梅紫卡改），標題和拿到幾張，
/// 一排橫滑的小貼紙卡（新拿到的、最近拿到的、快拿到的），最下面一列「所有成就 ›」
struct AchievementsEntry: View {
    let book: VeggieAchievementBook
    /// 代號 → 數到哪（ShujiAchievements.progress）
    let progress: [String: VeggieProgress]
    /// 推進成就頁
    let openAll: () -> Void

    @State private var detail: VeggieAchievement?
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 128
    @ScaledMetric(relativeTo: .body) private var stickerSize: CGFloat = 88

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            strip
            Rectangle()
                .fill(Theme.line)
                .frame(height: Sz.hairline)
            seeAllRow
        }
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .environment(\.domyOnPaper, true)
        .fullScreenCover(item: $detail) { a in
            AchievementDetailView(book: book, item: a, progress: ringProgress(a), fresh: book.isFresh(a.id))
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
            Text(AchievementText.title)
                .font(Ty.title3.font)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Sp.s2)
            Text(AchievementText.score(book.count, of: book.total))
                .font(Ty.subheadline.font)
                .monospacedDigit()
                .foregroundStyle(Theme.sub)
        }
        .padding(.horizontal, Sp.s4 + Sp.s1 / 2)
        .padding(.top, Sp.s4)
        .padding(.bottom, Sp.s1)
    }

    @ViewBuilder private var strip: some View {
        let items = book.strip(progress: progress)
        if !items.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: Sp.s2 + Sp.s1 / 2) {
                    ForEach(items) { a in
                        card(a)
                    }
                }
                .padding(.horizontal, Sp.s3 + Sp.s1 / 2)
                .padding(.vertical, Sp.s3)
            }
            // 設定頁本身在左右滑的三頁裡：這一排塞得下就不彈，左右滑照樣換頁
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        }
    }

    /// 進度環只給沒拿到的累積型
    private func ringProgress(_ a: VeggieAchievement) -> VeggieProgress? {
        guard !book.isUnlocked(a.id), !a.hidden, let p = progress[a.id], p.goal > 1 else { return nil }
        return p
    }

    /// 一張小卡：貼紙、名稱、拿到那天或數到多少
    private func card(_ a: VeggieAchievement) -> some View {
        let date = book.unlockedAt(a.id)
        let ring = ringProgress(a)
        let fresh = book.isFresh(a.id)
        return Button {
            detail = a
        } label: {
            VStack(spacing: Sp.s1 / 2) {
                StickerView(item: a, got: date != nil, size: stickerSize, progress: ring)
                Text(AchievementText.shownName(a, got: date != nil))
                    .font(Ty.headline.font)
                    .foregroundStyle(Theme.ink)
                Text(caption(a, date: date, ring: ring))
                    .font(Ty.footnote.font)
                    .monospacedDigit()
                    .foregroundStyle(Theme.sub)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s1 + Sp.s1 / 2)
            .padding(.top, Sp.s2)
            .padding(.bottom, Sp.s2 + Sp.s1 / 2)
            .frame(width: cardWidth)
            .background(Theme.sunk, in: RoundedRectangle(cornerRadius: Rd.lg, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if fresh {
                    AchievementNewTag()
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Rd.lg, style: .continuous))
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(AchievementText.spoken(a, date: date, progress: ring))
        .accessibilityValue(fresh ? AchievementText.newTag : "")
    }

    /// 「12/09 拿到」「14／30」「還沒拿到」
    private func caption(_ a: VeggieAchievement, date: Date?, ring: VeggieProgress?) -> String {
        if let date {
            return AchievementText.shortDay(date) + " 拿到"
        }
        if let ring {
            return AchievementText.count(ring)
        }
        return AchievementText.notYet
    }

    private var seeAllRow: some View {
        Button(action: openAll) {
            HStack(spacing: Sp.s3) {
                Image(systemName: "seal")
                    .font(Ty.body.font)
                    .foregroundStyle(Theme.strong)
                    .frame(width: Sp.s6)
                    .accessibilityHidden(true)
                Text(AchievementText.seeAll)
                    .font(Ty.body.font)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: Sp.s2)
                Image(systemName: "chevron.right")
                    .font(Ty.footnote.font.weight(.semibold))
                    .foregroundStyle(Theme.faint)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Sp.s4 + Sp.s1 / 2)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
