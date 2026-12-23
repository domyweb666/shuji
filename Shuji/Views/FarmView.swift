import SwiftUI

/// 大家（原本叫農場，2026-12-23 介面重新規劃）：養過的每一隻都坐在這面牆的木架上。
/// 由上到下，有東西才畫：在養的（一層兩隻）、畢業的（戴草帽，一層三隻，坐不下就往下加一層）、
/// 一張紙卡（明信片、之後想養的）、收起來的、以前養成的（後面這幾段在 FarmSections.swift）
struct FarmView: View {
    /// 當成左右滑的第 0 頁（2026-12-22 三頁重排）：自己畫大標「大家」和右上角的齒輪，不用系統導覽列。
    /// false 是推進第二層的舊畫法（Route.farm／Route.basket 留著當保險），標題交給導覽列
    var paged: Bool = false
    @Environment(Store.self) private var store
    /// 正在問哪一隻
    @State private var asking: SlimeResident?
    /// 正在看哪一隻畢業的（不能問的那些，開牠的卡）
    @State private var looking: SlimeResident?
    /// 「之後想養的」那張卡開著沒
    @State private var queueing: Bool = false

    /// 回來的小花最多畫幾朵（第三批）。核心不設上限，這裡管
    static let flowerSlots = 12
    /// 一層架子坐幾隻。寬度加總（375 寬的手機）：頁寬 335，架子左右各 8 剩 319。
    /// 在養的兩格、中間隔 8，一格 155，位子 104 放得下；畢業的三格、隔兩個 8，一格 101，位子 84 放得下
    static let raisingPerShelf = 2
    static let graduatesPerShelf = 3

    var body: some View {
        let today: DayKey = store.today
        let raising: [SlimeRaising] = store.state.slimeRaising(today: today)
        let residents: [SlimeResident] = store.state.slimeResidents(today: today)
        let shelved: [UnfinishedHabit] = store.state.unfinished
        // 沒住進來的舊紀錄也要看得到
        let older: [FarmOlder.Older] = store.state.basket.enumerated().compactMap { pair -> FarmOlder.Older? in
            store.state.isResident(pair.element, today: today) ? nil : FarmOlder.Older(index: pair.offset, potato: pair.element)
        }
        let nothing: Bool = raising.isEmpty && residents.isEmpty && older.isEmpty && shelved.isEmpty
            && store.state.queue.isEmpty
        let summary: String? = SlimeRule.farmSummary(raising: raising.count, graduated: residents.count)
        let flowers: Int = store.state.farmFlowers(today: today)
        let postcards: Int = store.state.postcards(today: today).count
        screen(sub: summary) {
            // 空的時候只放字，不放圖
            if nothing {
                DomyEmptyState(title: "你養的史萊姆都會在這裡")
            }
            if !raising.isEmpty {
                section("在養的") { raisingShelves(raising) }
            }
            if !residents.isEmpty {
                section("畢業的") { graduateShelves(residents, flowers: flowers) }
            }
            // 「之後想養的」那一列永遠在，全空的時候也能先寫下想養的
            links(postcards: postcards)
            if !shelved.isEmpty {
                FarmShelved(items: shelved)
            }
            if !older.isEmpty {
                FarmOlder(items: older)
            }
        }
        .sheet(item: $asking) { resident in
            ResidentAskCard(resident: resident, onDone: { asking = nil })
        }
        .sheet(item: $looking) { resident in
            PotatoSheet(potato: resident.potato, stay: resident.waiting ? "等著重新養" : resident.stay)
        }
        .sheet(isPresented: $queueing) {
            FarmQueueSheet()
        }
    }

