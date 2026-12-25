import SwiftUI

// 架子擺東西的畫面（docs/完整版買斷-規格.md 第 5 項）。規則與格子的編法在 Core/FarmArrange.swift。
// 入口是點架子牆上的擺飾、紀念品或「擺東西」空位（2026-12-25 房間三面牆，FarmView.startArranging）。
// 這裡有：架上的一樣東西怎麼畫（FarmThingView）、擺東西的那幾層架子（DecorShelves，舊畫法，架子牆不用了，收尾再刪）、
// 佈置中的整塊畫面（FarmEditor：換牠們的位子、把托盤裡的東西擺上架、拿掉）。
//
// 佈置有兩種操作，做的事一樣：
// 1. 按住拖：拖一隻到另一隻的位子、拖東西到格子、拖回托盤就是拿掉。
// 2. 點選：先點一下選起來，再點要去的地方。不方便拖的人、讀屏都用這個；
//    讀屏另外在每一樣東西上有「排到第幾個」「擺到第幾格」「拿掉」的動作可以直接選。

// MARK: - 一樣東西

/// 架上、托盤裡的一樣東西。fit 有給的話縮到放得進這麼大的方框（托盤），沒給就是架上的大小
struct FarmThingView: View {
    var thing: FarmThing
    var fit: CGFloat? = nil
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch thing.source {
        case .decor:
            if let d = DecorCatalog.item(thing.item) {
                let k: CGFloat = scale(CGFloat(max(d.width, d.height)))
                Image(d.image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: CGFloat(d.width) * k, height: CGFloat(d.height) * k)
                    .accessibilityHidden(true)
            }
        case .keepsake:
            if let item = Keepsake(rawValue: thing.item) {
                // 紀念品只有一張圖，深色時壓暗一點（跟今天頁窗台上一樣）
                KeepsakeImage(item: item, side: FarmSize.keepsake * scale(FarmSize.keepsake))
                    .brightness(scheme == .dark ? -0.18 : 0)
            }
        }
    }

    private func scale(_ longest: CGFloat) -> CGFloat {
        guard let fit, longest > fit else { return 1 }
        return fit / longest
    }
}

/// 擺東西的架子上的一格：東西坐在木板上（吊著的掛在上一層木板底下），木板那一段空出來
struct DecorSeat: View {
    var thing: FarmThing?
    /// 佈置中：空格畫虛線框
    var editing: Bool = false
    /// 佈置中選到的是這一格的東西
    var picked: Bool = false
    /// 佈置中手上有東西、這一格可以放
    var open: Bool = false

