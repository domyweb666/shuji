import SwiftUI

// 「房間三面牆」窗台那面牆的元件（docs/房間三面牆-規格.md 第六節；實際簽名在第十節）：
// 地瓜罐 JellyJar、蠟燭 SillCandle、窗把手 WindowLatch、抽屜面板 CabinetDrawer、貼紙小櫃門 StickerDoor。
// 都只有外觀；CabinetDrawer、StickerDoor 是按鈕，自帶名字「設定」「成就貼紙」。
// 2026-12-27 排法 A：抽屜面板與櫃門不在窗台的木櫃上了，搬到架子牆地板上的矮櫃（ShelfWallParts.swift 的 ShelfLowCabinet）。

/// 銅件：窗把手、抽屜把手、櫃門把手共用的一段銅條（深棕描邊，底下可以有一道硬影）
struct RoomBrassBar: View {
    var size: CGSize
    var edge: Bool = false

    var body: some View {
        Capsule()
            .fill(Theme.roomBrass)
            .overlay(Capsule().strokeBorder(Theme.roomLine, lineWidth: RoomSize.brassEdge))
            .frame(width: size.width, height: size.height)
            .woodEdge(edge)
            .accessibilityHidden(true)
    }
}

// MARK: 地瓜罐

/// 地瓜罐裡的地瓜：這週做了幾天就幾顆（0…7），七顆各有固定的位置，從罐底往上疊。
/// 預設只畫地瓜，蓋在 HomeScene 畫的那個罐子上（size 給罐子的大小，RoomSize.jar）；jar: true 連罐子一起畫（單獨擺的時候）。
/// 純裝飾，名字與點擊由用的人加。型別名沿用舊的（原本裝果凍）。用法：`JellyJar(drops: 3, size: RoomSize.jar)`
struct JellyJar: View {
    var drops: Int
    var size: CGSize = RoomSize.jar
    var jar: Bool = false

    /// 七顆的中心在罐子的哪裡（寬高的比例），照畫板 sill() 的 spots：先鋪底三顆，再兩顆，最上面兩顆
    private static let spots: [CGPoint] = [
        CGPoint(x: 0.302, y: 0.769), CGPoint(x: 0.526, y: 0.798), CGPoint(x: 0.733, y: 0.755),
        CGPoint(x: 0.405, y: 0.612), CGPoint(x: 0.629, y: 0.626),
        CGPoint(x: 0.509, y: 0.469), CGPoint(x: 0.319, y: 0.469),
    ]

