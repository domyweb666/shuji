import SwiftUI

/// 拿到新貼紙時從上面滑下來的一條（照豆鍵）：貼紙小圖＋「拿到新貼紙：名稱」。
/// 幾秒後自己收；點一下打開那張貼紙的詳情（新拿到的會「啪」貼上來）。不發通知、不蓋整頁
struct AchievementBanner: View {
    let item: VeggieAchievement
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Sp.s3) {
                StickerView(item: item, got: true, size: Sp.s12 + Sp.s1)
                    .rotationEffect(.degrees(-6))
                VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                    Text(AchievementText.bannerTitle(item))
                        .font(Ty.headline.font)
                        .foregroundStyle(AchievementPalette.cream)
                    Text(AchievementText.bannerHint)
                        .font(Ty.footnote.font)
                        .foregroundStyle(AchievementPalette.creamSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Sp.s2)
                Image(systemName: "chevron.right")
                    .font(Ty.footnote.font.weight(.semibold))
                    .foregroundStyle(AchievementPalette.creamTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.leading, Sp.s2)
            .padding(.trailing, Sp.s4)
            .padding(.vertical, Sp.s1 + Sp.s1 / 2)
            .background(AchievementPalette.banner, in: RoundedRectangle(cornerRadius: Rd.xxl + Sp.s2, style: .continuous))
            .domyShadow(DomyTokens.Elevation.level2)
            .contentShape(RoundedRectangle(cornerRadius: Rd.xxl + Sp.s2, style: .continuous))
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(AchievementText.bannerTitle(item))
        .accessibilityHint(AchievementText.bannerHint)
    }
}

/// 在畫面最外層掛一次（RootView）：有新成就就從上面跳那一條，點了打開詳情
struct VeggieAchievementBannerModifier: ViewModifier {
    var book: VeggieAchievementBook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var detail: VeggieAchievement?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) { bannerLayer }
            .animation(AchievementMotion.banner, value: book.banner?.id)
            .fullScreenCover(item: $detail) { a in
                AchievementDetailView(book: book, item: a, progress: nil, fresh: book.isFresh(a.id))
            }
    }

    @ViewBuilder private var bannerLayer: some View {
        if let a = book.banner {
            AchievementBanner(item: a) { open(a) }
                .padding(.horizontal, Sp.s4)
                .padding(.top, Sp.s1)
                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                .task(id: a.id) {
                    try? await Task.sleep(for: .seconds(AchievementMotion.bannerSeconds))
                    // 點掉了、換下一張了，這個計時就不算數（不然會把下一張一起收掉）
                    guard !Task.isCancelled, book.banner?.id == a.id else { return }
                    withAnimation(AchievementMotion.banner) { book.dismissBanner() }
                }
                .zIndex(10)
        }
    }

    private func open(_ a: VeggieAchievement) {
        withAnimation(AchievementMotion.banner) { book.dismissBanner() }
        detail = a
    }
}

extension View {
    /// 在畫面最外層掛一次：有新成就就從上面跳提示
    func veggieAchievementBanner(_ book: VeggieAchievementBook) -> some View {
        modifier(VeggieAchievementBannerModifier(book: book))
    }
}
