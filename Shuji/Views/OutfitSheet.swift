import SwiftUI
import UIKit

// 換裝（docs/完整版買斷-規格.md 第 4 項）：從牠的卡點「換裝」進來。
// 上面是牠，下面三排（帽子、頭上、臉上），每排第一格是「不戴」，點了上面馬上換給你看。
// 2026-12-27：穿戴分兩種（Core/WearRule.swift）。玩得到的 4 件拿到了就能穿、能存，還沒拿到的畫淡、下面寫怎麼拿；
// 2026-12-28：收掉 4 件偏可愛的，現在一共 8 件（Wardrobe.all），整格都收掉的那一排不畫（Wardrobe.slots）。
// 完整版的 4 件沒買照樣能試穿，按「就穿這樣」身上有沒買的才開付費頁，買成了直接套用。
// 目錄與規則在 Core/Wardrobe.swift，怎麼畫在 SlimeArt.swift。

/// 換裝頁的固定數字
private enum OutfitSize {
    /// 上面那隻：位子多寬、最高多高
    static let slimeWidth: CGFloat = 132 // domy-ignore: 插畫尺寸
    static let slimeHeight: CGFloat = 120 // domy-ignore: 插畫尺寸
    /// 一格的小圖多大。一排五欄平分卡寬（OutfitSheet.columns）。
    /// 寬度加總（375 寬的手機，卡內 335）：中間四個 8 是 32，剩 303 分五欄，一欄 60，放得下 56 的小圖
    static let thumb: CGFloat = 56 // domy-ignore: 插畫尺寸
    /// 小圖四周留的邊
    static let inset: CGFloat = 8 // domy-ignore: 插畫尺寸
    /// 小圖至少照幾個單位寬來裁：太小的東西（OK 繃）才不會放得比帽子還大
    static let leastSpan: Double = 30
}

struct OutfitSheet: View {
    var habitID: String
    var onDone: () -> Void
    @Environment(Store.self) private var store
    @Environment(\.colorScheme) private var scheme
    /// 正在試的那一套。一開始是牠現在存的
    @State private var draft: SlimeOutfit = SlimeOutfit()
    @State private var loaded: Bool = false
    @State private var paywall: Bool = false
    /// 點了還沒拿到的那一件：按鈕上面講一句怎麼拿
    @State private var hint: String? = nil
    private let purchases = Purchases.shared

    private var full: Bool { purchases.can(.outfit) }
    /// 玩到的那幾件（id）
    private var earned: Set<String> { store.state.earnedWear }
    /// 現在能穿、能存的那幾件
    private var owned: Set<String> { WearRule.owned(full: full, earned: earned) }

    /// 一排五格（不戴加四件），每欄一樣寬
    private static let columns: [GridItem] = Array(
        repeating: GridItem(.flexible(), spacing: Sp.s2, alignment: .top), count: 5)

