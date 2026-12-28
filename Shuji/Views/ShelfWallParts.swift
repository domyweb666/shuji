import SwiftUI
import UIKit

// 架子牆自己的零件（docs/房間三面牆-規格.md 第二節「架子牆」，B 包）。
// 牆本身在 FarmView.swift；這裡有：木架上要排什麼（ShelfWallData／ShelfWallItem）、一層一層的木架（ShelfWallRows）、
// 架上的每一格（ShelfRaisingCell、ShelfResidentCell、ShelfThingsButton）、紙箱點開的卡（BoxSheet）、
// 帽架點開的那面牆（OutfitWall）。軟木板、木板、帽架、紙箱的外觀是地基的（RoomShelfKit.swift）。

/// 架子牆自己的尺寸
enum ShelfWallSize {
    /// 軟木板到帽架
    static let rackGap: CGFloat = Sp.s6
    /// 牆放不下、軟木板改一列的時候
    static let rackGapTight: CGFloat = Sp.s4
    /// 帽架到木架、木架的兩層之間
    static let shelfGap: CGFloat = Sp.s2
    /// 牆上那一排帽架掛幾件
    static let hooks: Int = 4
    /// 架上的蛋畫多寬（位子是 RoomRule.seatEgg）
    static let egg: CGFloat = 56 // domy-ignore: 插畫尺寸
    /// 沒有史萊姆的那一層，木板上面留多高（放得下最高的擺飾）
    static let emptySeat: CGFloat = 60 // domy-ignore: 插畫尺寸
    /// 架上的擺飾縮到放得進這麼大的方框（位子是 RoomRule.seatThing）
    static let thing: CGFloat = 52 // domy-ignore: 插畫尺寸
    /// 「擺東西」那個虛線空位
    static let spot: CGFloat = 52 // domy-ignore: 插畫尺寸
    /// 紙箱露在地板線上面的那一截，再留一點空：牆上的東西排到這裡為止
    static var boxClear: CGFloat { RoomSize.box.height - RoomSize.boxSink + Sp.s1 }
    /// 紙箱佔掉左邊多寬（從內容的左緣算）
    static var boxWidth: CGFloat { max(0, RoomSize.boxLeft - Sz.screenMargin) + RoomSize.box.width }

    /// 帽架那面牆：牠站的木板多寬、牠多大、最下面的地板多高
    static let wallPlank: CGFloat = 241 // domy-ignore: 插畫尺寸
    static let wallSlime: CGFloat = 150 // domy-ignore: 插畫尺寸
    static let wallSlimeTall: CGFloat = 136 // domy-ignore: 插畫尺寸
    static let wallFloor: CGFloat = 80 // domy-ignore: 插畫尺寸
}

// MARK: 矮櫃

/// 架子牆地板上的矮櫃（2026-12-27 排法 A：窗台的木櫃縮成一條，抽屜與貼紙搬到這裡）。
/// 一塊木頭（跟木櫃、地板同一張圖），左邊抽屜面板（寫著「設定」，推進整頁設定 Route.settings，2026-12-28）、右邊一扇貼紙小櫃門（看全部成就）。
/// 高 60（兩片各 52，上下各 4），底貼地板線。寬 212；位子不夠（iPhone SE）貼紙從 3 張改成 2 張，寬 176。
/// 兩顆按鈕都高 52，讀屏名字「設定」「成就貼紙」（CabinetDrawer、StickerDoor 自帶）
struct ShelfLowCabinet: View {
    @Environment(Store.self) private var store

    var body: some View {
        let unlocked: [String: Date] = store.achievements.unlocked
        ViewThatFits(in: .horizontal) {
            cabinet(slots: RoomRule.shelfDoorSlots, unlocked: unlocked)
            cabinet(slots: RoomRule.shelfDoorSlotsTight, unlocked: unlocked)
        }
    }

    private func cabinet(slots: Int, unlocked: [String: Date]) -> some View {
        let ids: [String] = RoomRule.doorStickers(unlocked: unlocked, limit: slots)
        let shape = UnevenRoundedRectangle(topLeadingRadius: Rd.sm, topTrailingRadius: Rd.sm, style: .continuous)
        return HStack(spacing: Sp.s2) {
            CabinetDrawer { openSettings() }
                .frame(width: RoomSize.lowDrawer)
            StickerDoor(ids: ids, slots: slots) { store.route = [.achievements] }
        }
        .padding(Sp.s1)
        .background {
            Image("Home-Front")
                .resizable()
                .scaledToFill()
                .accessibilityHidden(true)
        }
        .clipShape(shape)
        .fixedSize()
    }

