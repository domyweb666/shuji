import SwiftUI

// 帶東西出門的畫面（docs/史萊姆-帶東西出門-規格.md）。規則在 Core/Trip.swift，這裡只畫：
// 窗台上撿到的東西、窗外的氣球、坐氣球飛走、挑便當、選地方、遠門的明信片。

/// 一樣東西，照比例放進一個方框，貼著框底
struct KeepsakeImage: View {
    var item: Keepsake
    var side: CGFloat
    /// 還沒有的：只畫影子
    var shadow: Bool = false

    var body: some View {
        Image(item.image)
            .renderingMode(shadow ? .template : .original)
            .resizable()
            .scaledToFit()
            .foregroundStyle(Theme.fg3.opacity(0.4))
            .frame(width: side, height: side, alignment: .bottom)
            .accessibilityHidden(true)
    }
}

/// 窗外落腳處還沒撿的那一樣
struct HomeThing: Identifiable, Equatable {
    var item: Keepsake
    var spot: HomeSpot
    var id: String { spot.id }

    /// 畫多大（窗景圖寬的倍數）
    static let size: CGFloat = 0.1

    /// 這扇窗還沒撿的
    static func left(_ view: HomeView, in state: AppState) -> [HomeThing] {
        HomeSpot.of(view).compactMap { spot in
            state.keepsakeLeft(at: spot.id).map { HomeThing(item: $0, spot: spot) }
        }
    }
}

// MARK: - 窗台上

/// 撿到的東西：擺在窗台兩邊，左一個右一個。站在牠前面，不擋手指
struct KeepsakeShelf: View {
    var items: [Keepsake]
    /// 今天放進便當的那樣：不畫，位子空著，別樣才不會跳來跳去
    var packed: Keepsake? = nil
    /// 牠站的那條線離這一塊的頂多高
    var sky: CGFloat
    var width: CGFloat
    @Environment(\.colorScheme) private var scheme

    private static let side: CGFloat = 26 // domy-ignore: 插畫尺寸
    private static let step: CGFloat = 28 // domy-ignore: 插畫尺寸
    /// 一邊五個位子（0 最靠邊），先擺蠟燭、玻璃罐旁邊的空位，多了才疊到它們前面
    private static let order: [Int] = [2, 0, 1, 3, 4]
    /// 站的線往下多少是東西的底：窗台面的最前緣
    private static let foot: CGFloat = 14 // domy-ignore: 插畫位置

    var body: some View {
        ZStack {
            ForEach(Array(items.enumerated()), id: \.element) { i, item in
                KeepsakeImage(item: item, side: KeepsakeShelf.side)
                    .opacity(item == packed ? 0 : 1)
                    .position(x: x(i), y: sky + KeepsakeShelf.foot - KeepsakeShelf.side / 2)
            }
        }
        .brightness(scheme == .dark ? -0.18 : 0)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("窗台上有" + items.filter { $0 != packed }.map(\.name).joined(separator: "、"))
    }

    private func x(_ i: Int) -> CGFloat {
        let slot: Int = KeepsakeShelf.order[min(i / 2, KeepsakeShelf.order.count - 1)]
        let edge: CGFloat = Sp.s4 + KeepsakeShelf.side / 2 + CGFloat(slot) * KeepsakeShelf.step
        return i % 2 == 0 ? width - edge : edge
    }
}

/// 牠出遠門時立在墊布上的牌子
struct AwaySign: View {
    var place: HomeView

    var body: some View {
        Text("在\(FarStories.title(place))")
            .domyType(Ty.headline)
            .foregroundStyle(Theme.fg)
            .lineLimit(1)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s2)
            .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.sm, style: .continuous))
            .domyShadow(DomyTokens.Elevation.level1)
            .frame(minHeight: Sz.touch)
            .contentShape(Rectangle())
    }
}

// MARK: - 氣球

extension HomeWindow {
    /// 氣球圖的高寬比
    static let balloonRatio: CGFloat = 420.0 / 265.0

    /// 氣球停在哪。貼著窗洞的左上，窗戶關著的時候才不會被牠整顆擋住；打開就往中間一點，讓開落腳處的東西
    func balloon(_ view: HomeView, open: Bool) -> CGRect {
        let wide: CGFloat = min(picture.width * 0.24, hole.height * 0.55 / HomeWindow.balloonRatio)
        let at: CGFloat = !open ? 0.14 : (view == .dingceng ? 0.17 : 0.3)
        return CGRect(x: hole.minX + hole.width * at - wide / 2, y: hole.minY + Sp.s2,
                      width: wide, height: wide * HomeWindow.balloonRatio)
    }
}

/// 坐氣球飛走：氣球靠過來、牠跳進籃子、往上飛出窗外
struct SlimeRide: Equatable {
    var spot: HomeSpot
    var start: Date

