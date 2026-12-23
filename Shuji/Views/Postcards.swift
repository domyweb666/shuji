import SwiftUI

// 明信片（2026-12-23）：牠從窗外帶回來的。圖不另外存，用窗景圖裁一塊、把那天的牠畫上去。

/// 明信片上的畫。沒去過的不畫牠、整張變淡
struct PostcardArt: View {
    var spot: HomeSpot
    /// 那天的樣子；對不到是哪一隻就只有風景
    var look: SlimeLook?
    var width: CGFloat
    /// 高寬比：大張 3:4，牆上的小張 4:3
    var ratio: CGFloat = 0.75
    var visited: Bool = true
    /// 出遠門帶去的那樣，放在牠旁邊
    var item: Keepsake? = nil

    /// 裁圖的寬是窗景的幾成
    private static let crop: CGFloat = 0.56

    var body: some View {
        let height: CGFloat = width * ratio
        let picture = CGSize(width: width / PostcardArt.crop, height: width / PostcardArt.crop / CGFloat(FlingPath.aspect))
        let footX: CGFloat = CGFloat(spot.x) * picture.width
        let footY: CGFloat = CGFloat(spot.y) * picture.height
        // 牠偏一邊站，另一邊留風景
        let x: CGFloat = max(0, min(picture.width - width, footX - width * (spot.x < 0.5 ? 0.42 : 0.58)))
        let y: CGFloat = max(0, min(picture.height - height, footY - height * 0.66))
        ZStack(alignment: .topLeading) {
            Image("View-" + spot.view.rawValue)
                .resizable()
                .frame(width: picture.width, height: picture.height)
            if visited, let look {
                HomeGuestView(guest: HomeGuest(look: look, spot: spot), picture: picture, moving: false)
            }
            if visited, let item {
                let side: CGFloat = HomeThing.size * picture.width
                let gap: CGFloat = CGFloat(spot.size) * picture.width / 2 + side * 0.45
                KeepsakeImage(item: item, side: side)
                    .position(x: footX + (spot.x < 0.5 ? gap : -gap), y: footY - side / 2)
            }
        }
        .frame(width: picture.width, height: picture.height, alignment: .topLeading)
        .offset(x: -x, y: -y)
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
        .saturation(visited ? 1 : 0)
        .opacity(visited ? 1 : 0.3)
        .accessibilityHidden(true)
    }
}

/// 一張明信片：白邊、畫、那句話、在哪裡哪一天
struct PostcardFace: View {
    var spot: HomeSpot
    var habit: String
    var day: DayKey
    var line: String
    /// 「貝殼旁邊」，遠門多寫一個地名
    var place: String
    var item: Keepsake?
    @Environment(Store.self) private var store

    init(card: Postcard) {
        spot = card.spot
        habit = card.habit
        day = card.day
        line = card.spot.first
        place = card.spot.name
        item = nil
    }

    init(far card: FarCard, spot: HomeSpot) {
        self.spot = spot
        habit = card.habit
        day = card.day
        line = card.story.line
        place = "\(FarStories.title(card.place))，\(spot.name)"
        item = card.item
    }

    /// 畫最寬多少
    private static let widest: CGFloat = 300 // domy-ignore: 插畫尺寸

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            GeometryReader { geo in
                PostcardArt(spot: spot, look: store.state.slimeProfile(habit, today: day)?.look,
                            width: geo.size.width, item: item)
            }
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(line)
                    .domyType(Ty.title3)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(place)，\(day.long)")
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Sp.s1)
        }
        .padding(Sp.s3)
        .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.sm, style: .continuous))
        .domyShadow(DomyTokens.Elevation.level1)
        .frame(maxWidth: PostcardFace.widest + Sp.s3 * 2)
        .accessibilityElement(children: .combine)
    }
}

/// 牠帶回來的那張（隔天打開），或在牆上點開的
struct PostcardSheet: View {
    var card: Postcard
    /// 那裡撿到的東西；牆上點開的不寫
    var gift: Keepsake? = nil
    var onKeep: () -> Void