    var body: some View {
        let slime: SlimeProfile? = store.state.slimeProfile(habitID, today: store.today)
        PaperSheetFrame(spacing: Sp.s5) {
            HStack(spacing: Sp.s3) {
                Text("換裝")
                    .domyType(Ty.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            if let slime {
                preview(slime)
            }
            ForEach(Wardrobe.slots) { slot in
                row(slot)
            }
            // 字和按鈕靠近一點（8）
            VStack(spacing: Sp.s2) {
                if let hint {
                    Text(hint)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
                DomyButton("就穿這樣", size: .large) { confirm() }
            }
        }
        .onAppear { load() }
        .sheet(isPresented: $paywall, onDismiss: { paywallClosed() }) {
            PaywallSheet(from: .outfit)
        }
    }

    /// 牠現在身上戴的那一套：存檔裡的，拿掉不認得的、現在不能穿的（沒買、退款後的完整版那幾件）
    private var saved: SlimeOutfit {
        let look: SlimeLook? = store.state.slimeProfile(habitID, today: store.today)?.look
        let known: SlimeOutfit = look?.outfit?.known ?? SlimeOutfit()
        return known.kept(owned)
    }

    /// 玩得到、但還沒拿到，也沒買完整版：現在戴不上
    private func locked(_ item: OutfitItem?) -> Bool {
        guard let item else { return false }
        return WearRule.isGift(item.id) && !owned.contains(item.id)
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        draft = saved
    }

    // MARK: 上面那隻

    private func preview(_ slime: SlimeProfile) -> some View {
        var look: SlimeLook = slime.look
        look.outfit = draft.isEmpty ? nil : draft
        let width: CGFloat = SlimeView.fitted(look.kind, width: OutfitSize.slimeWidth, height: OutfitSize.slimeHeight)
        let wearing: String = draft.spoken ?? "什麼都沒戴"
        return SlimeView(look: look, width: width, tryOn: true)
            // 帽子高出位子的那一截，戴不戴都留著，換來換去牠才不會上下跳
            .padding(.top, width * SlimeView.headroom)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(slime.name)，\(wearing)")
            .accessibilityAddTraits(.isImage)
    }

    // MARK: 三排

    private func row(_ slot: OutfitSlot) -> some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            Text(slot.title)
                .domyType(Ty.footnote)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.sub)
                .accessibilityAddTraits(.isHeader)
            // 五欄平分卡的寬度，不靠左擠（右邊不留空）；以後一排超過五件就往下多一列
            LazyVGrid(columns: OutfitSheet.columns, alignment: .center, spacing: Sp.s3) {
                cell(slot, nil)
                ForEach(Wardrobe.items(slot)) { item in
                    cell(slot, item)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 一格。item 是 nil 的那一格是「不戴」
    private func cell(_ slot: OutfitSlot, _ item: OutfitItem?) -> some View {
        let on: Bool = draft[slot] == item?.id
        let traits: AccessibilityTraits = on ? .isSelected : []
        let name: String = item?.name ?? "不戴"
        // 名字下面那一行：還沒拿到的寫怎麼拿，沒買的寫「完整版」
        let note: String? = item.flatMap { WearRule.note($0.id, full: full, earned: earned) }
        let faded: Bool = locked(item)
        let spoken: String = note.map { "\(slot.title)，\(name)，\($0)" } ?? "\(slot.title)，\(name)"
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        let border: Color = on ? Theme.accent : Color.clear
        return Button { pick(slot, item) } label: {
            VStack(spacing: Sp.s1) {
                ZStack {
                    shape.fill(Theme.sunk)
                    if let item {
                        OutfitThumb(item: item, side: OutfitSize.thumb - OutfitSize.inset * 2, light: scheme == .dark)
                            .opacity(faded ? 0.45 : 1) // domy-ignore: 還沒拿到的畫淡
                    } else {
                        Image(systemName: "nosign")
                            .font(Ty.title3.font)
                            .foregroundStyle(Theme.faint)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: OutfitSize.thumb, height: OutfitSize.thumb)
                .overlay { shape.strokeBorder(border, lineWidth: Sz.hairline * 3) }
                Text(name)
                    .domyType(Ty.caption)
                    .foregroundStyle(on ? Theme.ink : Theme.sub)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let note {
                    Text(note)
                        .domyType(Ty.caption)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityAddTraits(traits)
    }

    private func pick(_ slot: OutfitSlot, _ item: OutfitItem?) {
        guard draft[slot] != item?.id else { return }
        Haptic.select()
        // 還沒拿到的不戴，講一句怎麼拿
        if let item, locked(item) {
            let line: String? = WearRule.hint(item.id)
            hint = line
            if let line { UIAccessibility.post(notification: .announcement, argument: line) }
            return
        }
        hint = nil
        draft[slot] = item?.id
    }

    // MARK: 套用

    /// 身上每一件都能穿（買了完整版，或都是玩到的）：直接存。
    /// 有完整版的還沒買：跟現在戴的一樣就只是關掉，有換才開付費頁
    private func confirm() {
        if draft.kept(owned) == draft {
            store.setOutfit(habitID, to: draft)
            onDone()
        } else if draft == saved {
            onDone()
        } else {
            paywall = true
        }
    }

    /// 付費頁關掉：買成了就把剛剛試的那一套穿上
    private func paywallClosed() {
        guard full else { return }
        store.setOutfit(habitID, to: draft)
        onDone()
    }
}

/// 一件穿戴的小圖：從 80×80 的畫布裁出牠實際畫的那一塊，放進方框正中間
struct OutfitThumb: View {
    var item: OutfitItem
    var side: CGFloat
    /// 深色底上：有淺色版的用淺色版（深色鏡框、鬍子在深色格子裡看不見）
    var light: Bool = false

    var body: some View {
        let box: [Double] = item.box.count == 4 ? item.box : [-40, -40, 40, 40]
        let span: Double = max(box[2] - box[0], box[3] - box[1], OutfitSize.leastSpan)
        // 一個單位畫幾點
        let k: CGFloat = side / CGFloat(span)
        let cx: CGFloat = CGFloat((box[0] + box[2]) / 2)
        let cy: CGFloat = CGFloat((box[1] + box[3]) / 2)
        let whole: CGFloat = CGFloat(Wardrobe.canvas) * k
        let name: String = light ? (item.lightImage ?? item.image) : item.image
        return Image(name)
            .resizable()
            .interpolation(.high)
            .frame(width: whole, height: whole)
            .offset(x: -cx * k, y: -cy * k)
            .frame(width: side, height: side)
            .clipped()
            .accessibilityHidden(true)
    }
}