    private func openSettings() {
        Haptic.select()
        store.route = [.settings]
    }
}

/// 木架上的一樣東西
enum ShelfWallItem: Identifiable {
    /// 在養的（不含窗台那隻）；蛋也是這個
    case raising(SlimeRaising)
    /// 畢業的
    case resident(SlimeResident)
    /// 完整版自己擺上去的（擺飾，或擺進格子的紀念品）
    case thing(FarmThing)
    /// 帶回來的紀念品；fresh 是今天才出現的
    case keepsake(Keepsake, fresh: Bool)
    /// 完整版、架上還沒擺東西：一個虛線空位「擺東西」
    case spot

    var id: String {
        switch self {
        case .raising(let item): return "raising-" + item.id
        case .resident(let item): return "resident-" + item.id
        case .thing(let item): return "thing-" + item.id
        case .keepsake(let item, _): return "keepsake-" + item.rawValue
        case .spot: return "spot"
        }
    }

    /// 位子多寬（RoomRule 的四種）
    var width: CGFloat {
        switch self {
        case .raising(let item):
            return item.slime.look.stage == .egg ? RoomRule.seatEgg : RoomRule.seatRaising
        case .resident:
            return RoomRule.seatGraduate
        case .thing, .keepsake, .spot:
            return RoomRule.seatThing
        }
    }

    /// 是不是小東西（擺飾、紀念品、空位）：同一層的小東西合成一個點擊區
    var small: Bool {
        switch self {
        case .raising, .resident: return false
        case .thing, .keepsake, .spot: return true
        }
    }

    /// 讀屏念的名字；空位沒有
    var spoken: String? {
        switch self {
        case .raising(let item): return item.slime.name
        case .resident(let item): return item.slime.name
        case .thing(let item): return item.name
        case .keepsake(let item, let fresh): return fresh ? item.name + "，新的" : item.name
        case .spot: return nil
        }
    }
}

/// 架子牆要畫的東西，從存檔算一次
struct ShelfWallData {
    /// 全部在養的、畢業的（照自己排的順序）。佈置畫面要整份
    var raising: [SlimeRaising] = []
    var residents: [SlimeResident] = []
    /// 完整版能擺的紀念品（沒買是空的）
    var owned: [Keepsake] = []
    /// 上層組：在養的（不含窗台那隻）與蛋，後面接擺好的擺飾
    var upper: [ShelfWallItem] = []
    /// 下層組：畢業的，後面接紀念品
    var lower: [ShelfWallItem] = []
    /// 兩組木板上面那一段各多高
    var upperSeat: CGFloat = ShelfWallSize.emptySeat
    var lowerSeat: CGFloat = ShelfWallSize.emptySeat
    /// 回來的小花幾朵（沒有畢業的就不畫）
    var flowers: Int = 0
    /// 拿到的明信片，照拿到的先後
    var cards: [Postcard] = []
    /// 窗台上那一隻（現在看的）；沒有在養的是 nil
    var watching: SlimeProfile? = nil
    /// 一隻都沒有：牆上寫一行字
    var empty: Bool = true

