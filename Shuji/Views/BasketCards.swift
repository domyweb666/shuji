import SwiftUI

// 全部習慣頁（方向 B 地瓜收藏，多米 2026-12-13 選）的卡片、小籤和卡片上的小插畫。
// 插畫用 Garden 色（土、葉、地瓜皮），那幾行標 domy-garden；版面數字用 Domy 代號，照畫布的一次性數值標 domy-ignore。

/// 卡片的幾個固定數字（泛型 struct 不能放 static 常數，所以另外放這裡）
enum BasketCard {
    /// 上面插畫那塊的高
    static let artHeight: CGFloat = 104 // domy-ignore: 卡片插畫高，照畫布 Bas-B
    /// 一張卡最矮多高，同一列兩張再拉成一樣高
    static let minHeight: CGFloat = 176 // domy-ignore: 卡片最矮高度，插畫 104 加兩行字
    /// 長好那顆地瓜的寬
    static let potatoWidth: CGFloat = 100 // domy-ignore: 插畫尺寸
    /// 還在長、埋在土裡那顆的寬
    static let buriedWidth: CGFloat = 56 // domy-ignore: 插畫尺寸
    /// 還在長那張的土有多厚
    static let soilDeep: CGFloat = 42 // domy-ignore: 插畫尺寸，照畫布
    /// 空的時候那顆虛線地瓜
    static let outlineSize = CGSize(width: 80, height: 40) // domy-ignore: 插畫尺寸，照畫布
    /// 先停下來的、空的那張：虛線框
    static let dash = StrokeStyle(lineWidth: 1.5, dash: [6, 4])
}

// MARK: - 卡片

/// 一個習慣一張卡：上面一塊插畫，下面名字和一行狀態。dashed 是先停下來的（虛線框、沒有白底）
struct HabitCard<Art: View>: View {
    var name: String
    var status: String
    /// 還在長的那行用產品色加粗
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
                        .foregroundStyle(Theme.fg)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(status)
                        .domyType(Ty.footnote)
                        .fontWeight(accent ? .semibold : .regular)
                        .foregroundStyle(accent ? Theme.strong : Theme.fg2)
                        .monospacedDigit()
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, Sp.s4)
                .padding(.top, Sp.s3)
                .padding(.bottom, Sp.s4)
            }
            .frame(maxWidth: .infinity, minHeight: BasketCard.minHeight, maxHeight: .infinity, alignment: .topLeading)
            .background(dashed ? Color.clear : Theme.surface)
            .clipShape(shape)
            .overlay {
                if dashed { shape.strokeBorder(Theme.fg3, style: BasketCard.dash) }
            }
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("\(name)，\(status)")
    }
}

/// 一顆都還沒長好：虛線地瓜加一句大約哪天長好。不能點
struct EmptyPotatoCard: View {
    var text: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden = Theme.garden(scheme) // domy-garden: 空狀態的虛線地瓜是插畫
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        VStack(spacing: Sp.s3) {
            PotatoOutline()
                .stroke(garden.potatoSkin.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [5, 4])) // domy-garden: 虛線地瓜
                .frame(width: BasketCard.outlineSize.width, height: BasketCard.outlineSize.height)
                .accessibilityHidden(true)
            Text(text)
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Sp.s4)
        .frame(maxWidth: .infinity, minHeight: BasketCard.minHeight, maxHeight: .infinity)
        .overlay(shape.strokeBorder(Theme.fg3, style: BasketCard.dash))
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
                    .foregroundStyle(Theme.fg2)
                Text(text)
                    .foregroundStyle(Theme.fg)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .domyType(Ty.callout)
            .fontWeight(.regular)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s2)
            .frame(minHeight: Sz.touch)
            .background(Theme.surface, in: Capsule())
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
            .background(Theme.surface, in: Capsule())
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

// MARK: - 卡片插畫

