import SwiftUI

// 木櫃上、長按排上面那一行成長條（2026-12-27 餵大牠第一段，算法在 Core/GrowRule.swift）。
// 左邊一條、右邊一行短字：「再 3 天　學會打滾」。按滿、地瓜餵進牠嘴裡那一刻條往前長一格；
// 今天剛好做到里程碑，那一整天條是滿的，字是「今天長大了」。
// 位置由 TodayStage 用 `RoomLayout.growRow` 擺；牠的卡上那一條（SlimeGrowth）讀同一份 GrowStatus。

/// 成長條：只是看，不能按。木櫃是深色的木頭，字和條固定用 cream（跟「放手中」「今天做了」同一個色）。
/// 用法：`SillGrowLine(status: GrowRule.status(nodes: 12, hat: 0, fedToday: false))`
struct SillGrowLine: View {
    var status: GrowStatus
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 條多粗、沒走到的那一段多淡
    private static let thick: CGFloat = 8 // domy-ignore: 進度條粗細
    private static let trackFade: Double = 0.28

    var body: some View {
        HStack(spacing: Sp.s3) {
            Capsule()
                .fill(Theme.cream.opacity(SillGrowLine.trackFade))
                .frame(height: SillGrowLine.thick)
                .overlay(alignment: .leading) { filled }
            Text(status.text)
                .domyType(Ty.footnote)
                .fontWeight(.semibold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(Theme.cream)
        }
        .frame(maxWidth: .infinity)
        .frame(height: RoomSize.growRow)
        // 這一行只有 22 高，字放太大會頂到長按鈕
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .animation(reduceMotion ? nil : Feel.open, value: status.part)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("長大")
        .accessibilityValue(status.spoken)
    }

    private var filled: some View {
        GeometryReader { geo in
            let p: CGFloat = CGFloat(min(1, max(0, status.part)))
            // 有一點點就至少是一個圓點
            Capsule()
                .fill(Theme.cream)
                .frame(width: p > 0 ? max(SillGrowLine.thick, geo.size.width * p) : 0)
        }
    }
}