    /// decor、outfit：完整版的佈置、穿戴現在能不能用（Purchases.shared.can(…)）
    @MainActor
    static func make(_ state: AppState, today: DayKey, decor: Bool, outfit: Bool) -> ShelfWallData {
        var out = ShelfWallData()
        let layout: FarmLayout? = state.farmArrangement(full: decor)
        let raising: [SlimeRaising] = FarmView.arranged(state.slimeRaising(today: today), by: layout)
        let residents: [SlimeResident] = FarmView.arranged(state.slimeResidents(today: today), by: layout)
        let kept: [Keepsake] = state.keepsakes(today: today)
        let owned: [Keepsake] = decor ? kept : []
        let shown: [Int: FarmThing] = FarmArrange.shown(layout?.decor ?? [], owned: owned)
        let placed: [FarmThing] = shown.keys.sorted().compactMap { slot -> FarmThing? in shown[slot] }
        // 已經擺進格子的紀念品不在下層再站一次
        let onGrid: Set<String> = Set(placed.filter { $0.source == .keepsake }.map { $0.item })
        let fresh: Set<Keepsake> = Set(state.newKeepsakes(today: today))
        let watchID: String? = state.habit?.id
        let others: [SlimeRaising] = raising.filter { $0.id != watchID }

        var upper: [ShelfWallItem] = others.map { ShelfWallItem.raising($0) }
        upper.append(contentsOf: placed.map { ShelfWallItem.thing($0) })
        if decor && placed.isEmpty { upper.append(ShelfWallItem.spot) }

        var lower: [ShelfWallItem] = residents.map { ShelfWallItem.resident($0) }
        let loose: [Keepsake] = kept.filter { !onGrid.contains($0.rawValue) }
        lower.append(contentsOf: loose.map { ShelfWallItem.keepsake($0, fresh: fresh.contains($0)) })

        out.raising = raising
        out.residents = residents
        out.owned = owned
        out.upper = upper
        out.lower = lower
        // 整組只有蛋就用矮的那一種，木板上面不空一大截
        if others.contains(where: { $0.slime.look.stage != .egg }) {
            let crowned: Bool = FarmSize.crowned(others.map { $0.slime.look }, outfit: outfit)
            out.upperSeat = FarmSize.seat(slot: FarmSize.raisingSlot, tallest: FarmSize.raisingTallest, crowned: crowned)
        }
        if !residents.isEmpty {
            out.lowerSeat = FarmSize.seat(slot: FarmSize.graduateSlot, tallest: FarmSize.graduateTallest)
        }
        out.flowers = residents.isEmpty ? 0 : state.farmFlowers(today: today)
        out.cards = state.postcards(today: today)
        if let id: String = watchID {
            out.watching = state.slimeProfile(id, today: today)
        }
        out.empty = raising.isEmpty && residents.isEmpty
        return out
    }
}

// MARK: - 木架

/// 架上的一格：東西站在木板上（腳往木板裡坐一點），木板那一段空出來（木板由 RoomShelf 墊在後面），下面是那一格的小字。
/// 跟 FarmView 的 ShelfSeat 同一種排法，差在寬度固定、木板上面多高由外面給（同一層每格要一樣，木板才對得上）
struct ShelfWallSeat<Art: View, Words: View>: View {
    var seat: CGFloat
    var width: CGFloat
    private let art: Art
    private let words: Words

    init(seat: CGFloat, width: CGFloat, @ViewBuilder art: () -> Art, @ViewBuilder words: () -> Words) {
        self.seat = seat
        self.width = width
        self.art = art()
        self.words = words()
    }

    var body: some View {
        VStack(spacing: 0) {
            art
                .offset(y: FarmSize.sit)
                .frame(width: width, height: seat, alignment: .bottom)
            Color.clear
                .frame(height: HomeSize.plank)
                .accessibilityHidden(true)
            words
                .frame(width: width)
                .padding(.top, Sp.s2)
        }
        .frame(width: width)
        .frame(minHeight: Sz.touch, alignment: .top)
        .contentShape(Rectangle())
    }
}

/// 架上每一格下面那行小字
struct ShelfWallLabel: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.sub)
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// 一組木架：照位子的寬一層一層排（RoomRule.shelfRows），排不下往下加一層；一樣都沒有也畫一層空木板
struct ShelfWallRows: View {
    var items: [ShelfWallItem]
    /// 木板上面那一段多高
    var seat: CGFloat
    /// 一層能排多寬（牆寬 − 56）
    var limit: CGFloat
    /// 這一隻今天做了沒（做了就在打盹）
    var asleep: (String) -> Bool
    var onRaising: (SlimeRaising) -> Void
    var onResident: (SlimeResident) -> Void
    /// 點了架上的擺飾、紀念品或「擺東西」
    var onThings: () -> Void

    var body: some View {
        let widths: [CGFloat] = items.map { $0.width }
        let rows: [[Int]] = RoomRule.shelfRows(widths: widths, limit: limit)
        VStack(spacing: ShelfWallSize.shelfGap) {
            if rows.isEmpty {
                RoomShelf(seat: seat) {
                    Color.clear
                        .frame(height: seat + HomeSize.plank)
                        .accessibilityHidden(true)
                }
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                RoomShelf(seat: seat) {
                    cells(row)
                }
            }
        }
    }

    /// 一層：史萊姆一隻一格，後面的小東西合成一顆按鈕
    @ViewBuilder
    private func cells(_ row: [Int]) -> some View {
        let all: [ShelfWallItem] = row.compactMap { i -> ShelfWallItem? in
            items.indices.contains(i) ? items[i] : nil
        }
        let slimes: [ShelfWallItem] = all.filter { !$0.small }
        let things: [ShelfWallItem] = all.filter { $0.small }
        ForEach(slimes) { item in
            slimeCell(item)
        }
        if !things.isEmpty {
            ShelfThingsButton(items: things, seat: seat, action: onThings)
        }
    }

