import SwiftUI

// 今天頁點牠彈出來的那張卡「牠的卡」（2026-12-23 介面重新規劃：整張紙底，照畫板 SlimeCard），
// 還有它跟別處共用的幾個元件：紙底彈出卡的外框（PaperSheetFrame，取名字的卡也用）、
// 繼承的小籤（SlimeHeirTags）、兩條進度（SlimeGrowth）、「牠會的」（SlimeMoves）。
// 2026-12-27 餵大牠：「長大」那條、接下來幾個里程碑、「牠會的」最後那一籤都讀 Core/GrowRule.swift，
// 跟窗台木櫃上那條成長條（SillGrow.swift）是同一句、同一個數字。

/// 整張紙底的彈出卡外框（牠的卡、取名字）。排法跟 SheetFrame 一樣：照內容高、左右 20、內容離卡上緣 24、不顯示把手；
/// 只有卡底從牆換成紙。裡面的次要按鈕、籤、圓鈕會自己改用凹色（domyOnPaper），自己畫的格子用 Theme.sunk
struct PaperSheetFrame<Content: View>: View {
    /// 區塊之間隔多少
    var spacing: CGFloat
    var content: Content
    /// 量到內容之前先給一個差不多的高度
    @State private var fitHeight: CGFloat = 320 // domy-ignore: 量到之前的起始值

    init(spacing: CGFloat = Sp.s6, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing) { content }
                .padding(.horizontal, Sz.screenMargin)
                .padding(.top, Sp.s6)
                .padding(.bottom, Sp.s8)
                .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .background {
                    GeometryReader { geo in
                        Color.clear.onChange(of: geo.size.height, initial: true) { _, v in fitHeight = v }
                    }
                }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.domyInSheet, true)
        .environment(\.domyOnPaper, true)
        .presentationDetents([.height(fitHeight)])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(Rd.xxl)
        .presentationBackground(Theme.paper)
        .tint(Theme.accent)
    }
}

/// 牠的卡裡的固定數字
private enum SlimeCardSize {
    /// 最上面那隻：位子多寬、最高多高（照畫板 SlimeCard，寬 132）
    static let slimeWidth: CGFloat = 132 // domy-ignore: 插畫尺寸
    static let slimeHeight: CGFloat = 120 // domy-ignore: 插畫尺寸
    /// 去過的地方：最多放幾張、一張畫多寬。
    /// 寬度加總（375 寬的手機，卡內 335）：一張 88 加白邊 4×2 是 96，三張 288，中間兩個 12，左右各 4，一共 320
    static let thumbs: Int = 3
    static let thumb: CGFloat = 88 // domy-ignore: 插畫尺寸
    /// 明信片歪幾度
    static let tilt: Double = 1.5 // domy-ignore: 插畫位置
}

/// 紙卡裡每一段上面那行小字：「牠會的」「去過的地方」
private struct CardCaption: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.footnote)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.sub)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 點窗台上的史萊姆（或蛋）彈出來：牠自己、名字與改名字、「習慣名・做了 N 天」、繼承的小籤、兩條進度、牠會的、
/// 去過的地方（牠帶回來的明信片，最近三張）、看牠的家譜
struct SlimeCardSheet: View {
    var slime: SlimeProfile
    /// 按「看牠的家譜」：外面先收卡，再推進家譜
    var onFamily: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// 取名字的卡疊在這張上面（跟 HabitFieldPicker 疊 ObstacleSheet 同一個做法）
    @State private var naming: Bool = false

    /// 改完名字這張卡要馬上換字：外面傳進來的那份可能還是舊的，自己再算一次
    private var live: SlimeProfile {
        store.state.slimeProfile(slime.id, today: store.today) ?? slime
    }

    var body: some View {
        let p: SlimeProfile = live
        let tagged: Bool = p.second || !p.own.isEmpty || !p.inherited.isEmpty
        let hatched: Bool = p.look.stage != .egg
        // 在養的才寫做了幾天；畢業的沒有
        let day: Int? = store.state.slimeRaising(today: store.today).first(where: { $0.id == p.id })?.day
        let cards: [Postcard] = store.state.postcards(today: store.today)
        // 牠自己帶回來的，新的在前
        let mine: [Postcard] = Array(cards.filter { $0.habit == p.id }.suffix(SlimeCardSize.thumbs).reversed())
        PaperSheetFrame {
            top(p, hatched: hatched, day: day)
            if tagged {
                SlimeHeirTags(own: p.own, days: p.days, list: p.inherited, second: p.second, fill: Theme.soft)
            }
            SlimeGrowth(slime: p, status: store.state.growStatus(p.id, today: store.today))
            if hatched {
                SlimeMoves(moves: p.moves, next: SlimeRule.nextMove(nodes: p.nodes))
            }
            if !mine.isEmpty {
                places(mine, total: cards.count)
            }
            // 兩顆次要按鈕靠在一起（隔 12）。換穿戴搬到架子牆的帽架了（2026-12-25 房間三面牆）
            VStack(spacing: Sp.s3) {
                // 養滿 90 天才出現，自己決定出不出（SeasonAuditView.swift）
                SeasonAuditEntry(habitID: p.id)
                DomyButton("看牠的家譜", variant: .secondary) { onFamily() }
            }
        }
        .sheet(isPresented: $naming) {
            SlimeNameSheet(habitID: p.id, renaming: true, onDone: { naming = false })
        }
    }

