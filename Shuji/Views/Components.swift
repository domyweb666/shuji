import SwiftUI

// 習慣史萊姆自己的小零件，全部用 Domy 代號組（Theme、Sp、Ty、Sz、Rd）。

/// 紙卡：紙色底、圓角 20，裡面放一列一列的東西（列自己有左右 16 的內距），列之間用 RowSep 分開。
/// 頁面上、彈出卡裡都是同一種紙。裡面不是列、要整塊留 16 內距的，用 CardBody 或 HomeKit 的 .paperCard()
struct Card<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        VStack(spacing: 0) { content }
            .frame(maxWidth: .infinity)
            .background(Theme.paper, in: shape)
            .clipShape(shape)
            // 卡裡的次要按鈕、籤、圓鈕改用凹色，才不會跟紙同色
            .environment(\.domyOnPaper, true)
    }
}

/// 卡片裡的內容區塊（不是一列，是一段文字或一組輸入）
struct CardBody<Content: View>: View {
    var spacing: CGFloat = Sp.s2
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s4)
    }
}

/// 列與列之間 1pt 分隔線（線色 Theme.line），左右各縮 16
struct RowSep: View {
    var body: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: Sz.hairline)
            .padding(.horizontal, Sp.s4)
    }
}

struct RowLabel: View {
    var text: String
    var value: String? = nil
    var mini: String? = nil

    var body: some View {
        HStack(spacing: Sp.s3) {
            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                Text(text)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                if let mini {
                    Text(mini)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if let value {
                Text(value)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg2)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s3)
        .frame(minHeight: Sz.row)
    }
}

/// 紙卡裡可以點的列：列高至少 52、右邊箭頭、按下去變凹色。tone 決定字色：一般、產品色動作、危險
struct RowButton: View {
    enum Tone { case normal, action, danger }

    var text: String
    var value: String? = nil
    var chevron: Bool = true
    var tone: Tone = .normal
    var disabled: Bool = false
    var action: () -> Void

    private var color: Color {
        // 停用的字用 fg2，讀得清楚（disabled 對紙只有 3.67:1）
        if disabled { return Theme.fg2 }
        switch tone {
        case .normal: return Theme.fg
        case .action: return Theme.strong
        case .danger: return Theme.danger
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Sp.s3) {
                Text(text)
                    .domyType(Ty.body)
                    .fontWeight(tone == .action ? .semibold : .regular)
                    .foregroundStyle(color)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let value {
                    Text(value)
                        .domyType(Ty.body)
                        .foregroundStyle(Theme.fg2)
                        .monospacedDigit()
                }
                if chevron {
                    // fg3（faint）在紙上當箭頭；牆上的字不要用它（對牆 4.03:1）
                    Image(systemName: "chevron.right")
                        .font(Ty.footnote.font.weight(.semibold))
                        .foregroundStyle(Theme.fg3)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyRowPressStyle())
        .disabled(disabled)
    }
}

struct SectionTitle: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.title3)
            .foregroundStyle(Theme.fg)
            .padding(.horizontal, Sp.s1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 卡片下面的說明（次字）
struct Foot: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.fg2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s4)
    }
}

/// 小標籤（例：旅行中）
struct Chip: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.caption)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.strong)
            .padding(.horizontal, Sp.s3)
            .padding(.vertical, Sp.s1 + Sp.s1 / 2)
            .background(Theme.soft, in: Capsule())
    }
}

/// 卡片裡的小標題，次字（例：「開關」「你說這是為了」）
struct Eyebrow: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.fg2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 「長好了嗎」前面那顆圈，過了就填色打勾
struct SignalDot: View {
    var ok: Bool

    var body: some View {
        ZStack {
            Circle().strokeBorder(ok ? Theme.accent : Theme.fg2, lineWidth: Sz.hairline * 1.5)
            if ok {
                Circle().fill(Theme.accent)
                Image(systemName: "checkmark")
                    .font(Ty.caption.font.weight(.bold))
                    .foregroundStyle(Theme.onAccent)
            }
        }
        .frame(width: Sp.s6, height: Sp.s6)
        .accessibilityLabel(ok ? "已通過" : "還沒")
    }
}