    @ViewBuilder
    private func slimeCell(_ item: ShelfWallItem) -> some View {
        switch item {
        case .raising(let one):
            ShelfRaisingCell(item: one, seat: seat, asleep: asleep(one.id), onOpen: { onRaising(one) })
        case .resident(let one):
            ShelfResidentCell(resident: one, seat: seat, onOpen: { onResident(one) })
        case .thing, .keepsake, .spot:
            EmptyView()
        }
    }
}

/// 在養的一格：牠現在的樣子（蛋就畫蛋），木板下一行「名字 · 做了 N 天」，蛋是「還沒孵」。點了牠換到窗台
struct ShelfRaisingCell: View {
    var item: SlimeRaising
    var seat: CGFloat
    /// 今天做了
    var asleep: Bool
    var onOpen: () -> Void

    private var egg: Bool { item.slime.look.stage == .egg }
    private var fed: String { SlimeRule.fedText(nodes: item.slime.nodes) }

    private var line: String {
        egg ? FarmView.raisingName(item.slime) : "\(item.slime.name) · \(fed)"
    }

    /// 「阿圓，少年，每天寫作，做了 32 天」
    private var spoken: String {
        if egg { return "\(item.slime.title)，\(FarmView.raisingName(item.slime))" }
        return "\(item.slime.name)，\(item.slime.look.stage.label)，\(item.slime.title)，\(fed)"
    }

    var body: some View {
        let look: SlimeLook = item.slime.look
        let slot: CGFloat = egg ? RoomRule.seatEgg : RoomRule.seatRaising
        let widest: CGFloat = egg ? ShelfWallSize.egg : FarmSize.raisingSlot
        let width: CGFloat = SlimeView.fitted(look.kind, width: widest, height: FarmSize.raisingTallest)
        Button(action: onOpen) {
            ShelfWallSeat(seat: seat, width: slot, art: {
                // 坐著不動：一整面牆都在動會很吵，也耗電
                SlimeView(look: look, width: width, asleep: asleep, moving: false)
            }, words: {
                ShelfWallLabel(line)
            })
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint("點兩下回窗台看牠")
    }
}

/// 畢業的一格：戴草帽坐在木板上，木板下寫名字；可以問的那隻名字旁邊一顆小圓點。
/// 可以問的開每月問一句，其他的開牠的卡
struct ShelfResidentCell: View {
    var resident: SlimeResident
    var seat: CGFloat
    var onOpen: () -> Void

    private var canAsk: Bool { resident.due && !resident.waiting }
    private var status: String { resident.waiting ? "等著重新養" : resident.stay }

    /// 「黑曜石，早睡，住了 5 個月」
    private var spoken: String { "\(resident.slime.name)，\(resident.slime.title)，\(status)" }

    var body: some View {
        let look: SlimeLook = resident.slime.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: FarmSize.graduateSlot, height: FarmSize.graduateTallest)
        Button(action: onOpen) {
            ShelfWallSeat(seat: seat, width: RoomRule.seatGraduate, art: {
                // 等著重新養的在打盹
                SlimeView(look: look, width: width, asleep: resident.waiting, moving: false)
            }, words: {
                HStack(spacing: Sp.s1) {
                    ShelfWallLabel(resident.slime.name)
                    if canAsk {
                        Circle()
                            .fill(Theme.accent)
                            .frame(width: FarmSize.dot, height: FarmSize.dot)
                            .accessibilityHidden(true)
                    }
                }
            })
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint(canAsk ? "點兩下回答還在不在" : "點兩下看牠的卡")
    }
}

/// 同一層的擺飾、紀念品（與「擺東西」空位）：整塊一顆按鈕。完整版點了去擺，沒買開付費頁（由外面決定）
struct ShelfThingsButton: View {
    var items: [ShelfWallItem]
    var seat: CGFloat
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme

