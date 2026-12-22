import SwiftUI

/// 苗圃：現在養的那一隻（docs/史萊姆-規格.md）。2026-12-22 第二批起今天頁點牠改成彈一張卡（SlimeCard.swift），
/// 這頁沒有入口了，先留著。
/// 主角是大卡裡的史萊姆，下面一張卡兩條進度，最下面去家譜。不寫分數和門檻。
struct NurseryView: View {
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme

    /// 大卡最矮多高、土多厚、史萊姆最寬最高
    private static let cardHeight: CGFloat = 300 // domy-ignore: 插畫尺寸，照畫板
    private static let soilHeight: CGFloat = 56 // domy-ignore: 插畫尺寸
    private static let slimeWidth: CGFloat = 190 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 160 // domy-ignore: 插畫尺寸

    private var slime: SlimeProfile? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)
    }

    var body: some View {
        let slime = self.slime
        DomyScreen {
            if let slime {
                stage(slime)
                growth(slime)
            } else {
                DomyEmptyState(title: "現在沒有在養的")
            }
            if slime != nil || !store.state.basket.isEmpty {
                DomyButton("看家譜", variant: .secondary) { store.route.append(.slimeFamily) }
            }
        }
        .navigationTitle("苗圃")
    }

    // MARK: 大卡

    private func stage(_ p: SlimeProfile) -> some View {
        let kind = p.look.kind
        let width: CGFloat = SlimeView.fitted(kind, width: NurseryView.slimeWidth, height: NurseryView.slimeHeight)
        // 捏一捏的支點在腳底，底貼著土不動
        let foot = UnitPoint(x: 0.5, y: CGFloat(SlimeShape.of(kind).bottom))
        return VStack(alignment: .leading, spacing: 0) {
            if p.second || !p.inherited.isEmpty {
                SlimeHeirTags(list: p.inherited, second: p.second, fill: Theme.surface)
            }
            // 小芽、旗子高出位子，不要碰到標籤
            Spacer(minLength: width * SlimeView.headroom + Sp.s2)
            SlimeView(look: p.look, width: width, asleep: doneToday,
                      moving: store.route.last == .nursery)
                // 捏一捏（跟今天頁那隻共用，SlimeArt.swift）
                .modifier(SlimeSqueeze(width: width, anchor: foot))
                .frame(maxWidth: .infinity)
                // 腳底站進土裡一點
                .padding(.bottom, NurseryView.soilHeight - Sp.s3)
        }
        .padding([.top, .horizontal], Sp.s4)
        .frame(maxWidth: .infinity, minHeight: NurseryView.cardHeight)
        .background(alignment: .bottom) { ground }
        .background(Theme.soft)
        .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
    }

    private var ground: some View {
        Rectangle()
            .fill(Theme.garden(scheme).soil) // domy-garden: 苗圃的土是插畫
            .frame(height: NurseryView.soilHeight)
            .accessibilityHidden(true)
    }

    /// 跟今天頁一樣，記好了就在打盹
    private var doneToday: Bool { store.state.log(on: store.today)?.t == .done }

    // MARK: 兩條進度

    private func growth(_ p: SlimeProfile) -> some View {
        Card {
            CardBody(spacing: Sp.s6) {
                VStack(alignment: .leading, spacing: Sp.s1) {
                    Text(p.look.kind.name)
                        .domyType(Ty.title2)
                        .foregroundStyle(Theme.fg)
                    Text(p.title)
                        .domyType(Ty.body)
                        .foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                // 兩條進度跟今天頁點牠的那張卡共用（SlimeCard.swift）
                SlimeGrowth(slime: p)
            }
        }
    }
}