/// 提醒框：淡產品色底（首次設定的措辭提醒、AI 失敗訊息）
struct WarnBox<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .top, spacing: Sp.s2) {
            Image(systemName: "exclamationmark.circle")
                .font(Ty.subheadline.font.weight(.semibold))
                .foregroundStyle(Theme.strong)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Sp.s2) { content }
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Sp.s3)
        .padding(.horizontal, Sp.s4)
        .background(Theme.soft, in: RoundedRectangle(cornerRadius: Rd.md, style: .continuous))
    }
}

/// 開關句卡片：如果〔開關〕，我就〔最小一步〕。紙卡（2026-12-23 起不用梅紫淡底，梅紫只留給按鈕與選到的那一項）
struct SwitchCard: View {
    var trigger: String
    var floor: String
    var dim: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        VStack(alignment: .leading, spacing: Sp.s2) {
            (Text("如果") + Text(trigger).bold() + Text("，我就") + Text(floor).bold() + Text("。"))
                .font(.system(Ty.title2.textStyle))
                .lineSpacing(Ty.title2.lineSpacing)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Sp.s4)
        .background(Theme.paper, in: shape)
        .opacity(dim ? DomyTokens.Motion.pressedOpacity : 1)
        .accessibilityElement(children: .combine)
    }
}

/// 一排可換行的小籤。accent：產品色（AI 候選、排隊中），否則中性（牆上是紙、紙卡上是凹）
/// 籤看起來 34 高，可點補到 44；左右隔 8，上下兩列的籤看起來隔 12
struct ChipFlow: View {
    var items: [String]
    var accent: Bool = false
    var selected: String? = nil
    var pick: (String) -> Void
    @Environment(\.domyOnPaper) private var onPaper

    /// 每列可點範圍 44、籤 34，上下各多 5；列距再給 2，兩列的籤看起來就隔 12
    static let rowSpacing = Sp.s3 - (Sz.touch - Sz.pickerHeight)

