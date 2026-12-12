import SwiftUI

/// 一張貼紙的詳情（照豆鍵）：日期膠囊、名稱、條件、大貼紙。
/// 大貼紙可以用手指拖著轉（有上限角度，放開彈回），一條斜的反光跟著角度走、只落在貼紙上。
/// 新拿到的打開時貼紙「啪」貼上來。減少動態開著：不轉、不貼。
struct AchievementDetailView: View {
    let book: VeggieAchievementBook
    let item: VeggieAchievement
    /// 沒拿到的累積型才有（日期膠囊寫數到多少、剪影上的進度環）
    let progress: VeggieProgress?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 已經貼好了。新拿到的（還沒看過）一開始是 false，打開時貼上來
    @State private var stuck: Bool
    @State private var tilt = StickerTilt.rest
    /// 這次拖動開始時的角度；沒在拖是 nil
    @State private var dragStart: StickerTilt?

    /// fresh：打開的這一刻是不是還沒看過（由打開的地方傳，init 裡不碰成就本）
    init(book: VeggieAchievementBook, item: VeggieAchievement, progress: VeggieProgress?, fresh: Bool) {
        self.book = book
        self.item = item
        self.progress = progress
        _stuck = State(initialValue: !fresh)
    }

    private var date: Date? {
        book.unlockedAt(item.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            dateCapsule
            Text(AchievementText.shownName(item, got: date != nil))
                .domyType(Ty.title1)
                .foregroundStyle(AchievementPalette.cream)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Sp.s5)
                .accessibilityAddTraits(.isHeader)
            Text(AchievementText.shownCondition(item, got: date != nil))
                .domyType(Ty.body)
                .foregroundStyle(AchievementPalette.creamSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Sp.s2)
            stage
            if !reduceMotion {
                Text(date != nil ? AchievementText.hintGot : AchievementText.hintLocked)
                    .font(Ty.footnote.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
                    .padding(.bottom, Sp.s3)
                    .accessibilityHidden(true)
            }
            Button(AchievementText.close) {
                dismiss()
            }
            .buttonStyle(AchievementButtonStyle())
        }
        .padding(.horizontal, Sp.s6)
        .padding(.top, Sp.s8)
        .padding(.bottom, Sp.s4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { backdrop }
        .onAppear(perform: appear)
    }

    private var backdrop: some View {
        ZStack {
            AchievementPalette.background
            RadialGradient(
                colors: [AchievementPalette.glow.opacity(date != nil ? 0.16 : 0.05), .clear],
                center: UnitPoint(x: 0.5, y: 0.58),
                startRadius: 0,
                endRadius: 260 // domy-ignore: 插畫（光暈大小）
            )
        }
        .ignoresSafeArea()
    }

    /// 「2026/12/09 拿到」「14／30」「還沒拿到」
    private var dateCapsule: some View {
        let text: String
        if let date {
            text = AchievementText.day(date) + " 拿到"
        } else if let progress, progress.goal > 1, !item.hidden {
            text = AchievementText.count(progress)
        } else {
            text = AchievementText.notYet
        }
        let color = date != nil ? AchievementPalette.gold : AchievementPalette.creamSecondary
        return AchievementPill(text: text, color: color)
    }

    /// 放大貼紙的地方。整塊都能拖（手指不用剛好按在貼紙上）
    private var stage: some View {
        GeometryReader { geo in
            let side = min(min(geo.size.width, geo.size.height) * 0.9, 290) // domy-ignore: 插畫（大貼紙上限）
            sticker(side)
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(minHeight: 160) // domy-ignore: 插畫（大貼紙最少要這麼高）
        .contentShape(Rectangle())
        .gesture(turn, including: reduceMotion ? .none : .all)
    }

    private func sticker(_ side: CGFloat) -> some View {
        StickerView(item: item, got: date != nil, size: side, progress: progress)
            .overlay { glare }
            .rotationEffect(.degrees(-4))
            .rotation3DEffect(.degrees(tilt.y), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
            .rotation3DEffect(.degrees(tilt.x), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .scaleEffect(stuck ? 1 : 1.4)
            .rotationEffect(.degrees(stuck ? 0 : -16))
            .offset(y: stuck ? 0 : -36)
            .opacity(stuck ? 1 : 0)
    }

    /// 反光：一條斜的亮帶，左右轉時從一邊掃到另一邊；用貼紙圖本身當遮罩，只亮在貼紙形狀上
    private var glare: some View {
        // 亮帶中心在貼紙寬度的哪裡（豆鍵原型 .glare 的 background-position 換算）：轉到底就掃出貼紙外
        let center = 1.4925 - 2 * (0.5 - tilt.y / StickerTilt.limit * 0.45)
        return LinearGradient(
            stops: [
                .init(color: .white.opacity(0), location: 0.4),
                .init(color: .white.opacity(0.5), location: 0.485),
                .init(color: .white.opacity(0.12), location: 0.51),
                .init(color: .white.opacity(0), location: 0.58),
            ],
            startPoint: UnitPoint(x: center - 1.36, y: -0.13),
            endPoint: UnitPoint(x: center + 1.36, y: 1.13)
        )
        .mask { StickerArt(id: item.id) }
        .opacity(date != nil ? 1 : 0.35)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 拖著轉：只有一個 DragGesture(minimumDistance: 0)，不疊點擊手勢（疊了拖要走約 45 點才成立）。
    /// 上下拖轉 X 軸、左右拖轉 Y 軸，各自最多 ±34 度；放開彈回原本的角度
    private var turn: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let start = dragStart ?? tilt
                if dragStart == nil {
                    dragStart = tilt
                }
                tilt = StickerTilt(
                    x: StickerTilt.clamp(start.x - Double(value.translation.height) * 0.3),
                    y: StickerTilt.clamp(start.y + Double(value.translation.width) * 0.3)
                )
            }
            .onEnded { _ in
                dragStart = nil
                withAnimation(AchievementMotion.settle) {
                    tilt = .rest
                }
            }
    }

    private func appear() {
        book.markSeen(item.id)
        guard !stuck else { return }
        if reduceMotion {
            stuck = true
            return
        }
        withAnimation(AchievementMotion.stick) {
            stuck = true
        }
        // 「啪」貼上去那一下震一次
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AchievementMotion.stickLands))
            Haptic.thunk()
        }
    }
}

/// 大貼紙的角度（度）。沒人碰時微微斜著放（照豆鍵原型）
private struct StickerTilt: Equatable {
    static let rest = StickerTilt(x: 6, y: -12)
    /// 最多轉幾度
    static let limit = 34.0

    var x: Double
    var y: Double

    static func clamp(_ degrees: Double) -> Double {
        min(limit, max(-limit, degrees))
    }
}