    /// 外框。當成一頁：大標「大家」、副標「在養 N 隻・畢業 M 隻」、右上齒輪。
    /// 推進第二層：標題交給導覽列，副標放在內容最上面
    @ViewBuilder
    private func screen<Content: View>(sub: String?, @ViewBuilder content: () -> Content) -> some View {
        if paged {
            DomyScreen(title: "大家", sub: sub, trailing: { SettingsGearButton() }) {
                content()
            }
        } else {
            DomyScreen {
                if let sub {
                    Text(sub)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.sub)
                        .monospacedDigit()
                        .padding(.horizontal, Sp.s1)
                }
                content()
            }
            .navigationTitle("大家")
        }
    }

    /// 一段：小標題加下面那幾層架子
    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            ShelfTitle(title)
            content()
        }
    }

    // MARK: 在養的

    private func raisingShelves(_ list: [SlimeRaising]) -> some View {
        let rows: [[SlimeRaising]] = FarmView.chunks(list, by: FarmView.raisingPerShelf)
        let today: DayKey = store.today
        // 只有一隻就坐正中間；兩隻以上每格一樣寬，上下層才對得齊
        let alone: Bool = list.count == 1
        // 在養的不戴草帽，高出位子的只有頭上的配件（小芽、旗子、鉛筆，SlimeDraw.details 有地點那個特徵才畫）。
        // 這幾隻都沒有就不留那一截，小標到牠頭頂才不會空一大塊（畫板 Everyone 那一段高 100）
        let crowned: Bool = list.contains { item in
            item.slime.look.traits.contains(where: { $0.gene == .place })
        }
        let seat: CGFloat = FarmSize.seat(slot: FarmSize.raisingSlot, tallest: FarmSize.raisingTallest,
                                          crowned: crowned)
        return VStack(spacing: Sp.s3) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Shelf(seat: seat) {
                    ForEach(row) { item in
                        // 今天做了就在打盹，跟今天頁一樣
                        RaisingCell(item: item, asleep: store.state.didLog(item.id, on: today),
                                    crowned: crowned) { open(item.id) }
                    }
                    if !alone {
                        ForEach(row.count..<FarmView.raisingPerShelf, id: \.self) { _ in FarmGap() }
                    }
                }
            }
        }
    }

    /// 點在養的：換成看牠，回到今天頁
    private func open(_ id: String) {
        if id != store.state.habit?.id { store.switchHabit(to: id) }
        store.route = []
        store.page = 1
    }

    // MARK: 畢業的

    private func graduateShelves(_ residents: [SlimeResident], flowers: Int) -> some View {
        let rows: [[SlimeResident]] = FarmView.chunks(residents, by: FarmView.graduatesPerShelf)
        let alone: Bool = residents.count == 1
        let seat: CGFloat = FarmSize.seat(slot: FarmSize.graduateSlot, tallest: FarmSize.graduateTallest)
        return VStack(spacing: Sp.s3) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Shelf(seat: seat) {
                    ForEach(row) { resident in
                        FarmCell(resident: resident, onAsk: { asking = resident }, onLook: { looking = resident })
                    }
                    if !alone {
                        ForEach(row.count..<FarmView.graduatesPerShelf, id: \.self) { _ in FarmGap() }
                    }
                }
            }
            // 停了一陣子再回來記，每一次一朵。0 朵整排不畫
            if flowers > 0 {
                FarmFlowers(count: flowers)
            }
        }
    }

    // MARK: 下面那張紙卡

    /// 兩列：明信片（有才出現）、之後想養的
    private func links(postcards: Int) -> some View {
        let waiting: Int = store.state.queue.count
        return Card {
            if postcards > 0 {
                RowButton(text: "明信片", value: "\(postcards) 張") { store.route.append(.postcards) }
                RowSep()
            }
            RowButton(text: "之後想養的", value: waiting > 0 ? "\(waiting) 個" : nil) { queueing = true }
        }
    }

    /// 幾個一層（在養的、畢業的都用）
    static func chunks<T>(_ list: [T], by size: Int) -> [[T]] {
        let step: Int = max(1, size)
        var out: [[T]] = []
        var i = 0
        while i < list.count {
            out.append(Array(list[i..<min(i + step, list.count)]))
            i += step
        }
        return out
    }
}

/// 架子上面那行小字：「在養的」「畢業的」
private struct ShelfTitle: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.footnote)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.sub)
            .padding(.horizontal, Sp.s1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 一層架子：一排格子，木板墊在後面。每格自己把木板那一段空出來（ShelfSeat），木板下面是那一格的字
private struct Shelf<Content: View>: View {
    /// 木板上面那一段多高（牠坐的地方）
    var seat: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .top, spacing: Sp.s2) { content }
            .padding(.horizontal, Sp.s2)
            .background(alignment: .top) {
                WoodPlank().padding(.top, seat)
            }
    }
}

/// 這一層沒坐滿補的空位，每格才會一樣寬
private struct FarmGap: View {
    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Sz.hairline)
            .accessibilityHidden(true)
    }
}