    var body: some View {
        FlowLayout(spacing: Sp.s2, rowSpacing: ChipFlow.rowSpacing) {
            ForEach(items, id: \.self) { item in
                let on = item == selected
                Button { pick(item) } label: {
                    Text(item)
                        .domyType(Ty.subheadline)
                        .fontWeight(accent || on ? .semibold : .regular)
                        .foregroundStyle(on ? Theme.onAccent : (accent ? Theme.strong : Theme.fg))
                        .padding(.horizontal, Sp.s3)
                        .frame(minHeight: Sz.pickerHeight)
                        .background(on ? Theme.accent : (accent ? Theme.soft : (onPaper ? Theme.sunk : Theme.paper)), in: Capsule())
                        .frame(minHeight: Sz.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(DomyPressStyle())
                .accessibilityAddTraits(on ? [.isSelected] : [])
            }
        }
    }
}

struct FlowLayout: Layout {
    /// 同一列左右的間距
    var spacing: CGFloat = Sp.s2
    /// 列與列的間距；不給就跟 spacing 一樣
    var rowSpacing: CGFloat? = nil

    private var lineGap: CGFloat { rowSpacing ?? spacing }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineGap
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }
        return CGSize(width: maxWidth == .infinity ? usedWidth : maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + lineGap
                rowHeight = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// 竹籃、挖出來那頁、付費頁的地瓜。跟土裡那顆同一個 B（橫躺彎身、細根），整顆沒剝開
/// 位子是 寬 width、高 width × 0.9，地瓜照位子塞滿置中
struct PotatoView: View {
    var width: CGFloat = 44
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden = Theme.garden(scheme)
        PotatoArt(open: false, fill: garden.potatoSkin, rim: garden.potatoRoot,
                  mud: garden.soilDeep, written: false, scale: nil)
            .frame(width: width, height: width * 0.9)
            .accessibilityHidden(true)
    }
}

/// 竹籃裡地瓜的圓底小圖示
struct PotatoBadge: View {
    var body: some View {
        PotatoView(width: Sp.s8)
            .frame(width: Sz.touch, height: Sz.touch)
            .background(Theme.soft, in: Circle())
    }
}

/// 種到一半的：只有苗，還沒結地瓜
struct SproutBadge: View {
    var body: some View {
        Image(systemName: "leaf")
            .font(Ty.callout.font)
            .foregroundStyle(Theme.leafDynamic)
            .frame(width: Sz.touch, height: Sz.touch)
            .background(Theme.surfaceMuted, in: Circle())
            .accessibilityHidden(true)
    }
}

/// 提示條（03 第 1 項改法 1）：寬 300、高 44 的紙色膠囊。
/// 左邊圖示交代剛做了什麼，中間一句過去式，右邊最多一顆文字鈕（可點 44×44）。
/// 擺在哪由 RootView 管（底邊離分頁膠囊 8）；停多久、讀屏念不念由 Store 管。
struct ToastView: View {
    var text: String
    var icon: String? = nil
    var action: String? = nil
    var perform: () -> Void = {}
    /// 讀屏的「關掉」手勢（讀屏開著時提示條不會自己收）
    var close: () -> Void = {}

    var body: some View {
        HStack(spacing: Sp.s2) {
            if let icon {
                Image(systemName: icon)
                    .font(Ty.title3.font)
                    .foregroundStyle(Theme.strong)
                    .accessibilityHidden(true)
            }
            Text(text)
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action: perform) {
                    Text(action)
                        .domyType(Ty.callout)
                        .foregroundStyle(Theme.strong)
                        .lineLimit(1)
                        .padding(.horizontal, Sp.s3)
                        .frame(minWidth: Sz.touch, minHeight: Sz.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, Sp.s4)
        .padding(.trailing, action == nil ? Sp.s4 : Sp.s1)
        .frame(width: Sz.tabBarWidth)
        .frame(minHeight: Sz.touch)
        .background(Theme.paper, in: Capsule())
        .domyShadow(DomyTokens.Elevation.level2)
        // 沒有按鈕的不擋手指（底下可能是地瓜）
        .allowsHitTesting(action != nil)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { close() }
    }
}

/// 0 到 14 天＋「記不清楚」，一排可換行的圓鈕。沒有預設值，點了才算數（判斷題不預選）。
/// selection：nil 還沒選、-1 記不清楚、其他是天數
/// 寬度加總：一顆至少 44（兩位數約 44 到 46），左右隔 12。十五顆＝15×44＋14×12＝828，
/// 375 寬扣左右 20 剩 335，一列最多 6 顆（6×44＋5×12＝324），所以一定換行，排成 6／6／3＋記不清楚。
struct DayCountPicker: View {
    @Binding var selection: Int?
    var unsure: String
    @Environment(\.domyOnPaper) private var onPaper

    /// 每顆可點 44、圓鈕 36，上下各多 4；列距再給 4，兩列的圓鈕看起來就隔 12
    static let rowSpacing = Sp.s3 - (Sz.touch - Sz.buttonCompact)

    var body: some View {
        FlowLayout(spacing: Sp.s3, rowSpacing: DayCountPicker.rowSpacing) {
            ForEach(0...14, id: \.self) { n in
                pill("\(n)", on: selection == n) { selection = n }
                    .accessibilityLabel("\(n) 天")
            }
            pill(unsure, on: selection == -1) { selection = -1 }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private func pill(_ text: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.select()
            action()
        } label: {
            Text(text)
                .domyType(Ty.callout)
                .monospacedDigit()
                .foregroundStyle(on ? Theme.onAccent : Theme.fg)
                .padding(.horizontal, Sp.s3)
                .frame(minWidth: Sz.touch, minHeight: Sz.buttonCompact)
                .background(on ? Theme.accent : (onPaper ? Theme.sunk : Theme.paper), in: Capsule())
                .frame(minHeight: Sz.touch)
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}
