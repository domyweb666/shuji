import SwiftUI

/// 家譜：在養的加畢業的，照種下去的先後一隻一張卡，中間用線接起來（docs/史萊姆-規格.md）。
/// 有畢業的才出現「下一顆蛋帶著」，一排小籤選一個
struct SlimeFamilyView: View {
    @Environment(Store.self) private var store

    var body: some View {
        let family = store.state.slimeFamily(today: store.today)
        DomyScreen {
            if family.isEmpty {
                DomyEmptyState(title: "現在沒有在養的")
            } else {
                // 卡和線接在一起，中間不留縫
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(family) { p in
                        SlimeFamilyCard(slime: p)
                        if p.id != family.last?.id { SlimeFamilyLink() }
                    }
                }
            }
            nextEgg
            // 有畢業的坐在大家頁的架子上才有入口
            if !store.state.slimeResidents(today: store.today).isEmpty {
                // 大家是第 0 頁（2026-12-22 三頁重排）：收掉第二層、滑過去，不再多推一層
                DomyButton("去看大家", variant: .secondary) {
                    store.route = []
                    store.page = 0
                }
            }
        }
        .navigationTitle("家譜")
    }

    // MARK: 下一顆蛋帶著

    @ViewBuilder
    private var nextEgg: some View {
        let list = store.state.inheritable(today: store.today)
        if !list.isEmpty {
            let picked = pickedID(in: list)
            VStack(alignment: .leading, spacing: Sp.s2) {
                SectionTitle("下一顆蛋帶著")
                WrapChips(spacing: Sp.s2) {
                    ForEach(list) { item in
                        HeirloomChip(text: item.trait.label, from: item.from, on: item.id == picked) { choose(item, picked: picked) }
                    }
                }
            }
        }
    }

    /// 選中的是哪一籤。同一個標籤只留最近的那隻，選過的可能是舊的那隻：改照標籤同一種的亮
    private func pickedID(in list: [SlimeHeirloom]) -> String? {
        guard let ref = store.state.nextInherit(today: store.today) else { return nil }
        if let hit = list.first(where: { $0.ref == ref }) { return hit.id }
        let own = store.state.slimeProfile(ref.habit, today: store.today)?.own.first { $0.gene == ref.gene }
        return list.first { $0.trait == own }?.id
    }

    private func choose(_ item: SlimeHeirloom, picked: String?) {
        guard item.id != picked else { return }
        Haptic.select()
        withAnimation(Feel.change) { store.chooseNextGene(item.ref) }
    }
}

/// 卡片裡的固定數字
private enum SlimeFamilySize {
    static let slime: CGFloat = 64 // domy-ignore: 插畫尺寸
    static let tallest: CGFloat = 60 // domy-ignore: 插畫尺寸
    static let line: CGFloat = 3 // domy-ignore: 家譜的線粗
}

/// 兩張卡中間的線，對準史萊姆的正中間
private struct SlimeFamilyLink: View {
    var body: some View {
        // 線直接畫在牆上：線色（Theme.line）在淺色牆上幾乎看不到，用更淡的字那一階
        Rectangle()
            .fill(Theme.faint)
            .frame(width: SlimeFamilySize.line, height: Sp.s6)
            .padding(.leading, Sp.s4 + (SlimeFamilySize.slime - SlimeFamilySize.line) / 2)
            .accessibilityHidden(true)
    }
}

/// 一隻一張卡：「第 2 代・芋圓」（取過名字就寫名字）、習慣名、基因小籤。正在養的用產品色描邊
private struct SlimeFamilyCard: View {
    var slime: SlimeProfile
    @Environment(\.dynamicTypeSize) private var typeSize

    private var growing: Bool { slime.look.stage != .graduate }
    private var heading: String { "第 \(slime.generation) 代・\(slime.name)" }

    private var spoken: String {
        var parts = [heading, slime.title, slime.look.stage.label]
        if slime.second { parts.append("第二次孵") }
        parts += slime.look.traits.map(\.label)
        return parts.joined(separator: "，")
    }

    /// 字放很大的時候圖和字上下排，字才有整張卡的寬
    private var layout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Sp.s3))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Sp.s4))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        layout {
            picture
            words
        }
        .padding(Sp.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: shape)
        .environment(\.domyOnPaper, true)
        .overlay {
            if growing { shape.strokeBorder(Theme.accent, lineWidth: Sz.hairline * 2) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    /// 站著不動：一整排都在動會很吵，也耗電
    private var picture: some View {
        let width = SlimeView.fitted(slime.look.kind, width: SlimeFamilySize.slime, height: SlimeFamilySize.tallest)
        return SlimeView(look: slime.look, width: width, moving: false)
            .frame(width: SlimeFamilySize.slime)
            // 草帽、小芽高出位子
            .padding(.top, Sp.s4)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(heading)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text(slime.title)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if slime.second {
                // 重新種回來的：「二次發芽」排最前面。整張卡讀屏一次念完，這排不另外念
                WrapChips(spacing: Sp.s2) {
                    Chip("第二次孵")
                    ForEach(Array(slime.look.traits.enumerated()), id: \.offset) { _, trait in
                        Chip(trait.label)
                    }
                }
            } else if !slime.look.traits.isEmpty {
                SlimeTraitChips(traits: slime.look.traits, spoken: "")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 可以繼承的一籤，單選
private struct HeirloomChip: View {
    var text: String
    var from: String
    var on: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .domyType(Ty.callout)
                .fontWeight(on ? .semibold : .regular)
                .foregroundStyle(on ? Theme.onAccent : Theme.ink)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Sp.s4)
                .padding(.vertical, Sp.s2)
                .frame(minHeight: Sz.touch)
                // 籤直接放在牆上，沒選到的用紙
                .background(on ? Theme.accent : Theme.paper, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("\(text)，來自 \(from)")
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}