/// 格子裡的固定數字
private enum FarmSize {
    /// 在養的：位子多寬、最高多高（照畫板 Everyone，寬 104）
    static let raisingSlot: CGFloat = 104 // domy-ignore: 插畫尺寸
    static let raisingTallest: CGFloat = 96 // domy-ignore: 插畫尺寸
    /// 畢業的：一層三隻，小一點（照畫板 Everyone，寬 84）
    static let graduateSlot: CGFloat = 84 // domy-ignore: 插畫尺寸
    static let graduateTallest: CGFloat = 78 // domy-ignore: 插畫尺寸
    /// 腳往木板裡坐下去多少，看起來才是坐在木板上
    static let sit: CGFloat = 3 // domy-ignore: 插畫位置
    static let dot: CGFloat = 10 // domy-ignore: 可以問的小圓點
    /// 小花多大、那一排多高、一個位子多寬（頁窄的時候照頁寬平分）
    static let flower: CGFloat = 18 // domy-ignore: 插畫尺寸
    static let flowerRow: CGFloat = 26 // domy-ignore: 插畫尺寸，花加上下錯開
    static let flowerStep: CGFloat = 26 // domy-ignore: 插畫位置
    /// 第幾朵放第幾個位子（0 是最左邊）：從中間往兩邊，多一朵原本的不會移位
    static let flowerOrder: [Int] = [5, 6, 3, 8, 1, 10, 4, 7, 2, 9, 0, 11] // domy-ignore: 插畫位置
    /// 每個位子高低錯開幾點、歪多少（弧度）。寫死的，不用亂數
    static let flowerRise: [CGFloat] = [2, -3, 1, -2, 3, -1, 2, -3, 0, 3, -2, 1] // domy-ignore: 插畫位置
    static let flowerTurn: [Double] = [0.2, -0.3, 0.5, 0.1, -0.4, 0.3, -0.1, 0.4, -0.5, 0.2, -0.2, 0.6] // domy-ignore: 插畫位置

    /// 木板上面那一段多高：草帽、配件高出位子的那一截也算進去。同一層每格一樣高，腳才會在同一條線上。
    /// crowned: false 是這幾層沒有人頭上有東西（在養的都還沒到成體），不留那一截
    static func seat(slot: CGFloat, tallest: CGFloat, crowned: Bool = true) -> CGFloat {
        (crowned ? slot * SlimeView.headroom : 0) + tallest
    }
}

/// 回來的小花：畢業的架子下面一排，位子固定。花只是擺著，不能點
private struct FarmFlowers: View {
    /// 實際幾朵，讀屏念這個；畫的時候最多 FarmView.flowerSlots
    var count: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden: Theme.Garden = Theme.garden(scheme)
        // 直接長在牆上：用深一階的小花瓣色，淺色的牆上才看得出來
        let petalColor: Color = garden.flowerPetalSmall
        let slots: Int = min(FarmView.flowerSlots, FarmSize.flowerOrder.count)
        let shown: Int = max(0, min(count, slots))
        let order: [Int] = FarmSize.flowerOrder
        let rise: [CGFloat] = FarmSize.flowerRise
        let turn: [Double] = FarmSize.flowerTurn
        let r: CGFloat = FarmSize.flower / 2
        let widest: CGFloat = FarmSize.flowerStep
        Canvas { ctx, size in
            let step: CGFloat = min(widest, size.width / CGFloat(slots))
            let left: CGFloat = (size.width - step * CGFloat(slots)) / 2
            for i in 0..<shown {
                let slot: Int = order[i]
                var g = ctx
                g.translateBy(x: left + step * (CGFloat(slot) + 0.5), y: size.height / 2 + rise[slot % rise.count])
                g.rotate(by: .radians(turn[slot % turn.count]))
                for k in 0..<5 {
                    var petal = g
                    petal.rotate(by: .radians(Double(k) * 2 * Double.pi / 5))
                    petal.fill(Path(ellipseIn: CGRect(x: -r * 0.4, y: -r, width: r * 0.8, height: r)),
                               with: .color(petalColor))
                }
                g.fill(Path(ellipseIn: CGRect(x: -r * 0.3, y: -r * 0.3, width: r * 0.6, height: r * 0.6)),
                       with: .color(garden.flowerCore))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: FarmSize.flowerRow)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("花 \(count) 朵")
        .accessibilityAddTraits(.isImage)
    }
}

/// 架子上的一格：牠坐在木板上，木板那一段空出來（木板由 Shelf 墊在後面），下面是字。
/// 在養的、畢業的格子共用；整格都是可點的範圍
private struct ShelfSeat<Words: View>: View {
    var look: SlimeLook
    /// 位子多寬、最高多高
    var slot: CGFloat
    var tallest: CGFloat
    var asleep: Bool
    /// 頭上要不要留草帽、配件那一截；要跟這一層 Shelf 的 seat 用同一個值，木板才對得上
    var crowned: Bool = true
    @ViewBuilder var words: Words

    var body: some View {
        let width: CGFloat = SlimeView.fitted(look.kind, width: slot, height: tallest)
        VStack(spacing: 0) {
            // 坐著不動：一整面牆都在動會很吵，也耗電
            SlimeView(look: look, width: width, asleep: asleep, moving: false)
                .offset(y: FarmSize.sit)
                .frame(maxWidth: .infinity)
                .frame(height: FarmSize.seat(slot: slot, tallest: tallest, crowned: crowned), alignment: .bottom)
            Color.clear
                .frame(height: HomeSize.plank)
                .accessibilityHidden(true)
            // 木板到字 8，兩行字之間 4
            VStack(spacing: Sp.s1) { words }
                .frame(maxWidth: .infinity)
                .padding(.top, Sp.s2)
        }
        .frame(maxWidth: .infinity, minHeight: Sz.touch)
        .contentShape(Rectangle())
    }
}

