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

    var body: some View {
        SheetFrame(full: true, close: true) {
            SheetTitle("回答三題")
            SheetNote("每一題點一個最像的。三題都選了，下面會告訴你哪裡可以改。")
            ForEach(StuckCheck.questions) { q in
                question(q)
            }
            if StuckCheck.complete(picks) {
                result
                DomyButton("好") { dismiss() }
            }
        }
        .animation(Feel.change, value: picks)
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