    private var spoken: String {
        let names: [String] = items.compactMap { $0.spoken }
        return names.isEmpty ? "擺東西" : "架上擺著" + names.joined(separator: "、")
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Sp.s2) {
                ForEach(items) { item in
                    ShelfWallSeat(seat: seat, width: RoomRule.seatThing, art: {
                        picture(item)
                    }, words: {
                        EmptyView()
                    })
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
        .accessibilityHint("點兩下擺東西")
    }

    @ViewBuilder
    private func picture(_ item: ShelfWallItem) -> some View {
        switch item {
        case .thing(let thing):
            FarmThingView(thing: thing, fit: ShelfWallSize.thing)
        case .keepsake(let keepsake, let fresh):
            // 紀念品只有一張圖，深色時壓暗一點（跟 FarmThingView 一樣）
            KeepsakeImage(item: keepsake, side: FarmSize.keepsake)
                .brightness(scheme == .dark ? -0.18 : 0)
                .overlay(alignment: .topTrailing) {
                    if fresh {
                        NewBadge().offset(x: Sp.s2, y: -Sp.s3)
                    }
                }
        case .spot:
            emptySpot
        case .raising, .resident:
            EmptyView()
        }
    }

    /// 虛線空位，裡面寫「擺東西」
    private var emptySpot: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.md, style: .continuous)
        return Text("擺東西")
            .font(Ty.caption.font.weight(.semibold))
            .foregroundStyle(Theme.sub)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, Sp.s1)
            .frame(width: ShelfWallSize.spot, height: ShelfWallSize.spot)
            .overlay {
                shape.strokeBorder(Theme.faint, style: StrokeStyle(lineWidth: RoomSize.cabinetLine, dash: [Sp.s1, Sp.s1]))
            }
            // 虛線框離木板一點，不要壓在板子上
            .padding(.bottom, Sp.s2)
    }
}

// MARK: - 紙箱

/// 紙箱點開的卡：由上到下「再養一隻」、之後想養的、收起來的、以前養成的。右上有關掉
struct BoxSheet: View {
    /// 按了「再養一隻」：外面先收這張卡，再開對答或付費頁
    var onAdd: () -> Void
    @Environment(Store.self) private var store

    /// 「再養一隻」那一列的字：滿了又買了完整版是「最多同時養 5 個」（不能按）。照 HabitSwitcher.addTitle 的邏輯
    static func addTitle(canAdd: Bool, full: Bool) -> String {
        !canAdd && full ? "最多同時養 \(Store.fullHabits) 個" : "再養一隻"
    }

    var body: some View {
        let today: DayKey = store.today
        let canAdd: Bool = store.canAddHabit
        let full: Bool = Purchases.shared.isFull
        let shelved: [UnfinishedHabit] = store.state.unfinished
        // 沒住上架子的舊紀錄也要看得到
        let older: [FarmOlder.Older] = store.state.basket.enumerated().compactMap { pair -> FarmOlder.Older? in
            store.state.isResident(pair.element, today: today) ? nil : FarmOlder.Older(index: pair.offset, potato: pair.element)
        }
        SheetFrame(close: true) {
            SheetTitle("收起來")
            Card {
                RowButton(text: BoxSheet.addTitle(canAdd: canAdd, full: full),
                          value: HabitSwitcher.addSub(canAdd: canAdd, full: full),
                          tone: .action, disabled: !canAdd && full) { onAdd() }
            }
            VStack(alignment: .leading, spacing: Sp.s2) {
                SectionTitle("之後想養的")
                FarmQueue()
            }
            if !shelved.isEmpty {
                FarmShelved(items: shelved)
            }
            if !older.isEmpty {
                FarmOlder(items: older)
            }
        }
    }
}

// MARK: - 帽架那面牆

/// 點帽架攤開的那面牆（畫板 11）：三排掛鉤（2026-12-28 收掉 4 件後是帽子 3、頭上 1、臉上 4）、牠站在一塊木板上、梅紫「好了」。
/// 點哪一件牠就戴上，那個鉤子空出來；再點一下拿下來。
/// 2026-12-27：穿戴分兩種（Core/WearRule.swift）。玩得到的 4 件拿到了就能穿、能存，還沒拿到的畫淡、下面寫怎麼拿，點了只講一句；
/// 完整版的 4 件沒買照樣能試穿，按「好了」身上有沒買的才開付費頁，買成了直接套用（跟 OutfitSheet 同一套）。買了的 8 件全有
struct OutfitWall: View {
    var habitID: String
    var onDone: () -> Void
    @Environment(Store.self) private var store
    /// 正在試的那一套。一開始是牠現在存的
    @State private var draft: SlimeOutfit = SlimeOutfit()
    @State private var loaded: Bool = false
    @State private var paywall: Bool = false
    /// 點了還沒拿到的那一件：「好了」上面講一句怎麼拿
    @State private var hint: String? = nil
    private let purchases = Purchases.shared

