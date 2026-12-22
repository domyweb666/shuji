import SwiftUI

/// 農場：所有習慣都在這裡看（2026-12-22 第二批，docs/史萊姆為主-第二批規格.md）。原本的「全部習慣」收進來了。
/// 由上到下四段，有東西才畫：在養的、畢業的、收起來的、之後想養的（後兩段在 FarmSections.swift）。
/// 在養的與畢業的各一張大卡，兩欄，每隻腳下一小塊地，地的顏色跟著習慣類型
struct FarmView: View {
    /// 當成左右滑的第 0 頁（2026-12-22 三頁重排）：自己畫大標「農場」和右上角的齒輪，不用系統導覽列。
    /// false 是推進第二層的舊畫法（Route.farm／Route.basket 留著當保險），標題交給導覽列
    var paged: Bool = false
    @Environment(Store.self) private var store
    /// 正在問哪一隻
    @State private var asking: SlimeResident?
    /// 正在看哪一隻畢業的（不能問的那些，開原本那張卡）
    @State private var looking: SlimeResident?

    /// 回來的小花最多畫幾朵（第三批）。核心不設上限，這裡管
    static let flowerSlots = 12

    var body: some View {
        let today: DayKey = store.today
        let raising: [SlimeRaising] = store.state.slimeRaising(today: today)
        let residents: [SlimeResident] = store.state.slimeResidents(today: today)
        let shelved: [UnfinishedHabit] = store.state.unfinished
        // 沒住進農場的舊紀錄也要看得到
        let older: [FarmOlder.Older] = store.state.basket.enumerated().compactMap { pair -> FarmOlder.Older? in
            store.state.isResident(pair.element, today: today) ? nil : FarmOlder.Older(index: pair.offset, potato: pair.element)
        }
        let nothing: Bool = raising.isEmpty && residents.isEmpty && older.isEmpty && shelved.isEmpty
            && store.state.queue.isEmpty
        let summary: String? = SlimeRule.farmSummary(raising: raising.count, graduated: residents.count)
        let flowers: Int = store.state.farmFlowers(today: today)
        DomyScreen {
            if paged { header }
            if nothing {
                DomyEmptyState(title: "你養的史萊姆都會在這裡")
            }
            if let summary {
                Text(summary)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                    .monospacedDigit()
                    .padding(.horizontal, Sp.s1)
            }
            // 出門帶回來的明信片：頭兩個月還沒有畢業的，這裡第二天就有東西看
            FarmPostcards()
            if !raising.isEmpty {
                section("在養的") { raisingCard(raising) }
            }
            if !residents.isEmpty {
                section("畢業的") { field(residents, flowers: flowers) }
            }
            if !older.isEmpty {
                FarmOlder(items: older)
            }
            if !shelved.isEmpty {
                FarmShelved(items: shelved)
            }
            // 加一個的小籤永遠在，四段全空的時候也能先寫下想養的
            FarmQueue()
        }
        .modifier(FarmNavTitle(on: !paged))
        .sheet(item: $asking) { resident in
            ResidentAskCard(resident: resident, onDone: { asking = nil })
        }
        .sheet(item: $looking) { resident in
            PotatoSheet(potato: resident.potato)
        }
    }

    /// 當成一頁時的標題列：大標「農場」，右邊進設定的齒輪。排法跟紀錄頁（FieldView.header）一樣
    private var header: some View {
        HStack(spacing: Sp.s3) {
            Text("農場")
                .domyType(Ty.largeTitle)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            SettingsGearButton()
        }
        // DomyScreen 沒有標題時頂端只留 8，這裡補到 pageTop
        .padding(.top, Theme.pageTop - Sp.s2)
    }

