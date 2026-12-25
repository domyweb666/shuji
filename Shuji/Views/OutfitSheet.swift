import SwiftUI

// 換裝（docs/完整版買斷-規格.md 第 4 項）：從牠的卡點「換裝」進來。
// 上面是牠，下面三排（帽子、頭上、臉上），每排第一格是「不戴」，點了上面馬上換給你看。
// 沒買完整版的人照樣能看、能試穿；按「就穿這樣」才開付費頁，買成了直接套用。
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
    private let purchases = Purchases.shared

    private var full: Bool { purchases.can(.outfit) }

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
                if !full { Chip("完整版") }
            }
            if let slime {
                preview(slime)
            }
            ForEach(OutfitSlot.allCases) { slot in
                row(slot)
            }
            DomyButton("就穿這樣", size: .large) { confirm() }
        }
        .onAppear { load() }
        .sheet(isPresented: $paywall, onDismiss: { paywallClosed() }) {
            PaywallSheet(from: .outfit)
        }
    }

    /// 牠現在存的那一套（不認得的 id 先拿掉）
    private var saved: SlimeOutfit {
        let look: SlimeLook? = store.state.slimeProfile(habitID, today: store.today)?.look
        return look?.outfit?.known ?? SlimeOutfit()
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
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        let border: Color = on ? Theme.accent : Color.clear
        return Button { pick(slot, item) } label: {
            VStack(spacing: Sp.s1) {
                ZStack {
                    shape.fill(Theme.sunk)
                    if let item {
                        OutfitThumb(item: item, side: OutfitSize.thumb - OutfitSize.inset * 2, light: scheme == .dark)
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
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("\(slot.title)，\(name)")
        .accessibilityAddTraits(traits)
    }

    private func pick(_ slot: OutfitSlot, _ item: OutfitItem?) {
        guard draft[slot] != item?.id else { return }
        Haptic.select()
        draft[slot] = item?.id
    }

    // MARK: 套用

    /// 買了的直接存。沒買的：跟現在存的一樣就只是關掉，有換才開付費頁
    private func confirm() {
        if full {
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