    /// 名字下面那行：取過名字是「紫水晶・讀一頁書」；沒取過名字就是角色名，上面已經寫了，這行只寫習慣名
    static func subtitle(_ p: SlimeProfile) -> String {
        p.name == p.kindName ? p.title : "\(p.kindName)・\(p.title)"
    }

    /// 同一行後面再接「做了 N 天」（在養的才有；day 有值就是在養的）：跟窗台便條、架上那行小字同一個數字（做了幾天）。
    /// 2026-12-25 房間三面牆：原本寫「養了 N 天」（從開始養那天數到今天），主畫面現在只出現「做了 N 天」，這裡跟著改。
    /// 蛋一天都還沒做，寫「還沒做過」（SlimeRule.fedText）
    static func subtitle(_ p: SlimeProfile, day: Int?) -> String {
        guard day != nil else { return subtitle(p) }
        return "\(subtitle(p))・\(SlimeRule.fedText(nodes: p.nodes))"
    }

    // MARK: 最上面：牠、名字、習慣

    private func top(_ p: SlimeProfile, hatched: Bool, day: Int?) -> some View {
        let look: SlimeLook = p.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: SlimeCardSize.slimeWidth,
                                              height: SlimeCardSize.slimeHeight)
        // 成體以後頭上有草帽，地點的配件更早就有；戴著帽子或頭上的小東西（完整版的穿戴）也一樣。高出位子的那一截留給它
        let topped: Bool = look.stage >= .adult || look.traits.contains { $0.gene == .place }
            || look.topped(full: Purchases.shared.can(.outfit))
        let headroom: CGFloat = topped ? width * SlimeView.headroom : 0
        return VStack(spacing: Sp.s2) {
            SlimeView(look: look, width: width)
                .padding(.top, headroom)
                // 讀屏念牠的名字，不念角色名
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(p.name)，\(look.stage.label)")
                .accessibilityAddTraits(.isImage)
            VStack(spacing: Sp.s1) {
                HStack(spacing: Sp.s1) {
                    Text(p.name)
                        .domyType(Ty.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    // 蛋還沒孵出來，孵出來那一刻才問名字
                    if hatched {
                        renameButton
                    }
                }
                // 左邊補一顆按鈕的寬，名字才在正中間
                .padding(.leading, hatched ? Sz.touch + Sp.s1 : 0)
                Text(SlimeCardSheet.subtitle(p, day: day))
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// 名字右邊那支筆：改名字。可點 44
    private var renameButton: some View {
        Button { naming = true } label: {
            Image(systemName: "pencil")
                .font(Ty.headline.font)
                .foregroundStyle(Theme.strong)
                .frame(width: Sz.touch, height: Sz.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("改名字")
    }

    // MARK: 去過的地方

    /// 牠帶回來的明信片，最近三張；右邊進全部的明信片
    private func places(_ cards: [Postcard], total: Int) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            HStack(spacing: Sp.s3) {
                CardCaption("去過的地方")
                Spacer(minLength: 0)
                Button { openPostcards() } label: {
                    HStack(spacing: Sp.s1) {
                        Text("全部 \(total) 張")
                            .domyType(Ty.subheadline)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(Ty.footnote.font.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(Theme.strong)
                    .frame(minHeight: Sz.touch)
                    .contentShape(Rectangle())
                }
                .buttonStyle(DomyPressStyle())
                .accessibilityLabel("全部明信片，\(total) 張")
            }
            HStack(spacing: Sp.s3) {
                ForEach(cards) { card in
                    thumb(card)
                }
            }
            .padding(.horizontal, Sp.s1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 一張小明信片：白邊、歪一點。只是看，不能點
    private func thumb(_ card: Postcard) -> some View {
        let look: SlimeLook? = store.state.slimeProfile(card.habit, today: card.day)?.look
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        return PostcardArt(spot: card.spot, look: look, width: SlimeCardSize.thumb)
            .padding(Sp.s1)
            .background(Color.white, in: shape) // domy-ignore: 明信片的白邊，淺深同色
            .domyShadow(DomyTokens.Elevation.level1)
            .rotationEffect(.degrees(card.spot.tilt > 0 ? SlimeCardSize.tilt : -SlimeCardSize.tilt))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(card.spot.name)
            .accessibilityAddTraits(.isImage)
    }

    /// 先收卡，再推進全部的明信片（跟看家譜同一個做法）
    private func openPostcards() {
        dismiss()
        store.route = [.postcards]
    }
}

/// 「牠會的」：已經會的動作一個一籤，最後一籤（凹色、有鎖）寫再幾天學會哪一個（跟成長條同一句，GrowRule.line）。
/// 七個都會了沒有最後那一籤
struct SlimeMoves: View {
    var moves: [SlimeMove]
    /// 下一個動作是哪個、還差幾天（SlimeRule.nextMove）；七個都會了是 nil
    var next: (move: SlimeMove, left: Int)?

    /// 最後那一籤的字：「再 3 天　學會打滾」
    private var ahead: String? {
        guard let next else { return nil }
        return GrowRule.line(left: next.left, GrowEvent.move(next.move))
    }

    private var spoken: String {
        var parts: [String] = []
        if !moves.isEmpty { parts.append(moves.map(\.label).joined(separator: "、")) }
        if let next { parts.append("再 \(next.left) 天學會\(next.move.label)") }
        return parts.joined(separator: "，")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            CardCaption("牠會的")
            WrapChips(spacing: Sp.s2) {
                ForEach(moves, id: \.rawValue) { move in
                    tag(move.label, on: true)
                }
                if let ahead {
                    tag(ahead, on: false)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("牠會的")
        .accessibilityValue(spoken)
    }

    /// on：會了，淡梅紫底；還沒會的是凹色底、前面一個鎖
    private func tag(_ text: String, on: Bool) -> some View {
        HStack(spacing: Sp.s1) {
            if !on {
                Image(systemName: "lock.fill")
                    .font(Ty.caption.font)
                    .accessibilityHidden(true)
            }
            Text(text)
                .domyType(Ty.subheadline)
                .monospacedDigit()
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(on ? Theme.strong : Theme.sub)
        .padding(.horizontal, Sp.s3)
        .padding(.vertical, Sp.s2)
        .background(on ? Theme.soft : Theme.sunk, in: Capsule())
    }
}

/// 自己長出來的（怎麼來的），再來是繼承了什麼、誰給的。習慣名長了在籤裡換行。重新養回來的最前面多一籤「第二次孵」
struct SlimeHeirTags: View {
    /// 自己長出來的
    var own: [SlimeTrait]
    /// 養了幾天，畢業才有
    var days: Int?
    var list: [SlimeInherited]
    var second: Bool
    /// 小籤的底色：籤用 Theme.soft（淡梅紫只留給籤和選到的那一項）
    var fill: Color

    var body: some View {
        WrapChips(spacing: Sp.s2) {
            if second { tag("第二次孵") }
            ForEach(Array(own.enumerated()), id: \.offset) { _, trait in
                tag("\(trait.label)・\(trait.why(days: days))")
            }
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

/// 兩條進度：「長大」、「變自動」。牠的卡用。
/// 「長大」那條跟窗台木櫃上的成長條同一份（GrowStatus）：右邊寫「再 3 天　學會打滾」，下面列接下來三個里程碑是第幾天。
/// 畢業的那隻沒有下一步（status 是 nil），照舊寫做了幾天。「變自動」不寫分數
struct SlimeGrowth: View {
    var slime: SlimeProfile
    /// 在養的那隻現在的成長條（AppState.growStatus）；畢業的是 nil
    var status: GrowStatus? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s6) {
            grow
            GrowthBar(label: "變自動", value: SlimeGrowth.easeText(slime), part: slime.look.ease)
        }
    }

    @ViewBuilder
    private var grow: some View {
        if let status {
            let steps: [GrowStep] = GrowRule.upcoming(nodes: slime.nodes)
            VStack(alignment: .leading, spacing: Sp.s3) {
                GrowthBar(label: "長大", value: status.text, part: status.part, spoken: status.spoken)
                if !steps.isEmpty {
                    GrowSteps(steps: steps)
                }
            }
        } else {
            GrowthBar(label: "長大", value: SlimeRule.fedText(nodes: slime.nodes), part: SlimeGrowth.grown(slime))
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

/// 接下來幾個里程碑，一列一個：「第 15 天　學會打滾」。只是看
private struct GrowSteps: View {
    var steps: [GrowStep]

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            ForEach(steps) { step in
                Text(step.row)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(step.spoken)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 一條進度：左邊是什麼、右邊到哪了，下面一條（底是凹色，放在紙上）
struct GrowthBar: View {
    var label: String
    var value: String
    /// 0 到 1
    var part: Double
    /// 讀屏念的；沒給就念 value
    var spoken: String? = nil

    private static let thick: CGFloat = 10 // domy-ignore: 進度條粗細

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s3) {
                Text(label)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 0)
                Text(value)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
            .fixedSize(horizontal: false, vertical: true)
            Capsule()
                .fill(Theme.sunk)
                .frame(height: GrowthBar.thick)
                .overlay(alignment: .leading) { filled }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(spoken ?? value)
    }

    private var filled: some View {
        GeometryReader { geo in
            let p: CGFloat = CGFloat(min(1, max(0, part)))
            // 有一點點就至少是一個圓點
            Capsule()
                .fill(Theme.accent)
                .frame(width: p > 0 ? max(GrowthBar.thick, geo.size.width * p) : 0)
        }
    }
}
