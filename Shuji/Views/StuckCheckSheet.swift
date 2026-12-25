import SwiftUI

// 卡住時的三問（2026-12-25 拿掉 AI）：三題各 4 個選項，選完每一題各給一句固定的建議。免費、不連網。
// 題目、選項、建議都在 Core/StuckCheck.swift。型別名沿用 DiagnoseSheet，今天頁照原本的地方開。

struct DiagnoseSheet: View {
    @Environment(\.dismiss) private var dismiss
    /// 每一題選了哪個選項（題號 → 選項的字）
    @State private var picks: [Int: String]

    /// picks：一打開就選好的（截圖測試用）；平常是空的
    init(picks: [Int: String] = [:]) {
        _picks = State(initialValue: picks)
    }

    // 不用 SheetFrame：標題列和右上的叉釘在捲動區上面（有牆的底色），卡片往上捲不會從叉底下穿過去；
    // 「好」釘在底部安全區上面，不壓到手勢條
    var body: some View {
        VStack(spacing: 0) {
            titleBar
            ScrollView {
                VStack(alignment: .leading, spacing: Sp.s4) {
                    SheetNote("每一題點一個最像的。三題都選了，下面會告訴你哪裡可以改。")
                    ForEach(StuckCheck.questions) { q in
                        question(q)
                    }
                    if StuckCheck.complete(picks) { result }
                }
                .padding(.horizontal, Sz.screenMargin)
                .padding(.top, Sp.s2)
                .padding(.bottom, Sp.s6)
                .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if StuckCheck.complete(picks) { doneBar }
        }
        .environment(\.domySheetHasClose, true)
        .fullSheet()
        .tint(Theme.accent)
        .animation(Feel.change, value: picks)
    }

    /// 釘在最上面：標題置中，右邊一顆叉。離卡上緣 16（跟 SheetFrame 的叉同一個位置）
    private var titleBar: some View {
        ZStack(alignment: .trailing) {
            SheetTitle("回答三題")
            RoundIconButton("xmark", label: "關掉") { dismiss() }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, Sp.s4)
        .padding(.bottom, Sp.s2)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity)
        .background(Theme.wall)
    }

    /// 釘在最下面：上面留 12，下面離安全區 20（跟週報最底下那顆「好」同一個高度）
    private var doneBar: some View {
        DomyButton("好") { dismiss() }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, Sp.s3)
            .padding(.bottom, Sp.s5)
            .frame(maxWidth: Theme.contentMaxWidth)
            .frame(maxWidth: .infinity)
            .background(Theme.wall)
    }

    /// 一題一張紙卡：題目加四個選項
    private func question(_ q: StuckCheck.Question) -> some View {
        Card {
            CardBody(spacing: Sp.s3) {
                Text(q.title)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ChipFlow(items: q.choices.map { $0.text }, selected: picks[q.id]) { picked in
                    Haptic.select()
                    picks[q.id] = picked
                }
            }
        }
    }

    /// 三題各一句，放在同一張紙卡，一句隔一條線
    private var result: some View {
        let lines: [StuckCheck.Advice] = StuckCheck.result(picks)
        return VStack(alignment: .leading, spacing: Sp.s2) {
            SectionTitle("可以這樣改")
            Card {
                ForEach(Array(lines.enumerated()), id: \.element.id) { i, line in
                    if i > 0 { RowSep() }
                    VStack(alignment: .leading, spacing: Sp.s1) {
                        Eyebrow(line.title)
                        Text(line.text)
                            .domyType(Ty.body)
                            .foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Sp.s4)
                    .padding(.vertical, Sp.s3)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        // 跟上面三題隔開一級
        .padding(.top, Sp.s2)
    }
}