    static let come: Double = 0.6
    static let hop: Double = 0.4
    static let rise: Double = 1.6
    static var seconds: Double { come + hop + rise }
}

struct SlimeRideView: View {
    var ride: SlimeRide
    var look: SlimeLook
    /// 牠在窗台上的位子多大
    var size: CGSize
    var place: HomeWindow
    /// 氣球原本停的地方
    var from: CGRect
    /// 截圖用：停在第幾秒
    var frozen: Double? = nil

    /// 籃子裡站的地方在氣球圖的多高、牠縮成氣球的幾成寬
    private static let basket: CGFloat = 0.93
    private static let rider: CGFloat = 0.46

    var body: some View {
        TimelineView(.animation(paused: frozen != nil)) { timeline in
            scene(frozen ?? max(0, timeline.date.timeIntervalSince(ride.start)))
        }
        .mask(alignment: .topLeading) {
            Rectangle()
                .frame(width: place.hole.width, height: place.hole.height)
                .offset(x: place.hole.minX, y: place.hole.minY)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func scene(_ t: Double) -> some View {
        let balloon: CGRect = self.balloon(at: t)
        let into: CGFloat = SlimeRideView.ease((t - SlimeRide.come) / SlimeRide.hop)
        let ground: CGPoint = place.point(ride.spot.x, ride.spot.y)
        let seat = CGPoint(x: balloon.midX, y: balloon.minY + balloon.height * SlimeRideView.basket)
        let up: CGFloat = sin(into * CGFloat.pi) * balloon.width * 0.3
        let at = CGPoint(x: ground.x + (seat.x - ground.x) * into, y: ground.y + (seat.y - ground.y) * into - up)
        let small: CGFloat = CGFloat(ride.spot.size) * place.picture.width
        let wide: CGFloat = small + (balloon.width * SlimeRideView.rider - small) * into
        let drawn: CGFloat = max(1, size.width * SlimeView.bodyScale(look.stage))
        let foot = CGFloat(SlimeShape.of(look.kind).bottom)
        return ZStack {
            // 牠在後、氣球在前：身體下半藏在籃子裡
            SlimeView(look: look, width: size.width, moving: false)
                .environment(\.slimeMood, SlimeMood.happy)
                .scaleEffect(wide / drawn, anchor: UnitPoint(x: 0.5, y: foot))
                .position(x: at.x, y: at.y + size.height * (0.5 - foot))
            Image("Trip-balloon")
                .resizable()
                .frame(width: balloon.width, height: balloon.height)
                .position(x: balloon.midX, y: balloon.midY)
        }
    }

    private func balloon(at t: Double) -> CGRect {
        let ground: CGPoint = place.point(ride.spot.x, ride.spot.y)
        let come: CGFloat = SlimeRideView.ease(t / SlimeRide.come)
        let gone: CGFloat = CGFloat(max(0, min(1, (t - SlimeRide.come - SlimeRide.hop) / SlimeRide.rise)))
        let stop = CGPoint(x: ground.x - from.width / 2, y: ground.y - from.height * SlimeRideView.basket)
        let sway: CGFloat = sin(gone * CGFloat.pi * 2) * from.width * 0.12
        let x: CGFloat = from.minX + (stop.x - from.minX) * come + sway
        let y: CGFloat = from.minY + (stop.y - from.minY) * come
        // 往上飛到整顆離開窗洞
        let whole: CGFloat = max(0, y + from.height - place.hole.minY) + Sp.s4
        return CGRect(x: x, y: y - whole * gone * gone, width: from.width, height: from.height)
    }

    /// 慢進慢出，0 到 1
    private static func ease(_ q: Double) -> CGFloat {
        let v: Double = max(0, min(1, q))
        return CGFloat(v * v * (3 - 2 * v))
    }
}

/// 要去哪：一兩張大圖。選過了可以改，也可以先不去
struct BalloonSheet: View {
    var places: [HomeView]
    var chosen: HomeView?
    /// nil 是先不去
    var onPick: (HomeView?) -> Void
    private static let single: CGFloat = 200 // domy-ignore: 插畫尺寸

    var body: some View {
        SheetFrame {
            Text("要去哪？")
                .domyType(Ty.title2)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: Sp.s3) {
                ForEach(places, id: \.self) { place in cell(place) }
            }
            // 只剩一個地方時不要撐滿整張
            .frame(maxWidth: places.count == 1 ? BalloonSheet.single : .infinity)
            .frame(maxWidth: .infinity)
            if chosen != nil {
                DomyButton("今天先不去", variant: .secondary) { onPick(nil) }
            }
        }
    }

    private func cell(_ place: HomeView) -> some View {
        let on: Bool = chosen == place
        let traits: AccessibilityTraits = on ? .isSelected : []
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        return Button { onPick(place) } label: {
            VStack(spacing: Sp.s2) {
                Color.clear
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { Image("View-" + place.rawValue).resizable().scaledToFill() }
                    .clipShape(shape)
                    .overlay { shape.strokeBorder(on ? Theme.accent : Color.clear, lineWidth: Sz.hairline * 3) }
                Text(FarStories.title(place))
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.fg)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(FarStories.title(place))
        .accessibilityAddTraits(traits)
    }
}

// MARK: - 便當

/// 餵完那一排：挑一樣放進便當，或只放地瓜
struct LunchPicker: View {
    var items: [Keepsake]
    var onPick: (Keepsake?) -> Void

    /// 整塊差不多多高（擺位置用）
    static let height: CGFloat = 132 // domy-ignore: 擺位置用的高度
    private static let side: CGFloat = 44 // domy-ignore: 插畫尺寸

    var body: some View {
        VStack(spacing: Sp.s3) {
            Text("便當裡放什麼？")
                .domyType(Ty.headline)
                .foregroundStyle(Theme.fg)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: Sp.s2) {
                ForEach(items, id: \.self) { item in
                    cell(item.name) { KeepsakeImage(item: item, side: LunchPicker.side) } action: { onPick(item) }
                }
                cell("只放地瓜") {
                    PotatoFood(look: .baked, heat: 1)
                        .frame(width: FeedDish.foodSize.width, height: FeedDish.foodSize.height)
                        .scaleEffect(LunchPicker.side / max(FeedDish.foodSize.width, FeedDish.foodSize.height))
                        .frame(width: LunchPicker.side, height: LunchPicker.side)
                } action: { onPick(nil) }
            }
        }
        .padding(Sp.s3)
        .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .domyShadow(DomyTokens.Elevation.level1)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func cell<Art: View>(_ name: String, @ViewBuilder art: () -> Art, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: Sp.s1) {
                art()
                    .accessibilityHidden(true)
                Text(name)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(name)
    }
}

// MARK: - 遠門的明信片

/// 遠門寄回來的那張。第一次去那裡、到家那天多一樣東西
struct FarCardSheet: View {
    var card: FarCard
    var gift: Keepsake? = nil
    var onKeep: () -> Void

    var body: some View {
        SheetFrame {
            if let spot = HomeSpot.find(card.story.spot) {
                PostcardFace(far: card, spot: spot)
                    .rotationEffect(.degrees(spot.tilt > 0 ? 1.5 : -1.5))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Sp.s3)
            }
            if let gift { GiftLine(item: gift) }
            DomyButton("收好") { onKeep() }
        }
    }
}

/// 明信片下面那一行：帶了什麼回來
struct GiftLine: View {
    var item: Keepsake
    private static let side: CGFloat = 44 // domy-ignore: 插畫尺寸

