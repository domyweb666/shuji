import SwiftUI

// 「房間三面牆」架子那面牆的元件（docs/房間三面牆-規格.md 第六節；實際簽名在第十節）：
// 軟木板 Corkboard、木架的一層 RoomShelf、帽架 HatRack、紙箱 StorageBox。
// Corkboard、HatRack、StorageBox 裡面是按鈕，各自帶一個預設的讀屏名字。

// MARK: 軟木板

/// 軟木板：釘著最近拿到的明信片，3 欄；cards 給 6 個是兩列、3 個是一列（`RoomRule.corkboard(_:slots:)` 補好 nil 的）。
/// nil 是空圖釘（虛線格）。寬度撐滿給的位子（左右 20 由用的人留），高照寬算（兩列 0.58、一列 0.34）。
/// - isNew：這張要不要掛「新」（`RoomRule.isNew(card, today:)`）
/// - onCard：點某一張；onAll：點空圖釘或板子本身（看全部）
/// - look：那一張上面要畫的牠；不給就只有風景
/// 用法：`Corkboard(cards: six, isNew: { RoomRule.isNew($0, today: today) }, onCard: open, onAll: all)`
struct Corkboard: View {
    var cards: [Postcard?]
    var isNew: (Postcard) -> Bool
    var onCard: (Postcard) -> Void
    var onAll: () -> Void
    var look: (Postcard) -> SlimeLook?

    init(cards: [Postcard?], isNew: @escaping (Postcard) -> Bool, onCard: @escaping (Postcard) -> Void,
         onAll: @escaping () -> Void, look: @escaping (Postcard) -> SlimeLook? = { _ in nil }) {
        self.cards = cards
        self.isNew = isNew
        self.onCard = onCard
        self.onAll = onAll
        self.look = look
    }

    private static let columns: Int = 3
    /// 每一格歪幾度
    private static let tilts: [Double] = [-3, 2, -1.5, 2.5, -2, 1.5]

    private var rows: Int {
        max(1, (cards.count + Corkboard.columns - 1) / Corkboard.columns)
    }

    var body: some View {
        let ratio: CGFloat = rows > 1 ? RoomSize.corkRatio : RoomSize.corkRatioOneRow
        Color.clear
            .aspectRatio(1 / ratio, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { geo in
                    board(geo.size)
                }
            }
    }

