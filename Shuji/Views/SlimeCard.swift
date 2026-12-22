import SwiftUI

// 今天頁點牠彈出來的那張卡（docs/史萊姆為主-第二批規格.md 第 2 項），還有它跟苗圃共用的兩個元件：
// 繼承的小籤（SlimeHeirTags）、兩條進度（SlimeGrowth）。

/// 點今天頁的史萊姆（或蛋）彈出來：繼承的小籤、角色名、習慣名、兩條進度、看家譜。
/// 卡裡不畫牠，今天頁已經有了
struct SlimeCardSheet: View {
    var slime: SlimeProfile
    /// 按「看家譜」：外面先收卡，再推進家譜
    var onFamily: () -> Void

    var body: some View {
        let tagged: Bool = slime.second || !slime.inherited.isEmpty
        SheetFrame {
            if tagged {
                SlimeHeirTags(list: slime.inherited, second: slime.second, fill: Theme.soft)
            }
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(slime.look.kind.name)
                    .domyType(Ty.title2)
                    .foregroundStyle(Theme.fg)
                Text(slime.title)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Card {
                CardBody(spacing: Sp.s6) {
                    SlimeGrowth(slime: slime)
                }
            }
            DomyButton("看家譜", variant: .secondary) { onFamily() }
        }
    }
}

/// 繼承了什麼、誰給的。習慣名長了在籤裡換行。重新種回來的最前面多一籤「二次發芽」
struct SlimeHeirTags: View {
    var list: [SlimeInherited]
    var second: Bool
    /// 小籤的底色：放在淺色大卡上用 Theme.surface，放在彈出卡上用 Theme.soft
    var fill: Color

    var body: some View {
        WrapChips(spacing: Sp.s2) {
            if second { tag("二次發芽") }
            ForEach(Array(list.enumerated()), id: \.offset) { _, item in
                tag("\(item.trait.label)・來自 \(item.from)")
            }
        }
    }

    private func tag(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.strong)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s3)
            .padding(.vertical, Sp.s2)
            .background(fill, in: RoundedRectangle(cornerRadius: Rd.lg, style: .continuous))
    }
}

/// 兩條進度：「長大」（吃了幾顆）、「變自動」。苗圃和點牠的那張卡共用。不寫分數和門檻
struct SlimeGrowth: View {
    var slime: SlimeProfile

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s6) {
            GrowthBar(label: "長大", value: SlimeRule.fedText(nodes: slime.nodes), part: SlimeGrowth.grown(slime))
            GrowthBar(label: "變自動", value: SlimeGrowth.easeText(slime), part: slime.look.ease)
        }
    }

    /// 離成體走了多少，長到成體就是滿的。對著同一個終點走，換體型時才不會往回掉
    static func grown(_ p: SlimeProfile) -> Double {
        min(1, Double(p.nodes) / Double(SlimeRule.adultNodes))
    }

    /// 白話，不寫分數
    static func easeText(_ p: SlimeProfile) -> String {
        if p.score == nil { return "還沒問過" }
        if p.look.ease >= 1 { return "幾乎自動了" }
        return p.look.ease < 0.5 ? "還要提醒自己" : "快要自動了"
    }
}

/// 一條進度：左邊是什麼、右邊到哪了，下面一條
struct GrowthBar: View {
    var label: String
    var value: String
    /// 0 到 1
    var part: Double

    private static let thick: CGFloat = 10 // domy-ignore: 進度條粗細

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s3) {
                Text(label)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                Spacer(minLength: 0)
                Text(value)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg2)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            .fixedSize(horizontal: false, vertical: true)
            Capsule()
                .fill(Theme.soft)
                .frame(height: GrowthBar.thick)
                .overlay(alignment: .leading) { filled }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    private var filled: some View {
        GeometryReader { geo in
            let p: CGFloat = CGFloat(min(1, max(0, part)))
            // 有一點點就至少是一顆圓點
            Capsule()
                .fill(Theme.accent)
                .frame(width: p > 0 ? max(GrowthBar.thick, geo.size.width * p) : 0)
        }
    }
}