    private var full: Bool { purchases.can(.outfit) }
    /// 玩到的那幾件（id）
    private var earned: Set<String> { store.state.earnedWear }
    /// 現在能穿、能存的那幾件
    private var owned: Set<String> { WearRule.owned(full: full, earned: earned) }

    var body: some View {
        let slime: SlimeProfile? = store.state.slimeProfile(habitID, today: store.today)
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    racks
                    Spacer(minLength: Sp.s5)
                    stand(slime)
                    RoomFloor(height: ShelfWallSize.wallFloor)
                }
                .frame(minHeight: geo.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        // 地板鋪到螢幕最底
        .ignoresSafeArea(.container, edges: .bottom)
        .background(Theme.wall.ignoresSafeArea())
        .tint(Theme.accent)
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

    private func load() {
        guard !loaded else { return }
        loaded = true
        draft = saved
    }

    // MARK: 三排掛鉤

    private var racks: some View {
        VStack(alignment: .trailing, spacing: Sp.s4) {
            ForEach(Wardrobe.slots) { slot in
                rack(slot)
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, Sp.s5)
        .frame(maxWidth: Theme.contentMaxWidth)
    }

    private func rack(_ slot: OutfitSlot) -> some View {
        let list: [OutfitItem] = Wardrobe.items(slot)
        let items: [OutfitItem?] = list.map { item -> OutfitItem? in item }
        let picked: String? = draft[slot]
        let got: Set<String> = earned
        // 名字下面那一行：還沒拿到的寫怎麼拿，沒買的寫「完整版」
        var notes: [String: String] = [:]
        var dim: Set<String> = []
        for item in list {
            if let note: String = WearRule.note(item.id, full: full, earned: got) { notes[item.id] = note }
            if locked(item) { dim.insert(item.id) }
        }
        return HatRack(items: items, labels: true, picked: picked, notes: notes, dim: dim) { item in
            pick(slot, item)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(slot.title)
    }

    /// 玩得到、但還沒拿到，也沒買完整版：現在戴不上
    private func locked(_ item: OutfitItem) -> Bool {
        WearRule.isGift(item.id) && !owned.contains(item.id)
    }

    /// 點一件：戴上；點戴著的那一件：拿下來。還沒拿到的那幾件不戴，講一句怎麼拿
    private func pick(_ slot: OutfitSlot, _ item: OutfitItem?) {
        guard let item else { return }
        Haptic.select()
        if locked(item) {
            let line: String? = WearRule.hint(item.id)
            withAnimation(Feel.transition) { hint = line }
            if let line { UIAccessibility.post(notification: .announcement, argument: line) }
            return
        }
        if hint != nil {
            withAnimation(Feel.transition) { hint = nil }
        }
        if draft[slot] == item.id {
            draft[slot] = nil
        } else {
            draft[slot] = item.id
        }
    }

    // MARK: 牠與「好了」

    private func stand(_ slime: SlimeProfile?) -> some View {
        VStack(spacing: Sp.s6) {
            if let slime {
                preview(slime)
            }
            // 字和按鈕靠近一點（8）
            VStack(spacing: Sp.s2) {
                if let hint {
                    Text(hint)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
                DomyButton("好了", size: .large) { confirm() }
                    .frame(maxWidth: HomeSize.holdWidth)
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.bottom, Sp.s6)
        .frame(maxWidth: .infinity)
    }

    /// 牠站在一塊木板上，戴著正在試的那一套
    private func preview(_ slime: SlimeProfile) -> some View {
        var look: SlimeLook = slime.look
        look.outfit = draft.isEmpty ? nil : draft
        let width: CGFloat = SlimeView.fitted(look.kind, width: ShelfWallSize.wallSlime, height: ShelfWallSize.wallSlimeTall)
        let wearing: String = draft.spoken ?? "什麼都沒戴"
        return VStack(spacing: 0) {
            SlimeView(look: look, width: width, tryOn: true)
                // 帽子高出位子的那一截，戴不戴都留著，換來換去牠才不會上下跳
                .padding(.top, width * SlimeView.headroom)
                .offset(y: FarmSize.sit)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(slime.name)，\(wearing)")
                .accessibilityAddTraits(.isImage)
            WoodPlank()
                .frame(width: ShelfWallSize.wallPlank)
        }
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