    private func board(_ size: CGSize) -> some View {
        let inset: CGFloat = RoomSize.corkFrame + RoomSize.corkPad
        let gap: CGFloat = RoomSize.corkGap
        let columns: Int = Corkboard.columns
        let cellWidth: CGFloat = max(1, (size.width - inset * 2 - gap * CGFloat(columns - 1)) / CGFloat(columns))
        let cellHeight: CGFloat = max(1, (size.height - inset * 2 - gap * CGFloat(rows - 1)) / CGFloat(rows))
        let cell = CGSize(width: cellWidth, height: cellHeight)
        return ZStack(alignment: .topLeading) {
            Button(action: onAll) {
                frameShape.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("軟木板，看全部的明信片")
            ForEach(Array(cards.enumerated()), id: \.offset) { i, card in
                slot(i, card, cell)
                    .offset(x: inset + CGFloat(i % columns) * (cellWidth + gap),
                            y: inset + CGFloat(i / columns) * (cellHeight + gap))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    /// 板子：木框、軟木面
    private var frameShape: some View {
        let shape = RoundedRectangle(cornerRadius: RoomSize.corkFrame, style: .continuous)
        return shape
            .fill(Theme.roomCork)
            .overlay(shape.strokeBorder(Theme.roomCorkLine, lineWidth: RoomSize.corkFrame))
            .domyShadow(DomyTokens.Elevation.level1)
    }

    @ViewBuilder private func slot(_ i: Int, _ card: Postcard?, _ cell: CGSize) -> some View {
        let tilt: Double = Corkboard.tilts[i % Corkboard.tilts.count]
        if let card {
            let fresh: Bool = isNew(card)
            Button {
                onCard(card)
            } label: {
                pinned(card, cell, fresh: fresh)
            }
            .buttonStyle(DomyPressStyle())
            .rotationEffect(.degrees(tilt))
            .accessibilityLabel(fresh ? "\(card.spot.name)的明信片，新的" : "\(card.spot.name)的明信片")
        } else {
            emptySlot(cell)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// 釘著的一張：白邊、風景、上面一顆紅圖釘
    private func pinned(_ card: Postcard, _ cell: CGSize, fresh: Bool) -> some View {
        let edge: CGFloat = RoomSize.cardEdge
        let width: CGFloat = max(1, cell.width - edge * 2)
        let height: CGFloat = max(1, cell.height - edge * 2)
        let shape = RoundedRectangle(cornerRadius: RoomSize.cardCorner, style: .continuous)
        return PostcardArt(spot: card.spot, look: look(card), width: width, ratio: height / width)
            .padding(edge)
            .background { shape.fill(Theme.roomCard).domyShadow(DomyTokens.Elevation.level1) }
            .overlay(alignment: .top) {
                RoomPinDot(fill: Theme.roomPin, line: Theme.roomLine)
                    .offset(y: -RoomSize.pin / 2)
            }
            .overlay(alignment: .topTrailing) {
                if fresh {
                    NewBadge().offset(x: Sp.s2, y: -Sp.s3)
                }
            }
            .frame(width: cell.width, height: cell.height)
            .contentShape(Rectangle())
    }

    /// 還沒拿到的：虛線格、一顆淡的圖釘
    private func emptySlot(_ cell: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: RoomSize.cardCorner, style: .continuous)
        return shape
            .strokeBorder(Theme.roomEmpty.opacity(0.45),
                          style: StrokeStyle(lineWidth: RoomSize.cabinetLine, dash: [6, 4]))
            .frame(width: cell.width, height: cell.height)
            .overlay(alignment: .top) {
                RoomPinDot(fill: Theme.roomCard.opacity(0.35), line: Theme.roomEmpty.opacity(0.45))
                    .offset(y: -RoomSize.pin / 2)
            }
    }
}

/// 圖釘、掛鉤、釘子：一顆有描邊的小圓
struct RoomPinDot: View {
    var fill: Color
    var line: Color
    var size: CGFloat = RoomSize.pin

    var body: some View {
        Circle()
            .fill(fill)
            .overlay(Circle().strokeBorder(line, lineWidth: RoomSize.cabinetLine))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: 木架的一層

/// 木架的一層：東西靠左一個一個排，木板（WoodPlank）墊在後面。跟 FarmView 的 Shelf 同一種排法，
/// 差在位子不等寬（在養 112、蛋 72、畢業 84、小東西 56，`RoomRule.seat…`）所以靠左排、不平分。
/// seat 是木板上面那一段多高（牠坐的地方）；每一格自己把木板那一段空出來（照 ShelfSeat 的做法：
/// 上面 seat 高、中間留 HomeSize.plank、下面是那一格的小字）。哪幾個排同一層用 `RoomRule.shelfRows`。
/// 用法：`RoomShelf(seat: seat) { ForEach(row) { 格子 } }`
struct RoomShelf<Content: View>: View {
    var seat: CGFloat
    private let content: Content

    init(seat: CGFloat, @ViewBuilder content: () -> Content) {
        self.seat = seat
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: Sp.s2) { content }
            .padding(.horizontal, Sp.s2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(alignment: .top) {
                WoodPlank().padding(.top, seat)
            }
    }
}

// MARK: 帽架

/// 帽架：一根桿、每個位子一個銅掛鉤，穿戴掛在鉤子下面。寬度撐滿給的位子，幾個 items 就平分成幾格。
/// - items：這一排掛的；nil 是空鉤子（牆上那一排：現在戴著的那件）
/// - labels：每件下面寫不寫名字（牆上那一排不寫，OutfitWall 的三排寫）
/// - picked：現在選著（戴著）的那一件的 id：那一格畫成虛線框，名字後面多「戴著」
/// - notes：哪幾件名字下面多一行小字（id 對那一行）：還沒拿到的寫怎麼拿（「第 7 天拿到」），沒買的寫「完整版」
/// - dim：哪幾件畫淡一點（還沒拿到、現在戴不上的）
/// - onTap：點了哪一格（空鉤子給 nil）。牆上那一排整排都是開 OutfitWall，不用看參數
/// 用法：`HatRack(items: four, labels: false, picked: nil) { _ in openWall() }`
struct HatRack: View {
    var items: [OutfitItem?]
    var labels: Bool
    var picked: String?
    var notes: [String: String]
    var dim: Set<String>
    var onTap: (OutfitItem?) -> Void
    @Environment(\.colorScheme) private var scheme

    init(items: [OutfitItem?], labels: Bool = false, picked: String? = nil, notes: [String: String] = [:],
         dim: Set<String> = [], onTap: @escaping (OutfitItem?) -> Void) {
        self.items = items
        self.labels = labels
        self.picked = picked
        self.notes = notes
        self.dim = dim
        self.onTap = onTap
    }

    var body: some View {
        VStack(spacing: Sp.s1) {
            rail
            HStack(alignment: .top, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    cell(item)
                }
            }
            .padding(.horizontal, RoomSize.railInset)
        }
        .frame(maxWidth: .infinity)
        // 牆上的小字封頂在 xxLarge
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    /// 桿與掛鉤：鉤子對著每一格的正中間
    private var rail: some View {
        Capsule()
            .fill(Theme.roomRail)
            .overlay(Capsule().strokeBorder(Theme.roomLine, lineWidth: RoomSize.cabinetLine))
            .frame(maxWidth: .infinity)
            .frame(height: RoomSize.rail)
            .domyShadow(DomyTokens.Elevation.level1)
            .overlay {
                HStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, _ in
                        RoomPinDot(fill: Theme.roomBrass, line: Theme.roomLine)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, RoomSize.railInset)
            }
            .accessibilityHidden(true)
    }

    private func cell(_ item: OutfitItem?) -> some View {
        let on: Bool = item != nil && item?.id == picked
        return Button {
            onTap(item)
        } label: {
            VStack(spacing: Sp.s1) {
                hanging(item, on: on)
                    .frame(height: RoomSize.outfit)
                if labels {
                    Text(caption(item, on: on))
                        .font(Ty.footnote.font.weight(on ? .bold : .regular))
                        .foregroundStyle(on ? Theme.strong : Theme.sub)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: Sz.touch, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken(item, on: on))
    }

    @ViewBuilder private func hanging(_ item: OutfitItem?, on: Bool) -> some View {
        if on {
            RoundedRectangle(cornerRadius: Rd.md, style: .continuous)
                .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: RoomSize.cabinetLine, dash: [5, 4]))
                .frame(width: RoomSize.outfitPicked.width, height: RoomSize.outfitPicked.height)
        } else if let item {
            RoomOutfitThumb(item: item, side: RoomSize.outfit, light: scheme == .dark)
                .domyShadow(DomyTokens.Elevation.level1)
                .opacity(dim.contains(item.id) ? 0.45 : 1) // domy-ignore: 還沒拿到的畫淡
        } else {
            Color.clear
                .frame(width: RoomSize.outfit, height: RoomSize.outfit)
        }
    }

    private func caption(_ item: OutfitItem?, on: Bool) -> String {
        guard let item else { return "" }
        if on { return "\(item.name)　戴著" }
        // 名字一行、小字一行
        if let note: String = notes[item.id] { return item.name + "\n" + note }
        return item.name
    }

    private func spoken(_ item: OutfitItem?, on: Bool) -> String {
        guard let item else { return "空的掛鉤" }
        if on { return "\(item.name)，戴著" }
        if let note: String = notes[item.id] { return "\(item.name)，\(note)" }
        return item.name
    }
}

/// 一件穿戴的小圖：從 80×80 的畫布裁出牠實際畫的那一塊，放進方框正中間（跟換裝頁的 OutfitThumb 同一個算法；
/// 那個檔收尾會刪，這裡自己留一份）。light：深色底上有淺色版的用淺色版
struct RoomOutfitThumb: View {
    var item: OutfitItem
    var side: CGFloat
    var light: Bool = false

    var body: some View {
        let box: [Double] = item.box.count == 4 ? item.box : [-40, -40, 40, 40]
        let span: Double = max(box[2] - box[0], box[3] - box[1], RoomSize.outfitLeastSpan)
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

// MARK: 紙箱

/// 地板上的紙箱：箱蓋掀著、箱上一張籤寫「收起來」。112×74，底要壓過地板線 18（`RoomSize.boxSink`）、離左邊 24。
/// 自己是按鈕，讀屏名字「紙箱：之後想養的、收起來的」。用法：`StorageBox { box = true }`
struct StorageBox: View {
    var action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            art
                .frame(width: RoomSize.box.width, height: RoomSize.box.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("紙箱：之後想養的、收起來的")
    }

    /// 照畫板 cardboard_box() 的 112×74 格子畫
    private var art: some View {
        let label = CGRect(x: 30, y: 40, width: 52, height: 22)
        return Canvas { ctx, size in
            let s: CGFloat = size.width / RoomSize.box.width
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            let line = StrokeStyle(lineWidth: 2.5 * s, lineJoin: .round)

            var leftFlap = Path()
            leftFlap.move(to: p(8, 20))
            leftFlap.addLine(to: p(2, 6))
            leftFlap.addLine(to: p(40, 3))
            leftFlap.addLine(to: p(46, 18))
            leftFlap.closeSubpath()
            var rightFlap = Path()
            rightFlap.move(to: p(104, 20))
            rightFlap.addLine(to: p(110, 6))
            rightFlap.addLine(to: p(72, 3))
            rightFlap.addLine(to: p(66, 18))
            rightFlap.closeSubpath()
            for flap in [leftFlap, rightFlap] {
                ctx.fill(flap, with: .color(Theme.roomBoxFlap))
                ctx.stroke(flap, with: .color(Theme.roomLine), style: line)
            }

            let body = Path(roundedRect: CGRect(x: 8 * s, y: 18 * s, width: 96 * s, height: 53 * s),
                            cornerSize: CGSize(width: 3 * s, height: 3 * s))
            ctx.fill(body, with: .color(Theme.roomBox))
            ctx.stroke(body, with: .color(Theme.roomLine), style: line)

            let tape = Path(CGRect(x: 48 * s, y: 18 * s, width: 16 * s, height: 16 * s))
            ctx.fill(tape, with: .color(Theme.roomBoxTape.opacity(0.9)))

            let tag = Path(roundedRect: CGRect(x: label.minX * s, y: label.minY * s, width: label.width * s, height: label.height * s),
                           cornerSize: CGSize(width: 2 * s, height: 2 * s))
            ctx.fill(tag, with: .color(Theme.roomBoxLabel))
            ctx.stroke(tag, with: .color(Theme.roomLine), lineWidth: 1.5 * s)
        }
        .overlay {
            // 籤上的字：箱子是印好的，字不跟系統字級放大
            Text("收起來")
                .font(Ty.caption.font.weight(.semibold))
                .foregroundStyle(Theme.roomLine)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: label.width, height: label.height)
                .position(x: label.midX, y: label.midY)
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
    }
}