    var body: some View {
        SheetFrame {
            PostcardFace(card: card)
                .rotationEffect(.degrees(card.spot.tilt > 0 ? 1.5 : -1.5))
                .frame(maxWidth: .infinity)
                .padding(.vertical, Sp.s3)
            if let gift { GiftLine(item: gift) }
            DomyButton("收好") { onKeep() }
        }
    }
}

/// 一扇窗一排五格，沒去過的是淡淡的風景
struct PostcardRow: View {
    var view: HomeView
    var cards: [String: Postcard]
    @Binding var picked: Postcard?
    @Environment(Store.self) private var store

    var body: some View {
        HStack(spacing: Sp.s2) {
            ForEach(HomeSpot.of(view)) { spot in
                if let card = cards[spot.id] {
                    Button { picked = card } label: { cell(spot, card) }
                        .buttonStyle(DomyPressStyle())
                        .accessibilityLabel(spot.name)
                } else {
                    cell(spot, nil)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("還沒去過")
                }
            }
        }
    }

    private func cell(_ spot: HomeSpot, _ card: Postcard?) -> some View {
        let look: SlimeLook? = card.flatMap { store.state.slimeProfile($0.habit, today: $0.day)?.look }
        return GeometryReader { geo in
            PostcardArt(spot: spot, look: look, width: geo.size.width, ratio: 4.0 / 3.0, visited: card != nil)
        }
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .padding(Sp.s1)
        .background(Theme.sheetInner, in: RoundedRectangle(cornerRadius: Rd.sm, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// 農場最上面那一塊：最近去過的兩扇窗。一張都沒有就整塊不畫
struct FarmPostcards: View {
    @Environment(Store.self) private var store
    @State private var picked: Postcard? = nil

    var body: some View {
        let cards: [Postcard] = store.state.postcards(today: store.today)
        if !cards.isEmpty {
            let byID: [String: Postcard] = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            VStack(alignment: .leading, spacing: Sp.s3) {
                HStack(spacing: Sp.s3) {
                    SectionTitle("明信片")
                    Spacer(minLength: 0)
                    Button { store.route.append(.postcards) } label: {
                        Text("看全部 \(cards.count)／\(HomeSpot.all.count)")
                            .domyType(Ty.callout)
                            .monospacedDigit()
                            .foregroundStyle(Theme.strong)
                            .frame(minHeight: Sz.touch)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(DomyPressStyle())
                }
                VStack(spacing: Sp.s3) {
                    ForEach(FarmPostcards.recent(cards), id: \.self) { view in
                        PostcardRow(view: view, cards: byID, picked: $picked)
                    }
                }
                .padding(Sp.s4)
                .background(Theme.soft, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
            }
            .sheet(item: $picked) { card in
                PostcardSheet(card: card, onKeep: { picked = nil })
            }
        }
    }

    /// 最近收到明信片的兩扇窗，新的在前
    static func recent(_ cards: [Postcard]) -> [HomeView] {
        var out: [HomeView] = []
        for card in cards.reversed() where !out.contains(card.spot.view) { out.append(card.spot.view) }
        return Array(out.prefix(2))
    }
}

/// 全部的明信片：最上面是兩個遠門，下面十扇窗十排
struct PostcardsView: View {
    @Environment(Store.self) private var store
    @State private var picked: Postcard? = nil
    @State private var pickedFar: FarCard? = nil

    var body: some View {
        let cards: [Postcard] = store.state.postcards(today: store.today)
        let byID: [String: Postcard] = Dictionary(cards.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let far: [FarCard] = store.state.farCards(today: store.today)
        DomyScreen {
            ForEach(TripRule.places, id: \.self) { place in
                FarPostcards(place: place, cards: far, picked: $pickedFar)
            }
            ForEach(HomeView.allCases, id: \.self) { view in
                VStack(alignment: .leading, spacing: Sp.s3) {
                    SectionTitle(view.title)
                    PostcardRow(view: view, cards: byID, picked: $picked)
                }
            }
        }
        .navigationTitle("明信片")
        .sheet(item: $pickedFar) { card in
            FarCardSheet(card: card, onKeep: { pickedFar = nil })
        }
        .sheet(item: $picked) { card in
            PostcardSheet(card: card, onKeep: { picked = nil })
        }
    }
}
