import SwiftUI

/// 回來卡（03 第 3 項 A 版）：今天記好、牠吃完那一段播完才問，每次打開最多一張。
/// 只有昨天：先問有沒有做（〔沒做〕左、〔有做〕右）。兩天以上：那幾天是？
/// 收掉就當作不說，同一段不再問。卡照內容高，標題 title2 置中。
/// 原本說了理由會接著問「下次怎麼辦」、交給 AI 想（QC-0011），2026-12-25 拿掉 AI 之後選完理由就收。
/// 卡上不寫「你回來了」：今天頁已經看得到記好了，不再多一句。
/// 問理由那一段，卡上畫現在養的那一隻（2026-12-23 介面重新規劃，原本是有臉的地瓜 TalkPotato）。
struct BackSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// 打開那一刻的那一段。答完之後 pendingGap 就空了，所以要留著
    @State private var gap: PendingGap
    @State private var asking: Bool
    @State private var answered = false

    /// 卡上那一隻最寬、最高多少
    private static let slimeWidth: CGFloat = 108 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 96 // domy-ignore: 插畫尺寸

    init(gap: PendingGap) {
        _gap = State(initialValue: gap)
        _asking = State(initialValue: gap.onlyYesterday)
    }

    var body: some View {
        Group {
            SheetFrame(fit: true) {
                VStack(spacing: Sp.s6) {
                    if asking {
                        question
                    } else {
                        reasons
                    }
                }
                .frame(maxWidth: .infinity)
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
        slime
        SkipPicker(title: gap.onlyYesterday ? "昨天是？" : "那幾天是？", quiet: "不說") { picked in
            answered = true
            Haptic.select()
            store.closeGap(gap, reason: picked)
            // 原本說了理由會接著問「下次怎麼辦」再交給 AI 想（2026-12-25 拿掉），現在選完就收
            dismiss()
        }
    }

    /// 現在看的這個習慣的那一隻（還沒做過就是蛋）。對不到就不畫
    private var look: SlimeLook? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)?.look
    }

    /// 純裝飾，讀屏不唸（原本的地瓜也不唸）
    @ViewBuilder
    private var slime: some View {
        if let look {
            let width: CGFloat = SlimeView.fitted(look.kind, width: BackSheet.slimeWidth, height: BackSheet.slimeHeight)
            SlimeView(look: look, width: width)
                // 頭上的配件高出位子，不要頂到卡的上緣
                .padding(.top, width * SlimeView.headroom)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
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
            DomyButton("回答三題，幫我找哪裡要改", variant: .plain, size: .compact, fullWidth: true) { pick(.diagnose) }
        }
    }
}