/// 長好的：一顆地瓜躺在土上
struct DugPotatoArt: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden = Theme.garden(scheme) // domy-garden: 卡片插畫的土
        ZStack(alignment: .bottom) {
            Rectangle()
                .fill(garden.soil) // domy-garden: 卡片插畫的土
                .frame(height: Sp.s6)
            PotatoView(width: BasketCard.potatoWidth)
                .padding(.bottom, Sp.s2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// 還在長的：土裡埋一顆小地瓜，土上一條藤冒三片葉
struct GrowingPotatoArt: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden = Theme.garden(scheme) // domy-garden: 卡片插畫的土和葉
        let soil = garden.soil // domy-garden: 卡片插畫的土
        let vine = garden.vine // domy-garden: 卡片插畫的藤
        let leaf = garden.leaf // domy-garden: 卡片插畫的葉
        ZStack(alignment: .bottom) {
            Canvas { ctx, size in
                let w = size.width
                let top = size.height - BasketCard.soilDeep
                ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: size.height - top)), with: .color(soil))
                var line = Path()
                line.move(to: CGPoint(x: 0, y: top))
                line.addQuadCurve(to: CGPoint(x: w * 0.35, y: top - 1), control: CGPoint(x: w * 0.18, y: top - 6))
                line.addQuadCurve(to: CGPoint(x: w * 0.7, y: top - 1), control: CGPoint(x: w * 0.53, y: top + 4))
                line.addQuadCurve(to: CGPoint(x: w, y: top - 2), control: CGPoint(x: w * 0.85, y: top - 6))
                ctx.stroke(line, with: .color(vine), lineWidth: 2)
                for x: CGFloat in [0.18, 0.41, 0.65] {
                    ctx.fill(CardArt.leaf(at: CGPoint(x: w * x, y: top), scale: 0.7), with: .color(leaf))
                }
            }
            PotatoView(width: BasketCard.buriedWidth)
                .padding(.bottom, Sp.s2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}

/// 先停下來的：只有一株苗，還沒結地瓜
struct ShelvedSproutArt: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden = Theme.garden(scheme) // domy-garden: 卡片插畫的苗
        let soil = garden.soil // domy-garden: 卡片插畫的土
        let vine = garden.vine // domy-garden: 卡片插畫的莖
        let leaf = garden.leaf // domy-garden: 卡片插畫的葉
        Canvas { ctx, size in
            // 座標照畫布：苗的根在 (83, 82)，畫板 167×102
            let o = CGPoint(x: size.width / 2, y: size.height * 0.8)
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: o.x + x, y: o.y + y) }
            var stem = Path()
            stem.move(to: pt(0, 0))
            stem.addLine(to: pt(0, -26))
            ctx.stroke(stem, with: .color(vine), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            var left = Path()
            left.move(to: pt(0, -20))
            left.addCurve(to: pt(-20, -38), control1: pt(-13, -20), control2: pt(-20, -29))
            left.addCurve(to: pt(0, -20), control1: pt(-9, -38), control2: pt(0, -31))
            left.closeSubpath()
            var right = Path()
            right.move(to: pt(0, -25))
            right.addCurve(to: pt(20, -43), control1: pt(13, -25), control2: pt(20, -34))
            right.addCurve(to: pt(0, -25), control1: pt(9, -43), control2: pt(0, -36))
            right.closeSubpath()
            ctx.fill(left, with: .color(leaf))
            ctx.fill(right, with: .color(leaf))
            let mound = CGRect(x: o.x - 25, y: o.y - 2, width: 50, height: 6)
            ctx.fill(Path(roundedRect: mound, cornerRadius: 3), with: .color(soil)) // domy-ignore: 插畫的土堆，照畫布
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityHidden(true)
    }
}

/// 卡片插畫共用的形狀
enum CardArt {
    /// 一片葉（畫布的心形葉），葉柄在 p，往上長
    static func leaf(at p: CGPoint, scale s: CGFloat) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: p.x + x * s, y: p.y + y * s) }
        var path = Path()
        path.move(to: pt(0, 0))
        path.addCurve(to: pt(-7.7, -23.2), control1: pt(-12, -3.4), control2: pt(-17.2, -17.2))
        path.addCurve(to: pt(0, -20.6), control1: pt(-3.4, -25.8), control2: pt(-0.9, -24.1))
        path.addCurve(to: pt(7.7, -23.2), control1: pt(0.9, -24.1), control2: pt(3.4, -25.8))
        path.addCurve(to: pt(0, 0), control1: pt(17.2, -17.2), control2: pt(12, -3.4))
        path.closeSubpath()
        return path
    }
}

/// 地瓜身體的外形（跟 PotatoArt 同一條線），塞進給的框裡置中，空狀態畫虛線用
struct PotatoOutline: Shape {
    func path(in rect: CGRect) -> Path {
        let src = CGRect(x: 66, y: 154, width: 260, height: 116)
        let s = min(rect.width / src.width, rect.height / src.height)
        let ox = rect.midX - src.midX * s
        let oy = rect.midY - src.midY * s
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var p = Path()
        p.move(to: pt(66, 206))
        p.addCurve(to: pt(200, 168), control1: pt(88, 164), control2: pt(146, 154))
        p.addCurve(to: pt(326, 254), control1: pt(254, 182), control2: pt(300, 222))
        p.addCurve(to: pt(198, 262), control1: pt(296, 262), control2: pt(250, 270))
        p.addCurve(to: pt(66, 206), control1: pt(140, 256), control2: pt(88, 240))
        p.closeSubpath()
        return p
    }
}
