import SwiftUI

// 習慣卡片、之後想養的小籤、會換行的小籤排法（WrapChips）。
// 2026-12-23 介面重新規劃：卡片上原本畫的地瓜、土、藤、葉都拿掉，換成果凍滴（HomeKit 的 JellyDrop）。
// 大家頁（FarmSections.swift）現在只用這裡的小籤與 WrapChips；HabitCard 與三張卡片插畫只剩舊的 BasketView 在用。

/// 卡片的幾個固定數字（泛型 struct 不能放 static 常數，所以另外放這裡）
enum BasketCard {
    /// 上面插畫那塊的高
    static let artHeight: CGFloat = 104 // domy-ignore: 卡片插畫高，照畫布 Bas-B
    /// 一張卡最矮多高，同一列兩張再拉成一樣高
    static let minHeight: CGFloat = 176 // domy-ignore: 卡片最矮高度，插畫 104 加兩行字
    /// 養成了那一滴果凍的寬
    static let dropWidth: CGFloat = 64 // domy-ignore: 插畫尺寸
    /// 還在養、先停下來那一滴的寬
    static let smallDrop: CGFloat = 44 // domy-ignore: 插畫尺寸
    /// 空的時候那一滴虛線果凍
    static let outlineSize = CGSize(width: 48, height: 43) // domy-ignore: 插畫尺寸
    /// 先停下來的、空的那張：虛線框
    static let dash = StrokeStyle(lineWidth: 1.5, dash: [6, 4])
}

// MARK: - 卡片

/// 一個習慣一張卡：上面一塊插畫，下面名字和一行狀態。dashed 是先停下來的（虛線框、沒有白底）
struct HabitCard<Art: View>: View {
    var name: String
    var status: String
    /// 還在養的那行用產品色加粗
    var accent: Bool = false
    var dashed: Bool = false
    var action: () -> Void
    @ViewBuilder var art: Art

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Rd.xl, style: .continuous) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                art
                    .frame(maxWidth: .infinity)
                    .frame(height: BasketCard.artHeight)
                    .clipped()
                VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                    Text(name)
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(status)
                        .domyType(Ty.footnote)
                        .fontWeight(accent ? .semibold : .regular)
                        .foregroundStyle(accent ? Theme.strong : Theme.sub)
                        .monospacedDigit()
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Sp.s4)
                .padding(.top, Sp.s3)
                .padding(.bottom, Sp.s4)
            }
            .frame(maxWidth: .infinity, minHeight: BasketCard.minHeight, maxHeight: .infinity, alignment: .topLeading)
            .background(dashed ? Color.clear : Theme.paper)
            .clipShape(shape)
            .overlay {
                if dashed { shape.strokeBorder(Theme.faint, style: BasketCard.dash) }
            }
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("\(name)，\(status)")
    }
}

/// 一個都還沒養成：一滴虛線的果凍加一句大約哪天養成。不能點
struct EmptyPotatoCard: View {
    var text: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        VStack(spacing: Sp.s3) {
            JellyDropShape()
                .stroke(Theme.faint, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .frame(width: BasketCard.outlineSize.width, height: BasketCard.outlineSize.height)
                .accessibilityHidden(true)
            Text(text)
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.sub)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Sp.s4)
        .frame(maxWidth: .infinity, minHeight: BasketCard.minHeight, maxHeight: .infinity)
        .overlay(shape.strokeBorder(Theme.faint, style: BasketCard.dash))
        .accessibilityElement(children: .combine)
    }
}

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

// MARK: - 卡片插畫（果凍滴）

/// 養成了的：一滴實心的果凍。卡片不知道是哪一隻，用淡梅紫
struct DugPotatoArt: View {
    var body: some View {
        JellyDrop(color: Theme.soft, size: BasketCard.dropWidth)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 還在養的：小一點的一滴
struct GrowingPotatoArt: View {
    var body: some View {
        JellyDrop(color: Theme.soft, size: BasketCard.smallDrop)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// 先停下來的：只有外圈的一滴
struct ShelvedSproutArt: View {
    var body: some View {
        JellyDrop(color: Theme.faint, size: BasketCard.smallDrop, filled: false)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