    var body: some View {
        let hanging: Bool = thing?.hanging ?? false
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        let edge: Color = picked || open ? Theme.accent : Theme.faint.opacity(0.5)
        VStack(spacing: 0) {
            ZStack(alignment: hanging ? .top : .bottom) {
                if editing, thing == nil || picked {
                    shape
                        .strokeBorder(edge, style: StrokeStyle(lineWidth: Sz.hairline * 2, dash: [Sp.s1, Sp.s1]))
                        .padding(.horizontal, Sp.s1)
                        .padding(.top, Sp.s1)
                        .padding(.bottom, Sp.s2)
                }
                if let thing {
                    FarmThingView(thing: thing)
                        // 放著的往木板裡坐一點；吊著的往上碰到上一層木板的底（兩層隔 12）
                        .offset(y: hanging ? -Sp.s3 : FarmSize.sit)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: FarmSize.decorSeat, alignment: hanging ? .top : .bottom)
            Color.clear
                .frame(height: HomeSize.plank)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

/// 擺東西的那幾層架子（平常看的）：只畫到有東西的最後一層。東西只是擺著，不能點
struct DecorShelves: View {
    var things: [Int: FarmThing]

    var body: some View {
        let rows: Int = FarmArrange.shownRows(things)
        let names: [String] = things.keys.sorted().compactMap { things[$0]?.name }
        VStack(spacing: Sp.s3) {
            ForEach(0..<rows, id: \.self) { row in
                Shelf(seat: FarmSize.decorSeat) {
                    ForEach(0..<FarmArrange.columns, id: \.self) { col in
                        DecorSeat(thing: things[row * FarmArrange.columns + col])
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("架上擺著" + names.joined(separator: "、"))
        .accessibilityAddTraits(.isImage)
    }
}

// MARK: - 佈置中

/// 佈置中的整塊：一行說明、在養的、畢業的、擺東西的架子（三層都畫出來）、托盤。
/// 每動一下就存（Store.setFarmLayout），「好了」只是離開
struct FarmEditor: View {
    var raising: [SlimeRaising]
    var residents: [SlimeResident]
    /// 已經拿到的紀念品
    var owned: [Keepsake]
    @Environment(Store.self) private var store
    /// 選起來的那一個：「slime:<習慣 id>」或「thing:<東西的 id>」。拖的時候帶的也是這個字串
    @State private var picked: String? = nil
    /// 剛剛放不進去的原因，顯示在最上面那一行
    @State private var problem: String? = nil
    private let purchases = Purchases.shared

    /// 一隻要排位子的
    private struct Seat: Identifiable {
        var id: String
        var name: String
        var look: SlimeLook
    }

    private static let slimeMark = "slime:"
    private static let thingMark = "thing:"
    /// 托盤一格：東西放進 48 的方框，格子 64。
    /// 寬度加總（375 寬的手機，卡內 303）：四格 256 加三個 8 是 280，第五格露出一點，看得出來可以往右滑
    private static let trayBox: CGFloat = 64 // domy-ignore: 插畫尺寸
    private static let trayFit: CGFloat = 48 // domy-ignore: 插畫尺寸
    /// 拿掉的叉：看得到的圓 28，可點 44
    private static let cross: CGFloat = 28 // domy-ignore: 小圓鈕

    private var decor: [FarmDecor] { store.state.farmLayout?.decor ?? [] }
    private var things: [Int: FarmThing] { FarmArrange.shown(decor, owned: owned) }
    /// 還沒孵的蛋跟平常看的一樣寫「還沒孵」
    private var raisingSeats: [Seat] {
        raising.map { Seat(id: $0.id, name: FarmView.raisingName($0.slime), look: $0.slime.look) }
    }
    private var graduateSeats: [Seat] { residents.map { Seat(id: $0.id, name: $0.slime.name, look: $0.slime.look) } }

    /// 選起來的是哪一樣東西；選的是史萊姆或沒選是 nil
    private var holding: FarmThing? {
        guard let picked, picked.hasPrefix(FarmEditor.thingMark) else { return nil }
        let id: String = String(picked.dropFirst(FarmEditor.thingMark.count))
        return FarmArrange.everything(owned: owned).first { $0.id == id }
    }

    private var hint: String {
        if let problem { return problem }
        guard let picked else { return "按住拖著換位子、擺東西；也可以點一下選起來，再點要去的地方。" }
        if picked.hasPrefix(FarmEditor.slimeMark) { return "再點另一隻，排到牠的位子。" }
        return "再點架上的格子，擺上去。"
    }

    var body: some View {
        let now: [Int: FarmThing] = things
        let held: FarmThing? = holding
        VStack(alignment: .leading, spacing: Sp.s6) {
            Text(hint)
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Sp.s1)
            if !raising.isEmpty {
                section("在養的") {
                    slimeShelves(raisingSeats, per: FarmView.raisingPerShelf, slot: FarmSize.raisingSlot,
                                 tallest: FarmSize.raisingTallest,
                                 crowned: FarmSize.crowned(raisingSeats.map(\.look), outfit: purchases.can(.outfit)))
                }
            }
            if !residents.isEmpty {
                section("畢業的") {
                    slimeShelves(graduateSeats, per: FarmView.graduatesPerShelf, slot: FarmSize.graduateSlot,
                                 tallest: FarmSize.graduateTallest, crowned: true)
                }
            }
            section("擺東西的架子") { decorShelves(now, held: held) }
            tray(FarmArrange.tray(decor, owned: owned))
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            ShelfTitle(title)
            content()
        }
    }

    // MARK: 牠們

    private func slimeShelves(_ list: [Seat], per: Int, slot: CGFloat, tallest: CGFloat, crowned: Bool) -> some View {
        let rows: [[Seat]] = FarmView.chunks(list, by: per)
        let alone: Bool = list.count == 1
        let seat: CGFloat = FarmSize.seat(slot: slot, tallest: tallest, crowned: crowned)
        let ids: [String] = list.map(\.id)
        return VStack(spacing: Sp.s3) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                Shelf(seat: seat) {
                    ForEach(row) { one in
                        slimeCell(one, ids: ids, slot: slot, tallest: tallest, crowned: crowned)
                    }
                    if !alone {
                        ForEach(row.count..<per, id: \.self) { _ in FarmGap() }
                    }
                }
            }
        }
    }

    private func slimeCell(_ one: Seat, ids: [String], slot: CGFloat, tallest: CGFloat, crowned: Bool) -> some View {
        let mark: String = FarmEditor.slimeMark + one.id
        let on: Bool = picked == mark
        let index: Int = ids.firstIndex(of: one.id) ?? 0
        let traits: AccessibilityTraits = on ? [.isButton, .isSelected] : .isButton
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        return ShelfSeat(look: one.look, slot: slot, tallest: tallest, asleep: false, crowned: crowned) {
            Text(one.name)
                .domyType(Ty.subheadline)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .overlay { shape.strokeBorder(on ? Theme.accent : Color.clear, lineWidth: Sz.hairline * 3) }
        .onTapGesture { tapSlime(one.id, in: ids) }
        .draggable(mark)
        .dropDestination(for: String.self) { items, _ in
            guard let first: String = items.first else { return false }
            return dropOnSlime(first, target: one.id, in: ids)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(one.name)，第 \(index + 1) 個")
        .accessibilityHint(on ? "已經選起來，點兩下另一隻排到牠的位子" : "點兩下選起來")
        .accessibilityAddTraits(traits)
        .accessibilityAction { tapSlime(one.id, in: ids) }
        .accessibilityActions {
            ForEach(0..<ids.count, id: \.self) { i in
                if i != index {
                    Button("排到第 \(i + 1) 個") { moveSlime(one.id, to: i, in: ids) }
                }
            }
        }
    }

    /// 點一隻：沒選就選起來；已經選了同一層的另一隻，就把那一隻排到這個位子
    private func tapSlime(_ id: String, in ids: [String]) {
        problem = nil
        let mark: String = FarmEditor.slimeMark + id
        if picked == mark {
            picked = nil
            return
        }
        if let picked, picked.hasPrefix(FarmEditor.slimeMark) {
            let other: String = String(picked.dropFirst(FarmEditor.slimeMark.count))
            if ids.contains(other), let index = ids.firstIndex(of: id) {
                moveSlime(other, to: index, in: ids)
                return
            }
        }
        Haptic.select()
        picked = mark
    }

    private func dropOnSlime(_ payload: String, target: String, in ids: [String]) -> Bool {
        guard payload.hasPrefix(FarmEditor.slimeMark) else { return false }
        let id: String = String(payload.dropFirst(FarmEditor.slimeMark.count))
        guard id != target, ids.contains(id), let index = ids.firstIndex(of: target) else { return false }
        moveSlime(id, to: index, in: ids)
        return true
    }

    /// 把一隻排到同一段（在養的或畢業的）的第 index 個，兩段的順序一起存
    private func moveSlime(_ id: String, to index: Int, in ids: [String]) {
        let next: [String] = FarmArrange.moved(id, to: index, in: ids)
        let first: [String] = raising.map(\.id)
        let second: [String] = residents.map(\.id)
        let order: [String] = first.contains(id) ? next + second : first + next
        Haptic.select()
        picked = nil
        problem = nil
        save { $0.order = order }
    }

    // MARK: 擺東西的架子

    private func decorShelves(_ now: [Int: FarmThing], held: FarmThing?) -> some View {
        VStack(spacing: Sp.s3) {
            ForEach(0..<FarmArrange.rows, id: \.self) { row in
                Shelf(seat: FarmSize.decorSeat) {
                    ForEach(0..<FarmArrange.columns, id: \.self) { col in
                        slotCell(row * FarmArrange.columns + col, thing: now[row * FarmArrange.columns + col], held: held)
                    }
                }
            }
        }
    }

    private func slotCell(_ slot: Int, thing: FarmThing?, held: FarmThing?) -> some View {
        let on: Bool = thing != nil && thing?.id == held?.id
        let open: Bool = held.map { $0.id != thing?.id && FarmArrange.fits(hanging: $0.hanging, slot: slot) } ?? false
        let traits: AccessibilityTraits = on ? [.isButton, .isSelected] : .isButton
        let label: String = "第 \(slot + 1) 格，" + (thing?.name ?? "空的")
        let hint: String = held == nil ? (thing == nil ? "先選一樣東西，再點兩下擺到這裡" : "點兩下選起來")
            : "點兩下把選起來的擺到這裡"
        return DecorSeat(thing: thing, editing: true, picked: on, open: open)
            .overlay(alignment: .topTrailing) {
                if let thing { removeButton(thing) }
            }
            .onTapGesture { tapSlot(slot, thing: thing) }
            .modifier(DragMark(payload: thing.map { FarmEditor.thingMark + $0.id }))
            .dropDestination(for: String.self) { items, _ in
                guard let first: String = items.first else { return false }
                return dropOnSlot(first, slot: slot)
            }
            // 讀屏把整格當一顆按鈕；右上角的叉不另外唸，改用下面的「拿掉」
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityHint(hint)
            .accessibilityAddTraits(traits)
            .accessibilityAction { tapSlot(slot, thing: thing) }
            .accessibilityActions {
                if let thing {
                    ForEach(FarmArrange.openSlots(for: thing, decor: decor, owned: owned), id: \.self) { to in
                        Button("移到第 \(to + 1) 格") { put(thing, at: to) }
                    }
                    Button("拿掉") { takeOff(thing) }
                }
            }
    }

    /// 東西右上角的叉：拿掉，回托盤
    private func removeButton(_ thing: FarmThing) -> some View {
        Button { takeOff(thing) } label: {
            Image(systemName: "xmark")
                .font(Ty.caption.font.weight(.bold))
                .foregroundStyle(Theme.ink)
                .frame(width: FarmEditor.cross, height: FarmEditor.cross)
                .background(Theme.paper, in: Circle())
                .domyShadow(DomyTokens.Elevation.level1)
                .frame(width: Sz.touch, height: Sz.touch, alignment: .topTrailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("拿掉\(thing.name)")
    }

    /// 點一格：手上有東西就擺上去；沒有的話，格子裡有東西就把它選起來
    private func tapSlot(_ slot: Int, thing: FarmThing?) {
        problem = nil
        if let held: FarmThing = holding {
            if held.id == thing?.id {
                picked = nil
            } else {
                put(held, at: slot)
            }
            return
        }
        guard let thing else { return }
        Haptic.select()
        picked = FarmEditor.thingMark + thing.id
    }

    private func dropOnSlot(_ payload: String, slot: Int) -> Bool {
        guard payload.hasPrefix(FarmEditor.thingMark) else { return false }
        let id: String = String(payload.dropFirst(FarmEditor.thingMark.count))
        guard let thing = FarmArrange.everything(owned: owned).first(where: { $0.id == id }) else { return false }
        return put(thing, at: slot)
    }

    /// 擺到某一格。放不進去（吊著的放最上層）就在最上面那一行說為什麼
    @discardableResult
    private func put(_ thing: FarmThing, at slot: Int) -> Bool {
        guard FarmArrange.fits(hanging: thing.hanging, slot: slot) else {
            problem = "\(thing.name)是吊著的，要掛在第二層或第三層。"
            return false
        }
        guard let next = FarmArrange.place(thing, at: slot, in: decor, owned: owned) else { return false }
        Haptic.select()
        picked = nil
        problem = nil
        save { $0.decor = next }
        return true
    }

    private func takeOff(_ thing: FarmThing) {
        let next: [FarmDecor] = FarmArrange.remove(thing.id, from: decor, owned: owned)
        Haptic.select()
        if picked == FarmEditor.thingMark + thing.id { picked = nil }
        problem = nil
        save { $0.decor = next }
    }

    // MARK: 托盤

    /// 還沒擺上去的。架上的東西拖回這裡就是拿掉
    private func tray(_ items: [FarmThing]) -> some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            Text("可以擺的")
                .domyType(Ty.footnote)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.sub)
                .accessibilityAddTraits(.isHeader)
            if items.isEmpty {
                Text("都擺上去了。")
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .frame(minHeight: FarmEditor.trayBox)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Sp.s2) {
                        ForEach(items) { thing in trayCell(thing) }
                    }
                }
            }
            Text("不要的拖回這裡，或點它右上角的叉。出去玩帶回來的紀念品也會出現在這裡。")
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .paperCard()
        .dropDestination(for: String.self) { items, _ in
            guard let first: String = items.first else { return false }
            return dropOnTray(first)
        }
    }

    private func trayCell(_ thing: FarmThing) -> some View {
        let mark: String = FarmEditor.thingMark + thing.id
        let on: Bool = picked == mark
        let traits: AccessibilityTraits = on ? [.isButton, .isSelected] : .isButton
        let shape = RoundedRectangle(cornerRadius: Rd.lg, style: .continuous)
        return VStack(spacing: Sp.s1) {
            ZStack {
                shape.fill(Theme.sunk)
                FarmThingView(thing: thing, fit: FarmEditor.trayFit)
            }
            .frame(width: FarmEditor.trayBox, height: FarmEditor.trayBox)
            .overlay { shape.strokeBorder(on ? Theme.accent : Color.clear, lineWidth: Sz.hairline * 3) }
            Text(thing.name)
                .domyType(Ty.caption)
                .foregroundStyle(on ? Theme.ink : Theme.sub)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: FarmEditor.trayBox)
        .contentShape(Rectangle())
        .onTapGesture {
            problem = nil
            Haptic.select()
            picked = on ? nil : mark
        }
        .draggable(mark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(thing.name)
        .accessibilityHint(on ? "已經選起來，點兩下架上的格子擺上去" : "點兩下選起來")
        .accessibilityAddTraits(traits)
        .accessibilityAction {
            problem = nil
            picked = on ? nil : mark
        }
        .accessibilityActions {
            ForEach(FarmArrange.openSlots(for: thing, decor: decor, owned: owned), id: \.self) { to in
                Button("擺到第 \(to + 1) 格") { put(thing, at: to) }
            }
        }
    }

    private func dropOnTray(_ payload: String) -> Bool {
        guard payload.hasPrefix(FarmEditor.thingMark) else { return false }
        let id: String = String(payload.dropFirst(FarmEditor.thingMark.count))
        guard let thing = things.values.first(where: { $0.id == id }) else { return false }
        takeOff(thing)
        return true
    }

    // MARK: 存

    private func save(_ change: (inout FarmLayout) -> Void) {
        var layout: FarmLayout = store.state.farmLayout ?? FarmLayout()
        change(&layout)
        withAnimation(Feel.change) { store.setFarmLayout(layout) }
    }
}

/// 有東西才能拖：空格不給拖
private struct DragMark: ViewModifier {
    var payload: String?

    func body(content: Content) -> some View {
        if let payload {
            content.draggable(payload)
        } else {
            content
        }
    }
}
