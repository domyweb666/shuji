import SwiftUI

// 今天頁點牠彈出來的那張卡（docs/史萊姆為主-第二批規格.md 第 2 項），還有它跟苗圃共用的兩個元件：
// 繼承的小籤（SlimeHeirTags）、兩條進度（SlimeGrowth）。
// 2026-12-22 不無聊五樣：最上面換成名字、右邊「改名字」、兩條進度下面多一排「牠會的」（SlimeMoves）。

/// 點今天頁的史萊姆（或蛋）彈出來：繼承的小籤、名字、「芋圓・習慣名」、兩條進度、牠會的、看家譜。
/// 卡裡不畫牠，今天頁已經有了
struct SlimeCardSheet: View {
    var slime: SlimeProfile
    /// 按「看家譜」：外面先收卡，再推進家譜
    var onFamily: () -> Void
    @Environment(Store.self) private var store
    /// 取名字的卡疊在這張上面（跟 HabitFieldPicker 疊 ObstacleSheet 同一個做法）
    @State private var naming: Bool = false

    /// 改完名字這張卡要馬上換字：外面傳進來的那份可能還是舊的，自己再算一次
    private var live: SlimeProfile {
        store.state.slimeProfile(slime.id, today: store.today) ?? slime
    }

    var body: some View {
        let p: SlimeProfile = live
        let tagged: Bool = p.second || !p.inherited.isEmpty
        let hatched: Bool = p.look.stage != .egg
        SheetFrame {
            if tagged {
                SlimeHeirTags(list: p.inherited, second: p.second, fill: Theme.soft)
            }
            HStack(alignment: .top, spacing: Sp.s3) {
                VStack(alignment: .leading, spacing: Sp.s1) {
                    Text(p.name)
                        .domyType(Ty.title2)
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(SlimeCardSheet.subtitle(p))
                        .domyType(Ty.body)
                        .foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                // 蛋還沒孵出來，孵出來那一刻才問名字
                if hatched {
                    renameButton
                }
            }
            Card {
                CardBody(spacing: Sp.s6) {
                    SlimeGrowth(slime: p)
                }
            }
            if hatched {
                SlimeMoves(moves: p.moves, left: SlimeRule.nextMove(nodes: p.nodes)?.left)
            }
            DomyButton("看家譜", variant: .secondary) { onFamily() }
        }
        .sheet(isPresented: $naming) {
            SlimeNameSheet(habitID: p.id, renaming: true, onDone: { naming = false })
        }
    }

    /// 名字下面那行：取過名字是「芋圓・讀一頁書」；沒取過名字就是角色名，上面已經寫了，這行只寫習慣名
    static func subtitle(_ p: SlimeProfile) -> String {
        p.name == p.kindName ? p.title : "\(p.kindName)・\(p.title)"
    }

    /// 右上那顆「改名字」：卡內格子色的膠囊、產品色的字
    private var renameButton: some View {
        Button { naming = true } label: {
            Text("改名字")
                .domyType(Ty.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.strong)
                .lineLimit(1)
                .padding(.horizontal, Sp.s3)
                .frame(minHeight: Sz.touch)
                .background(Theme.sheetInner, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .fixedSize()
    }
}

/// 「牠會的」：已經會的動作一個一籤，最後一顆虛線的寫還差幾顆。七個都會了沒有虛線那顆
struct SlimeMoves: View {
    var moves: [SlimeMove]
    /// 下一個動作還差幾顆；七個都會了是 nil
    var left: Int?

    private var spoken: String {
        var parts: [String] = []
        if !moves.isEmpty { parts.append(moves.map(\.label).joined(separator: "、")) }
        if let left { parts.append("再 \(left) 顆學下一個") }
        return parts.joined(separator: "，")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            Text("牠會的")
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg2)
                .padding(.horizontal, Sp.s1)
            WrapChips(spacing: Sp.s2) {
                ForEach(moves, id: \.rawValue) { move in
                    tag(move.label, on: true)
                }
                if let left {
                    tag("再 \(left) 顆學下一個", on: false)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("牠會的")
        .accessibilityValue(spoken)
    }

    /// on：會了，淺色底；還沒會的是虛線框
    private func tag(_ text: String, on: Bool) -> some View {
        let dash: [CGFloat] = [4, 3] // domy-ignore: 虛線一段多長、空多少
        return Text(text)
            .domyType(Ty.subheadline)
            .foregroundStyle(on ? Theme.strong : Theme.fg2)
            .monospacedDigit()
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s3)
            .padding(.vertical, Sp.s2)
            .background(on ? Theme.soft : Color.clear, in: Capsule())
            .overlay {
                if !on {
                    Capsule().strokeBorder(Theme.inputBorder, style: StrokeStyle(lineWidth: Sz.hairline, dash: dash))
                }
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
            if second { tag("第二次孵") }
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