    var body: some View {
        HStack(spacing: Sp.s3) {
            KeepsakeImage(item: item, side: GiftLine.side)
            Text("牠帶了\(item.name)回來。")
                .domyType(Ty.headline)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// 明信片頁最上面：一個遠門九張，一樣東西一張。還沒收到的只有那樣東西的影子
struct FarPostcards: View {
    var place: HomeView
    var cards: [FarCard]
    @Binding var picked: FarCard?
    @Environment(Store.self) private var store

    private static let side: CGFloat = 32 // domy-ignore: 插畫尺寸
    private let columns: [GridItem] = Array(repeating: GridItem(.flexible(), spacing: Sp.s2), count: 5)

    var body: some View {
        let items: [Keepsake] = Keepsake.allCases.filter { FarStories.story($0, at: place) != nil }
        VStack(alignment: .leading, spacing: Sp.s3) {
            SectionTitle("出遠門・\(FarStories.title(place))")
            LazyVGrid(columns: columns, spacing: Sp.s2) {
                ForEach(items, id: \.self) { item in
                    if let card = cards.first(where: { $0.place == place && $0.item == item }),
                       let spot = HomeSpot.find(card.story.spot) {
                        Button { picked = card } label: { art(card, spot) }
                            .buttonStyle(DomyPressStyle())
                            .accessibilityLabel("帶\(item.name)去，\(spot.name)")
                    } else {
                        tile { KeepsakeImage(item: item, side: FarPostcards.side, shadow: true) }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("還沒收到")
                    }
                }
            }
        }
    }

    private func art(_ card: FarCard, _ spot: HomeSpot) -> some View {
        let look: SlimeLook? = store.state.slimeProfile(card.habit, today: card.day)?.look
        return tile {
            GeometryReader { geo in
                PostcardArt(spot: spot, look: look, width: geo.size.width, ratio: 4.0 / 3.0, item: card.item)
            }
        }
    }

    private func tile<Art: View>(@ViewBuilder _ art: () -> Art) -> some View {
        Color.clear
            .aspectRatio(3.0 / 4.0, contentMode: .fit)
            .overlay { art() }
            .padding(Sp.s1)
            .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.sm, style: .continuous))
            .contentShape(Rectangle())
    }
}