    /// 一段：小標題加下面那一塊
    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            SectionTitle(title)
            content()
        }
    }

    // MARK: 在養的

    private func raisingCard(_ list: [SlimeRaising]) -> some View {
        let rows: [[SlimeRaising]] = FarmView.chunks(list)
        let today: DayKey = store.today
        return VStack(alignment: .leading, spacing: Sp.s6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: Sp.s3) {
                    ForEach(row) { item in
                        // 今天餵過了就在打盹，跟今天頁一樣
                        RaisingCell(item: item, asleep: store.state.didLog(item.id, on: today)) { open(item.id) }
                    }
                    if row.count < 2 { FarmGap() }
                }
            }
        }
        .modifier(FarmCard())
    }

    /// 點在養的：換成看牠，回到今天頁
    private func open(_ id: String) {
        if id != store.state.habit?.id { store.switchHabit(to: id) }
        store.route = []
        store.page = 1
    }

    // MARK: 畢業的

    private func field(_ residents: [SlimeResident], flowers: Int) -> some View {
        let rows: [[SlimeResident]] = FarmView.pairs(residents)
        // 一排跟一排是不同的兩塊，用最大一級；同一排兩格用中間一級。最下面那排花也當一塊
        return VStack(alignment: .leading, spacing: Sp.s6) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: Sp.s3) {
                    ForEach(row) { resident in
                        FarmCell(resident: resident, onAsk: { asking = resident }, onLook: { looking = resident })
                    }
                    // 落單的那格還是半張卡寬
                    if row.count < 2 { FarmGap() }
                }
            }
            // 停了一陣子再回來記，每一次一朵。0 朵整排不畫
            if flowers > 0 {
                FarmFlowers(count: flowers)
            }
        }
        .modifier(FarmCard())
    }

    /// 兩隻一排
    static func pairs(_ list: [SlimeResident]) -> [[SlimeResident]] {
        FarmView.chunks(list)
    }

    /// 兩個一排（在養的、畢業的、收起來的都用）
    static func chunks<T>(_ list: [T]) -> [[T]] {
        var out: [[T]] = []
        var i = 0
        while i < list.count {
            out.append(Array(list[i..<min(i + 2, list.count)]))
            i += 2
        }
        return out
    }
}

/// 推進第二層才給導覽列標題；當成一頁時最外面的導覽列是藏起來的，不設
private struct FarmNavTitle: ViewModifier {
    var on: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if on {
            content.navigationTitle("農場")
        } else {
            content
        }
    }
}

/// 大卡的外框：淺色底、圓角。在養的和畢業的各一張
private struct FarmCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s5)
            .frame(maxWidth: .infinity)
            .background(Theme.soft)
            .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
    }
}

/// 落單那一排補的空位，讓那一格還是半張卡寬
private struct FarmGap: View {
    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Sz.hairline)
            .accessibilityHidden(true)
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
    /// 小花多大、那一排多高、一個位子多寬（卡窄的時候照卡寬平分）
    static let flower: CGFloat = 18 // domy-ignore: 插畫尺寸
    static let flowerRow: CGFloat = 26 // domy-ignore: 插畫尺寸，花加上下錯開
    static let flowerStep: CGFloat = 26 // domy-ignore: 插畫位置
    /// 第幾朵放第幾個位子（0 是最左邊）：從中間往兩邊，多一朵原本的不會移位
    static let flowerOrder: [Int] = [5, 6, 3, 8, 1, 10, 4, 7, 2, 9, 0, 11] // domy-ignore: 插畫位置
    /// 每個位子高低錯開幾點、歪多少（弧度）。寫死的，不用亂數
    static let flowerRise: [CGFloat] = [2, -3, 1, -2, 3, -1, 2, -3, 0, 3, -2, 1] // domy-ignore: 插畫位置
    static let flowerTurn: [Double] = [0.2, -0.3, 0.5, 0.1, -0.4, 0.3, -0.1, 0.4, -0.5, 0.2, -0.2, 0.6] // domy-ignore: 插畫位置
}

/// 回來的小花：大卡最下面一排，位子固定。花只是擺著，不能點
private struct FarmFlowers: View {
    /// 實際幾朵，讀屏念這個；畫的時候最多 FarmView.flowerSlots
    var count: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden: Theme.Garden = Theme.garden(scheme)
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
                               with: .color(garden.flowerPetal))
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

