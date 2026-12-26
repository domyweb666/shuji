import SwiftUI

// 「房間三面牆」窗台那面牆的元件（docs/房間三面牆-規格.md 第六節；實際簽名在第十節）：
// 果凍罐 JellyJar、蠟燭 SillCandle、窗把手 WindowLatch、抽屜面板 CabinetDrawer、櫃門貼紙 StickerDoors。
// 都只有外觀；CabinetDrawer、StickerDoors 是按鈕，自帶名字「抽屜」「成就貼紙」。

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

// MARK: 果凍罐

/// 果凍罐裡的果凍：這週做了幾天就幾滴（0…7），七滴各有固定的位置，從罐底往上疊。
/// 預設只畫果凍，蓋在 HomeScene 畫的那個罐子上（size 給罐子的大小，RoomSize.jar）；jar: true 連罐子一起畫（單獨擺的時候）。
/// color 給這隻的殼色 `SlimeShape.of(kind).shell`，edge 給牠的墨色。純裝飾，名字與點擊由用的人加。
/// 用法：`JellyJar(drops: 3, color: shell, edge: ink, size: RoomSize.jar)`
struct JellyJar: View {
    var drops: Int
    var color: Color
    var edge: Color? = nil
    var size: CGSize = RoomSize.jar
    var jar: Bool = false

    /// 七滴的中心在罐子的哪裡（寬高的比例），照畫板 sill() 的 spots：先鋪底三滴，再兩滴，最上面兩滴
    private static let spots: [CGPoint] = [
        CGPoint(x: 0.302, y: 0.769), CGPoint(x: 0.526, y: 0.798), CGPoint(x: 0.733, y: 0.755),
        CGPoint(x: 0.405, y: 0.612), CGPoint(x: 0.629, y: 0.626),
        CGPoint(x: 0.509, y: 0.469), CGPoint(x: 0.319, y: 0.469),
    ]

    var body: some View {
        let count: Int = min(JellyJar.spots.count, max(0, drops))
        let side: CGFloat = size.width * RoomSize.jarDrop
        ZStack {
            if jar {
                Image("Home-Jar")
                    .resizable()
                    .frame(width: size.width, height: size.height)
            }
            ForEach(0..<count, id: \.self) { i in
                JellyDrop(color: color, size: side, edge: edge)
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
/// tagBelow: true 小籤改掛在下面、靠右對齊（把手在右邊窗框上的時候）。
/// 純裝飾：整扇窗是用的人包的一顆按鈕「窗戶」。用法：`WindowLatch(ready: canOpen).position(把手的中心)`
struct WindowLatch: View {
    var ready: Bool
    var tagBelow: Bool = false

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
            if ready && !tagBelow {
                tag.offset(x: RoomSize.latch + RoomSize.latchGap)
            }
        }
        .overlay(alignment: .topTrailing) {
            if ready && tagBelow {
                tag.offset(y: RoomSize.latch + Sp.s1)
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

/// 木櫃上的抽屜面板：一格細框、正中間一支銅把手。高 52，寬度撐滿給的位子（`RoomLayout.drawer`）。
/// 自己是按鈕，讀屏名字「抽屜」。用法：`CabinetDrawer { RoomState.shared.drawerOpen = true }`
struct CabinetDrawer: View {
    var action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        Button(action: action) {
            RoomBrassBar(size: RoomSize.drawerPull, edge: true)
                .frame(maxWidth: .infinity)
                .frame(height: RoomSize.drawer)
                .background(Theme.cream.opacity(0.07), in: shape)
                .overlay(shape.strokeBorder(Theme.roomEdge.opacity(0.5), lineWidth: RoomSize.cabinetLine))
                .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("抽屜")
    }
}

// MARK: 櫃門貼紙

/// 木櫃的兩扇門，門上貼著拿到的成就貼紙：每扇 3 張、每張 44，各歪一個固定的角度。高 65，寬度撐滿給的位子（`RoomLayout.doors`）。
/// ids 給 `RoomRule.doorStickers(unlocked:)`（最多 6 個，前 3 個貼左門）；沒拿到的位子空著。
/// 整個是一顆按鈕，讀屏名字「成就貼紙」。用法：`StickerDoors(ids: ids) { store.route = [.achievements] }`
struct StickerDoors: View {
    var ids: [String]
    var action: () -> Void

    init(ids: [String], action: @escaping () -> Void) {
        self.ids = ids
        self.action = action
    }

    /// 一扇門貼幾張、每個位子歪幾度
    private static let perDoor: Int = 3
    private static let tilts: [Double] = [-7, 5, -3, 6, -4, 3]

    var body: some View {
        Button(action: action) {
            HStack(spacing: Sp.s3) {
                door(0)
                door(1)
            }
            .frame(height: RoomSize.doors)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("成就貼紙")
    }

    /// 第幾扇門（0 左、1 右）：把手在兩扇門中間那一側
    private func door(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        let left: Bool = index == 0
        return HStack(spacing: 0) {
            if !left { RoomBrassBar(size: RoomSize.doorPull) }
            ForEach(0..<StickerDoors.perDoor, id: \.self) { i in
                slot(index * StickerDoors.perDoor + i)
            }
            if left { RoomBrassBar(size: RoomSize.doorPull) }
        }
        .padding(.horizontal, RoomSize.doorPad)
        .frame(maxWidth: .infinity)
        .frame(height: RoomSize.doors)
        .background(Theme.cream.opacity(0.05), in: shape)
        .overlay(shape.strokeBorder(Theme.roomEdge.opacity(0.5), lineWidth: RoomSize.cabinetLine))
    }

    @ViewBuilder private func slot(_ n: Int) -> some View {
        if n < ids.count {
            StickerArt(id: ids[n])
                .frame(width: RoomSize.sticker, height: RoomSize.sticker)
                .rotationEffect(.degrees(StickerDoors.tilts[n % StickerDoors.tilts.count]))
                .frame(maxWidth: .infinity)
        } else {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: RoomSize.sticker)
        }
    }
}
