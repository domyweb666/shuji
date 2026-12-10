import SwiftUI

/// 回來卡（03 第 3 項 A 版）：今天記好、烤好剝開播完才問，每次打開最多一張。
/// 只有昨天：先問有沒有做（〔沒做〕左、〔有做〕右）。兩天以上：那幾天是？
/// 收掉就當作不說，同一段不再問。卡照內容高，標題 title2 置中。
/// 說了理由、還沒想過不順的時候怎麼辦，就接著問要不要幫忙想（QC-0011）；
/// 按「幫我想」同一張卡換成不順的時候的內容，不疊卡。
/// 卡上不寫「你回來了」：記好的地瓜肉心上已經打勾了，不再多一句（2026-12-10 肉心的字改成打勾）。
struct BackSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// 打開那一刻的那一段。答完之後 pendingGap 就空了，所以要留著
    @State private var gap: PendingGap
    @State private var asking: Bool
    @State private var answered = false
    /// 剛選的理由，接著問下次怎麼辦
    @State private var reason: String? = nil
    @State private var thinking = false

    private static let potato: CGFloat = 108 // domy-ignore: 插畫尺寸

    init(gap: PendingGap) {
        _gap = State(initialValue: gap)
        _asking = State(initialValue: gap.onlyYesterday)
    }

    var body: some View {
        Group {
            if thinking {
                // 同一張卡換內容（ObstacleSheet 自己帶外框）
                ObstacleSheet(interruption: reason ?? "")
            } else {
                SheetFrame(fit: true) {
                    VStack(spacing: Sp.s6) {
                        if let reason {
                            nextTime(reason)
                        } else if asking {
                            question
                        } else {
                            reasons
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .onDisappear {
            if !answered { store.closeGap(gap, reason: "") }
        }
    }

    @ViewBuilder
    private var question: some View {
        title("昨天有做嗎？")
        HStack(spacing: Sp.s3) {
            DomyButton("沒做", variant: .secondary) {
                withAnimation(Feel.transition) { asking = false }
            }
            DomyButton("有做") {
                answered = true
                Haptic.select()
                store.backfill(day: gap.to)
                dismiss()
            }
        }
    }

    @ViewBuilder
    private var reasons: some View {
        TalkPotato(width: BackSheet.potato)
        SkipPicker(title: gap.onlyYesterday ? "昨天是？" : "那幾天是？", quiet: "不說") { picked in
            answered = true
            Haptic.select()
            store.closeGap(gap, reason: picked)
            if !picked.isEmpty, AIClient.shared.isAvailable, store.shouldOfferBackup {
                store.markBackupOffered()
                withAnimation(Feel.transition) { reason = picked }
            } else {
                dismiss()
            }
        }
    }

    @ViewBuilder
    private func nextTime(_ reason: String) -> some View {
        TalkPotato(width: BackSheet.potato)
        title("下次遇到「\(reason)」，怎麼辦？")
            .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: Sp.s3) {
            DomyButton("先不用", variant: .secondary) { dismiss() }
            DomyButton("幫我想") { withAnimation(Feel.transition) { thinking = true } }
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.title2)
            .foregroundStyle(Theme.fg)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 停了一陣子、今天接上之後：上次卡在哪
struct StuckSheet: View {
    enum Choice { case trigger, floor, tips, diagnose }

    var pick: (Choice) -> Void

    var body: some View {
        SheetFrame(fit: true) {
            SheetTitle("上次卡在哪？")
            Card {
                RowButton(text: "那個時機沒出現") { pick(.trigger) }
                RowSep()
                RowButton(text: "最小一步太大") { pick(.floor) }
                RowSep()
                RowButton(text: "旁邊有更近的東西搶走了") { pick(.tips) }
            }
            if AIClient.shared.isAvailable {
                DomyButton("回答三題，幫我找哪裡要改", variant: .plain, size: .compact, fullWidth: true) { pick(.diagnose) }
            }
        }
    }
}