    var body: some View {
        let count: Int = min(JellyJar.spots.count, max(0, drops))
        // 地瓜是長的，比原本的果凍寬一點，疊在一起才像一罐
        let side: CGFloat = size.width * RoomSize.jarDrop * 1.6
        ZStack {
            if jar {
                Image("Home-Jar")
                    .resizable()
                    .frame(width: size.width, height: size.height)
            }
            ForEach(0..<count, id: \.self) { i in
                FeedPotato(size: side, open: true)
                    .rotationEffect(.degrees(i % 2 == 0 ? -8 : 12))
                    .position(x: JellyJar.spots[i].x * size.width, y: JellyJar.spots[i].y * size.height)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}

// MARK: 蠟燭

/// 蠟燭的火與熄掉的樣子。
/// - 預設（image: false）蓋在 HomeScene 畫的蠟燭上，size 給蠟燭的大小（RoomSize.candle）：
///   亮著：淺色加火焰與光暈，深色不加（夜版圖本來就畫著火）。沒亮：淺色不加，深色蓋一層暗的（照蠟燭的形狀）。
/// - image: true 連蠟燭一起畫（單獨擺的時候）：沒亮的深色版會真的去飽和、壓暗。
/// 純裝飾，名字與點擊由用的人加。用法：`SillCandle(lit: candle.isLit, size: RoomSize.candle)`
struct SillCandle: View {
    var lit: Bool
    var size: CGSize = RoomSize.candle
    var image: Bool = false
    @Environment(\.colorScheme) private var scheme

    /// 沒亮的夜晚：壓暗多少
    private static let dim: Double = 0.45

    var body: some View {
        let dark: Bool = scheme == .dark
        ZStack {
            if image {
                Image("Home-Candle")
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .saturation(dark && !lit ? 0.2 : 1)
                    .brightness(dark && !lit ? -0.18 : 0)
            } else if dark && !lit {
                Theme.shadow.opacity(SillCandle.dim)
                    .frame(width: size.width, height: size.height)
                    .mask {
                        Image("Home-Candle")
                            .resizable()
                            .frame(width: size.width, height: size.height)
                    }
            }
            if lit && !dark {
                flame
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }

    /// 光暈與火焰：在蠟燭頂上（位置是蠟燭寬高的比例，照畫板 sill(lit:)）
    private var flame: some View {
        let glow: CGFloat = size.width * 0.96
        let width: CGFloat = size.width * 0.21
        let height: CGFloat = size.width * 0.33
        return ZStack {
            Circle()
                .fill(Theme.roomGlow.opacity(0.38))
                .frame(width: glow, height: glow)
                .position(x: size.width * 0.5, y: size.height * 0.24)
            Ellipse()
                .fill(Theme.roomFlame)
                .frame(width: width, height: height)
                .position(x: size.width * 0.49, y: size.height * 0.23)
            Ellipse()
                .fill(Theme.roomFlameCore)
                .frame(width: width * 0.6, height: height * 0.45)
                .position(x: size.width * 0.49, y: size.height * 0.23 + height * 0.22)
        }
    }
}

// MARK: 窗把手

/// 窗把手：一段直的銅條，佔 44×44（平常裝在窗中間那根直的窗格上，矮窗裝在右邊窗框上；位置由 TodayStage 算）。
/// ready: true（今天做了、窗可以開）外面多一圈 cream 環，右邊一張紙色小籤「開窗」（小籤畫在 44 的框外，不佔位子）。
/// tagAbove: true 小籤改放在上面、靠右對齊，下面是罐子（把手在右邊窗框上的時候）。
/// 純裝飾：整扇窗是用的人包的一顆按鈕「窗戶」。用法：`WindowLatch(ready: canOpen).position(把手的中心)`
struct WindowLatch: View {
    var ready: Bool
    var tagAbove: Bool = false

    var body: some View {
        ZStack {
            if ready {
                Circle()
                    .fill(Theme.paper.opacity(0.35))
                    .overlay(Circle().strokeBorder(Theme.cream, lineWidth: RoomSize.latchRing))
            }
            RoomBrassBar(size: RoomSize.latchBar, edge: true)
        }
        .frame(width: RoomSize.latch, height: RoomSize.latch)
        .overlay(alignment: .leading) {
            if ready && !tagAbove {
                tag.offset(x: RoomSize.latch + RoomSize.latchGap)
            }
        }
        .overlay(alignment: .topTrailing) {
            if ready && tagAbove {
                tag.offset(y: -(RoomSize.latchTag + Sp.s1))
            }
        }
        .accessibilityHidden(true)
    }

    private var tag: some View {
        Text("開窗")
            .font(Ty.subheadline.font.weight(.semibold))
            .foregroundStyle(Theme.strong)
            .lineLimit(1)
            .padding(.horizontal, Sp.s3)
            .frame(height: RoomSize.latchTag)
            .background { Capsule().fill(Theme.paper).domyShadow(DomyTokens.Elevation.level1) }
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: 抽屜面板

/// 抽屜面板：一格細框、一支銅把手，下面寫「設定」，畫在木頭上。高 52，寬度撐滿給的位子（架子牆的矮櫃給 `RoomSize.lowDrawer`）。
/// 自己是按鈕，讀屏名字「設定」。用法：`CabinetDrawer { store.route = [.settings] }`
struct CabinetDrawer: View {
    var action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        Button(action: action) {
            VStack(spacing: Sp.s1) {
                RoomBrassBar(size: RoomSize.drawerPull, edge: true)
                Text("設定")
                    .font(Ty.caption.font.weight(.semibold))
                    .foregroundStyle(Theme.cream)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    // 面板高度固定，字級封頂
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
            }
            .frame(maxWidth: .infinity)
            .frame(height: RoomSize.drawer)
            .background(Theme.cream.opacity(0.07), in: shape)
            .overlay(shape.strokeBorder(Theme.roomEdge.opacity(0.5), lineWidth: RoomSize.cabinetLine))
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("設定")
    }
}

// MARK: 貼紙小櫃門

/// 一扇小櫃門，門上貼著拿到的成就貼紙：slots 張、每張 36，各歪一個固定的角度，右邊一支銅把手。畫在木頭上。
/// 高 52，寬照張數算（`StickerDoor.width(slots:)`，3 張是 128、2 張是 92）。
/// ids 給 `RoomRule.doorStickers(unlocked:limit:)`；沒拿到的位子空著。
/// 整個是一顆按鈕，讀屏名字「成就貼紙」。用法：`StickerDoor(ids: ids, slots: 3) { store.route = [.achievements] }`
struct StickerDoor: View {
    var ids: [String]
    var slots: Int
    var action: () -> Void

    init(ids: [String], slots: Int = RoomRule.shelfDoorSlots, action: @escaping () -> Void) {
        self.ids = ids
        self.slots = slots
        self.action = action
    }

    /// 每個位子歪幾度
    private static let tilts: [Double] = [-7, 5, -3]

    /// 這扇門多寬：貼紙幾張，加把手與左右的邊
    static func width(slots: Int) -> CGFloat {
        let count: CGFloat = CGFloat(max(0, slots))
        return count * RoomSize.stickerSmall + RoomSize.doorPull.width + RoomSize.doorPad * 2
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        let count: Int = max(0, slots)
        Button(action: action) {
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { i in
                    slot(i)
                }
                RoomBrassBar(size: RoomSize.doorPull)
            }
            .padding(.horizontal, RoomSize.doorPad)
            .frame(width: StickerDoor.width(slots: count), height: RoomSize.drawer)
            .background(Theme.cream.opacity(0.05), in: shape)
            .overlay(shape.strokeBorder(Theme.roomEdge.opacity(0.5), lineWidth: RoomSize.cabinetLine))
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("成就貼紙")
    }

    @ViewBuilder private func slot(_ n: Int) -> some View {
        if n < ids.count {
            StickerArt(id: ids[n])
                .frame(width: RoomSize.stickerSmall, height: RoomSize.stickerSmall)
                .rotationEffect(.degrees(StickerDoor.tilts[n % StickerDoor.tilts.count]))
        } else {
            Color.clear
                .frame(width: RoomSize.stickerSmall, height: RoomSize.stickerSmall)
        }
    }
}