/// 一隻站在一小塊地上。在養的、畢業的格子共用，所以兩邊插畫一樣大
private struct FarmPlot: View {
    var look: SlimeLook
    var ground: SlimeGround
    var asleep: Bool
    @Environment(\.colorScheme) private var scheme

    /// 站著不動：一整片都在動會很吵，也耗電
    var body: some View {
        let width: CGFloat = SlimeView.fitted(look.kind, width: FarmSize.slime, height: FarmSize.tallest)
        // 草帽高出位子，上面留給它；每格一樣高，下面的字才會對齊
        let height: CGFloat = FarmSize.slime * SlimeView.headroom + FarmSize.tallest + FarmSize.foot
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(groundColor)
                .frame(width: FarmSize.groundWidth, height: FarmSize.groundHeight)
                .accessibilityHidden(true)
            SlimeView(look: look, width: width, asleep: asleep, moving: false)
                .padding(.bottom, FarmSize.foot)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height, alignment: .bottom)
    }

    private var groundColor: Color {
        let farm: Theme.Farm = Theme.farm(scheme)
        switch ground {
        case .meadow: return farm.meadow
        case .forest: return farm.forest
        case .moonHill: return farm.moonHill
        case .pond: return farm.pond
        case .garden: return farm.garden
        }
    }
}

/// 在養的一格：牠現在的樣子（蛋就畫蛋）、習慣名、第幾天。整格能點，點了回今天頁看牠
private struct RaisingCell: View {
    var item: SlimeRaising
    /// 今天餵過了
    var asleep: Bool
    var onOpen: () -> Void

    private var status: String { "第 \(item.day) 天" }

    /// 「阿圓，少年，每天寫作，第 32 天」。念牠的名字，沒取過就是角色名
    private var spoken: String {
        "\(item.slime.name)，\(item.slime.look.stage.label)，\(item.slime.title)，\(status)"
    }

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: Sp.s3) {
                FarmPlot(look: item.slime.look, ground: item.ground, asleep: asleep)
                VStack(spacing: Sp.s1) {
                    Text(item.slime.title)
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(status)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.fg2)
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, minHeight: Sz.touch)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint("點兩下回今天頁看牠")
    }
}

/// 畢業的一格：史萊姆站在地上，下面名字（沒取過就是角色名）、習慣名、住了多久。
/// 整格能點：可以問的開每月問一句，其他的開原本那張卡
private struct FarmCell: View {
    var resident: SlimeResident
    var onAsk: () -> Void
    var onLook: () -> Void

    private var canAsk: Bool { resident.due && !resident.waiting }
    private var status: String { resident.waiting ? "等著重新養" : resident.stay }
    private var name: String { resident.slime.name }

    /// 「仙草，早睡，住了 5 個月」
    private var spoken: String { "\(name)，\(resident.slime.title)，\(status)" }

    var body: some View {
        Button(action: canAsk ? onAsk : onLook) {
            content
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(canAsk ? "\(spoken)，點兩下回答還在不在" : spoken)
    }

    private var content: some View {
        VStack(spacing: Sp.s3) {
            // 等著重新種的在打盹
            FarmPlot(look: resident.slime.look, ground: resident.ground, asleep: resident.waiting)
            VStack(spacing: Sp.s1) {
                // 可以問的那隻，名字旁邊一顆小圓點（放格子角落會離牠太遠）
                HStack(spacing: Sp.s2) {
                    Text(name)
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.center)
                        // 取的名字最長 8 個字，半張卡寬排不下就換行
                        .fixedSize(horizontal: false, vertical: true)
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
                    .foregroundStyle(Theme.fg2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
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
                DomyButton("最近掉了，想重新養", variant: .secondary) { answer(false) }
            }
        }
    }

    private func answer(_ still: Bool) {
        store.answerBasket(resident.potato, still: still)
        onDone()
    }
}
