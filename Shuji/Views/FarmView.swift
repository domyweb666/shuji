import SwiftUI

/// 農場：畢業的史萊姆住在這裡（家譜最下面「去農場」推進來，docs/史萊姆-農場-規格.md）。
/// 一張大卡兩欄，每隻腳下一小塊地，地的顏色跟著習慣類型。可以問的那格整格能點
struct FarmView: View {
    @Environment(Store.self) private var store
    /// 正在問哪一隻
    @State private var asking: SlimeResident?

    var body: some View {
        let residents: [SlimeResident] = store.state.slimeResidents(today: store.today)
        DomyScreen {
            if residents.isEmpty {
                DomyEmptyState(title: "畢業的史萊姆會住在這裡")
            } else {
                field(residents)
            }
        }
        .navigationTitle("農場")
        .sheet(item: $asking) { resident in
            ResidentAskCard(resident: resident, onDone: { asking = nil })
        }
    }

    // MARK: 一片地

    private func field(_ residents: [SlimeResident]) -> some View {
        let rows: [[SlimeResident]] = FarmView.pairs(residents)
        // 一排跟一排是不同的兩塊，用最大一級；同一排兩格用中間一級
        return VStack(alignment: .leading, spacing: Sp.s6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: Sp.s3) {
                    ForEach(row) { resident in
                        FarmCell(resident: resident) { asking = resident }
                    }
                    // 落單的那格還是半張卡寬
                    if row.count < 2 {
                        Color.clear
                            .frame(maxWidth: .infinity)
                            .frame(height: Sz.hairline)
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s5)
        .frame(maxWidth: .infinity)
        .background(Theme.soft)
        .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
    }

    /// 兩隻一排
    static func pairs(_ list: [SlimeResident]) -> [[SlimeResident]] {
        var out: [[SlimeResident]] = []
        var i = 0
        while i < list.count {
            out.append(Array(list[i..<min(i + 2, list.count)]))
            i += 2
        }
        return out
    }
}

/// 格子裡的固定數字。兩欄每格約 150 寬（小手機 145），地 120 放得進去
private enum FarmSize {
    static let slime: CGFloat = 96 // domy-ignore: 插畫尺寸
    static let tallest: CGFloat = 84 // domy-ignore: 插畫尺寸
    static let groundWidth: CGFloat = 120 // domy-ignore: 插畫尺寸
    static let groundHeight: CGFloat = 30 // domy-ignore: 插畫尺寸
    /// 腳底踩在地的上半：離地的底邊多高
    static let foot: CGFloat = 18 // domy-ignore: 插畫位置
    static let dot: CGFloat = 10 // domy-ignore: 可以問的小圓點
}

/// 一隻一格：史萊姆站在地上，下面角色名、習慣名、住了多久
private struct FarmCell: View {
    var resident: SlimeResident
    var onAsk: () -> Void
    @Environment(\.colorScheme) private var scheme

    private var canAsk: Bool { resident.due && !resident.waiting }
    private var status: String { resident.waiting ? "等著重新種" : resident.stay }
    private var name: String { resident.slime.look.kind.name }

    /// 「仙草，早睡，住了 5 個月」
    private var spoken: String { "\(name)，\(resident.slime.title)，\(status)" }

    var body: some View {
        if canAsk {
            Button(action: onAsk) {
                content
                    .contentShape(Rectangle())
            }
            .buttonStyle(DomyPressStyle())
            .accessibilityLabel("\(spoken)，點兩下回答還在不在")
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
        }
    }

    private var content: some View {
        VStack(spacing: Sp.s3) {
            plot
            VStack(spacing: Sp.s1) {
                // 可以問的那隻，名字旁邊一顆小圓點（放格子角落會離牠太遠）
                HStack(spacing: Sp.s2) {
                    Text(name)
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.center)
                    if canAsk { dot }
                }
                Text(resident.slime.title)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(status)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, minHeight: Sz.touch)
    }

    /// 站著不動：一整片都在動會很吵，也耗電。等著重新種的在打盹
    private var plot: some View {
        let look: SlimeLook = resident.slime.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: FarmSize.slime, height: FarmSize.tallest)
        // 草帽高出位子，上面留給它；每格一樣高，下面的字才會對齊
        let height: CGFloat = FarmSize.slime * SlimeView.headroom + FarmSize.tallest + FarmSize.foot
        return ZStack(alignment: .bottom) {
            Ellipse()
                .fill(groundColor)
                .frame(width: FarmSize.groundWidth, height: FarmSize.groundHeight)
                .accessibilityHidden(true)
            SlimeView(look: look, width: width, asleep: resident.waiting, moving: false)
                .padding(.bottom, FarmSize.foot)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .bottom)
    }

    private var groundColor: Color {
        let farm: Theme.Farm = Theme.farm(scheme)
        switch resident.ground {
        case .meadow: return farm.meadow
        case .forest: return farm.forest
        case .moonHill: return farm.moonHill
        case .pond: return farm.pond
        case .garden: return farm.garden
        }
    }

    private var dot: some View {
        Circle()
            .fill(Theme.accent)
            .frame(width: FarmSize.dot, height: FarmSize.dot)
            .accessibilityHidden(true)
    }
}

// MARK: - 每月問一句

/// 問居民一句「最近還在嗎」。農場點格子、打開 app 自動跳的那張（WeekView 的 BasketAsk）都用這張
struct ResidentAskCard: View {
    var resident: SlimeResident
    var onDone: () -> Void
    @Environment(Store.self) private var store

    private static let slimeWidth: CGFloat = 140 // domy-ignore: 插畫尺寸，跟 AskCard 的地瓜一樣寬
    private static let slimeHeight: CGFloat = 124 // domy-ignore: 插畫尺寸

    var body: some View {
        let look: SlimeLook = resident.slime.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: ResidentAskCard.slimeWidth,
                                              height: ResidentAskCard.slimeHeight)
        SheetFrame {
            SlimeView(look: look, width: width)
                .frame(maxWidth: .infinity)
                // 草帽高出位子，不要頂到卡的上緣
                .padding(.top, width * SlimeView.headroom)
            Text("「\(resident.potato.floor)」\n最近還在嗎？")
                .domyType(Ty.title2)
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.bottom, Sp.s2)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: Sp.s2) {
                DomyButton("還在，跟平常一樣") { answer(true) }
                DomyButton("最近掉了，想重新種", variant: .secondary) { answer(false) }
            }
        }
    }

    private func answer(_ still: Bool) {
        store.answerBasket(resident.potato, still: still)
        onDone()
    }
}