/// 在養的一格：牠現在的樣子（蛋就畫蛋），木板下兩行：名字、習慣名與第幾天。整格能點，點了回今天頁看牠
private struct RaisingCell: View {
    var item: SlimeRaising
    /// 今天做了
    var asleep: Bool
    /// 這幾層有沒有人頭上有配件（整段在養的用同一個值）
    var crowned: Bool = true
    var onOpen: () -> Void

    private var status: String { "第 \(item.day) 天" }

    /// 木板下第一行：牠的名字。蛋還沒有名字
    private var name: String {
        item.slime.look.stage == .egg ? "還沒孵" : item.slime.name
    }

    /// 「阿圓，少年，每天寫作，第 32 天」。念牠的名字，沒取過就是角色名
    private var spoken: String {
        "\(item.slime.name)，\(item.slime.look.stage.label)，\(item.slime.title)，\(status)"
    }

    var body: some View {
        Button(action: onOpen) {
            ShelfSeat(look: item.slime.look, slot: FarmSize.raisingSlot, tallest: FarmSize.raisingTallest,
                      asleep: asleep, crowned: crowned) {
                Text(name)
                    .domyType(Ty.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(item.slime.title)・\(status)")
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint("點兩下回今天頁看牠")
    }
}

/// 畢業的一格：戴草帽坐在木板上，木板下名字（沒取過就是角色名）、習慣名；等著重新養的多一行。
/// 整格能點：可以問的開每月問一句，其他的開牠的卡（住了多久寫在卡裡）
private struct FarmCell: View {
    var resident: SlimeResident
    var onAsk: () -> Void
    var onLook: () -> Void

    private var canAsk: Bool { resident.due && !resident.waiting }
    private var status: String { resident.waiting ? "等著重新養" : resident.stay }
    private var name: String { resident.slime.name }

    /// 「仙草，早睡，住了 5 個月」
    private var spoken: String { "\(name)，\(resident.slime.title)，\(status)" }
    private var hint: String { canAsk ? "點兩下回答還在不在" : "點兩下看牠的卡" }

    var body: some View {
        Button(action: canAsk ? onAsk : onLook) {
            // 等著重新養的在打盹
            ShelfSeat(look: resident.slime.look, slot: FarmSize.graduateSlot, tallest: FarmSize.graduateTallest,
                      asleep: resident.waiting) {
                // 可以問的那隻，名字旁邊一顆小圓點（放格子角落會離牠太遠）
                HStack(spacing: Sp.s1) {
                    Text(name)
                        .domyType(Ty.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.center)
                        // 取的名字最長 8 個字，一格排不下就換行
                        .fixedSize(horizontal: false, vertical: true)
                    if canAsk { dot }
                }
                Text(resident.slime.title)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if resident.waiting {
                    Text(status)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint(hint)
    }

    private var dot: some View {
        Circle()
            .fill(Theme.accent)
            .frame(width: FarmSize.dot, height: FarmSize.dot)
            .accessibilityHidden(true)
    }
}

// MARK: - 每月問一句

/// 問居民一句「最近還在嗎」。大家頁點格子、打開 app 自動跳的那張（WeekView 的 BasketAsk）都用這張
struct ResidentAskCard: View {
    var resident: SlimeResident
    var onDone: () -> Void
    @Environment(Store.self) private var store

    private static let slimeWidth: CGFloat = 140 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 124 // domy-ignore: 插畫尺寸

    var body: some View {
        let look: SlimeLook = resident.slime.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: ResidentAskCard.slimeWidth,
                                              height: ResidentAskCard.slimeHeight)
        // 現在算一次：格子帶進來的那份可能是改名字之前的
        let slime: SlimeProfile = store.state.slimeProfile(resident.id, today: store.today) ?? resident.slime
        SheetFrame {
            SlimeView(look: look, width: width)
                .frame(maxWidth: .infinity)
                // 草帽高出位子，不要頂到卡的上緣
                .padding(.top, width * SlimeView.headroom)
                // 讀屏念牠的名字，不念角色名
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(slime.name)，\(look.stage.label)")
                .accessibilityAddTraits(.isImage)
            // 取過名字的才多這一行；沒取過的卡跟原本一樣
            if slime.name != slime.kindName {
                Text(slime.name)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            Text("「\(resident.potato.floor)」\n最近還在嗎？")
                .domyType(Ty.title2)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.bottom, Sp.s2)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: Sp.s2) {
                DomyButton("還在，跟平常一樣") { answer(true) }
                DomyButton("最近掉了，想重新養", variant: .secondary) { answer(false) }
            }
        }
    }

    private func answer(_ still: Bool) {
        store.answerBasket(resident.potato, still: still)
        onDone()
    }
}
