import SwiftUI

// 之後想養的小籤、會換行的小籤排法（WrapChips）。大家頁（FarmSections.swift）在用。
// 2026-12-23 介面重新規劃收尾：舊的「全部習慣」頁和它的習慣卡片、卡片插畫都拿掉了，檔名先沿用。

// MARK: - 之後想養的：一排會換行的小籤

/// 之後想養的一籤：「1　早上伸展」。點了問要不要拿掉
struct QueueChip: View {
    var number: Int
    var text: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
                Text("\(number)")
                    .monospacedDigit()
                    .foregroundStyle(Theme.sub)
                Text(text)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .domyType(Ty.callout)
            .fontWeight(.regular)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s2)
            .frame(minHeight: Sz.touch)
            .background(Theme.paper, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("第 \(number) 個，\(text)")
        .accessibilityHint("點兩下可以拿掉")
    }
}

/// 「＋ 加一個」那一籤
struct AddQueueChip: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Sp.s1) {
                Image(systemName: "plus")
                    .font(Ty.footnote.font.weight(.bold))
                    .accessibilityHidden(true)
                Text("加一個")
            }
            .domyType(Ty.callout)
            .foregroundStyle(Theme.strong)
            .padding(.horizontal, Sp.s4)
            .frame(minHeight: Sz.touch)
            .background(Theme.soft, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("加一個之後想養的")
    }
}

/// 小籤一排排下去，排不下就換行。跟 Components 的 FlowLayout、ChipFlow 不同：量的時候給整列的寬，
/// 很長的一籤會在籤裡換行，不會撐出畫面（頁面裡不能有左右滑的東西）
struct WrapChips: Layout {
    var spacing: CGFloat = Sp.s2

    private func rows(_ width: CGFloat, _ subviews: Subviews) -> [(items: [(Int, CGSize)], height: CGFloat)] {
        var out: [(items: [(Int, CGSize)], height: CGFloat)] = []
        var row: [(Int, CGSize)] = []
        var x: CGFloat = 0
        var h: CGFloat = 0
        for (i, s) in subviews.enumerated() {
            let size = s.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if !row.isEmpty && x + size.width > width {
                out.append((row, h))
                row = []
                x = 0
                h = 0
            }
            row.append((i, size))
            x += size.width + spacing
            h = max(h, size.height)
        }
        if !row.isEmpty { out.append((row, h)) }
        return out
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let all = rows(width, subviews)
        let height = all.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, all.count - 1))
        let used = all.map { r in r.items.reduce(0) { $0 + $1.1.width } + spacing * CGFloat(max(0, r.items.count - 1)) }.max() ?? 0
        return CGSize(width: width == .infinity ? used : width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for r in rows(bounds.width, subviews) {
            var x = bounds.minX
            for (i, size) in r.items {
                subviews[i].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: size.width, height: size.height))
                x += size.width + spacing
            }
            y += r.height + spacing
        }
    }
}
