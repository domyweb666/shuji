import SwiftUI

// 今天頁的家（2026-12-22）：牠住在窗台上。窗框、窗台、擺飾、十扇窗景都從捏捏史萊姆搬來
// （tools/slime/home_assets.py 切的，Assets.xcassets/Home）。每張圖有白天、夜晚兩版，系統切深色就換，這裡不判斷。
// 上半是牆和窗，下半是木櫃面，格子、圓盤、字放在櫃面上。

enum HomeView: String, CaseIterable {
    case daotian = "Daotian", yinghua = "Yinghua", shancheng = "Shancheng", haibian = "Haibian", yinxing = "Yinxing"
    case dingceng = "Dingceng", yundao = "Yundao", xueye = "Xueye", jingyu = "Jingyu", baobing = "Baobing"

    /// 讀屏念的
    var label: String {
        switch self {
        case .daotian: return "窗外是稻田"
        case .yinghua: return "窗外是河邊的櫻花"
        case .shancheng: return "窗外是山城"
        case .haibian: return "窗外是海邊"
        case .yinxing: return "窗外是銀杏路"
        case .dingceng: return "窗外是頂樓曬衣場"
        case .yundao: return "窗外是雲海"
        case .xueye: return "窗外是雪地小屋"
        case .jingyu: return "窗外有一隻鯨魚"
        case .baobing: return "窗外是雪山"
        }
    }

    /// 明信片那一頁的小標題
    var title: String {
        switch self {
        case .daotian: return "稻田"
        case .yinghua: return "河邊的櫻花"
        case .shancheng: return "山城"
        case .haibian: return "夏天的海"
        case .yinxing: return "銀杏路"
        case .dingceng: return "頂樓曬衣場"
        case .yundao: return "雲海"
        case .xueye: return "雪地小屋"
        case .jingyu: return "鯨魚經過"
        case .baobing: return "雪山"
        }
    }

    /// 這一週窗外是哪一扇：每週一換，照順序輪。只看日期，跟有沒有餵無關
    static func of(_ day: DayKey) -> HomeView {
        // dayNumber 0 是 1970-01-01（星期四），加 3 讓星期一當一週的頭
        let week: Int = Int((Double(day.dayNumber + 3) / 7).rounded(.down))
        let n: Int = allCases.count
        return allCases[((week % n) + n) % n]
    }

    /// 自己挑的那扇。只有完整版算數；沒挑、認不得的都是 nil
    static func picked(_ raw: String?, full: Bool) -> HomeView? {
        guard full, let raw else { return nil }
        return HomeView(rawValue: raw)
    }

    /// 今天畫哪一扇，只從這裡決定：牠今天已經出門了就照牠在的那扇（換風景明天生效）→ 自己挑的 → 每週輪的
    static func shown(_ day: DayKey, picked raw: String?, full: Bool, out: HomeSpot?) -> HomeView {
        if let out { return out.view }
        return picked(raw, full: full) ?? of(day)
    }
}

/// 畫風 1（2026-12-27）：十扇窗景已經換成低彩度的寫實繪景，圖本身不再壓彩度、不蓋灰藍（calm 關著）。
/// 窗外撿的東西和氣球還是糖果色的舊圖，照舊壓彩度（thingSaturation），才不會在新窗景上跳出來。
/// calm 改回 true 就是舊的過渡處理：窗景圖也壓彩度、再蓋一層灰藍
enum HomeTune {
    static let calm: Bool = false
    /// 壓彩度的時候留幾成
    static let keep: Double = 0.55
    /// 灰藍那層蓋多濃：白天、夜晚（顏色是 Theme.roomHaze，夜晚那個值本身就暗）
    static let hazeDay: Double = 0.16
    static let hazeNight: Double = 0.26

    /// 窗景圖套在 .saturation 上的值
    static var saturation: Double { calm ? keep : 1 }
    /// 窗外撿的東西、氣球套在 .saturation 上的值
    static var thingSaturation: Double { keep }
    static func haze(_ scheme: ColorScheme) -> Double {
        guard calm else { return 0 }
        return scheme == .dark ? hazeNight : hazeDay
    }
}

/// 在窗外玩的那一隻
struct HomeGuest: Identifiable {
    var look: SlimeLook
    var spot: HomeSpot
    var id: String { spot.id }
}

/// 窗戶擺在哪、窗景圖畫在哪（都是今天頁下半那一塊的座標）。
/// 平常窗景填滿窗洞、上下切掉一些；打開（可以彈出去）的時候窗戶照圖的比例變窄，從上到下幾乎整張都看得到
struct HomeWindow: Equatable {
    var frame: CGRect
    var hole: CGRect
    var picture: CGRect

    /// 打開的時候看得到圖的哪一段：頂上 5%、最底下 3% 切掉
    private static let top: CGFloat = 0.05
    private static let seen: CGFloat = 0.92
    /// 窗洞矮到這樣就不彈了，牠會小到看不見
    private static let flingMin: CGFloat = 120 // domy-ignore: 插畫尺寸
    /// 打開的時候窗戶最窄多少
    private static let narrowest: CGFloat = 160 // domy-ignore: 插畫尺寸

    var roomy: Bool { hole.height >= HomeWindow.flingMin }

    /// 太矮不畫窗就是 nil
    static func of(sky: CGFloat, width: CGFloat, open: Bool) -> HomeWindow? {
        let height: CGFloat = sky - HomeScene.sillRise + Sp.s1
        guard height >= HomeScene.windowMin else { return nil }
        let bar: CGFloat = HomeScene.bar
        let ratio: CGFloat = CGFloat(FlingPath.aspect)
        let holeHeight: CGFloat = height - bar * 2
        var holeWidth: CGFloat = min(HomeScene.windowWidth, width - Sp.s4 * 2) - bar * 2
        let pictureHeight: CGFloat
        if open {
            let whole: CGFloat = holeHeight / HomeWindow.seen
            holeWidth = min(holeWidth, max(HomeWindow.narrowest, whole * ratio))
            pictureHeight = max(whole, holeWidth / ratio)
        } else {
            pictureHeight = max(holeHeight, holeWidth / ratio)
        }
        let pictureWidth: CGFloat = pictureHeight * ratio
        let hole = CGRect(x: (width - holeWidth) / 2, y: bar, width: holeWidth, height: holeHeight)
        let over: CGFloat = pictureHeight - holeHeight
        let cut: CGFloat = open ? min(over, pictureHeight * HomeWindow.top) : over / 2
        let picture = CGRect(x: (width - pictureWidth) / 2, y: bar - cut, width: pictureWidth, height: pictureHeight)
        return HomeWindow(frame: hole.insetBy(dx: -bar, dy: -bar), hole: hole, picture: picture)
    }

    /// 風鈴畫多大（窗戶窄就跟著小）；窗洞太矮不掛
    var bell: CGSize? {
        // 2026-12-27 窗台清乾淨：RoomRule.sillChime 關著就不掛
        guard RoomRule.sillChime, hole.height >= HomeScene.bell.height * 1.6 else { return nil }
        let scale: CGFloat = min(1, hole.width / 328)
        return CGSize(width: HomeScene.bell.width * scale, height: HomeScene.bell.height * scale)
    }

    /// 飛的時候風鈴的玻璃球在哪
    var bellSpot: FlingPath.Bell? {
        guard let bell else { return nil }
        let x: CGFloat = hole.maxX - Sp.s5 - bell.width / 2
        let y: CGFloat = hole.minY + bell.height * 0.32
        return FlingPath.Bell(x: Double((x - picture.minX) / picture.width), y: Double((y - picture.minY) / picture.height),
                              reach: Double(bell.width * 0.4 / picture.width))
    }

    /// 圖上的一點在哪
    func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: picture.minX + CGFloat(x) * picture.width, y: picture.minY + CGFloat(y) * picture.height)
    }
}

struct HomeScene: View {
    /// 窗外是哪一扇（Store.homeView）
    var view: HomeView
    /// 牠站的那條線（窗台面）離這一塊的頂多高
    var sky: CGFloat
    var width: CGFloat
    /// 有人在看：風鈴才晃
    var moving: Bool
    /// 窗戶打開：可以彈出去，或牠在外面
    var open: Bool = false
    var guests: [HomeGuest] = []
    /// 飛的時候撞到風鈴是哪一刻
    var bellHit: Date? = nil
    /// 窗外還沒撿的東西、氣球停著沒（TripViews.swift）
    var things: [HomeThing] = []
    var balloon: Bool = false
    /// 墊布畫成原本的幾倍（矮窗時牠小，墊布跟著小，TodayStage 給；別處不給就是原尺寸）
    var clothScale: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    /// 窗台後緣在站的線上面多少、窗台多厚（後緣到前緣底）。前緣底正好接櫃面
    static let sillRise: CGFloat = 16 // domy-ignore: 插畫位置
    static let sillHeight: CGFloat = 53 // domy-ignore: 插畫尺寸
    /// 窗框最寬多少、木條多粗；矮到這個高度以下就不畫窗，只留牆
    static let windowWidth: CGFloat = 480 // domy-ignore: 插畫尺寸
    static let bar: CGFloat = 21 // domy-ignore: 插畫尺寸
    static let windowMin: CGFloat = 110 // domy-ignore: 插畫尺寸
    /// 關著的窗格：中間直的、橫的各多粗；橫的在窗洞的幾成高（矮窗往下移，才不會整條躲在便條後面）
    private static let mullion: CGFloat = 12 // domy-ignore: 插畫尺寸
    private static let transom: CGFloat = 7 // domy-ignore: 插畫尺寸
    private static let transomAt: CGFloat = 0.4
    private static let transomAtShort: CGFloat = 0.55
    private static let shortHole: CGFloat = 300 // domy-ignore: 插畫尺寸
    /// 擺飾：寬、高寬比（圖的比例）
    static let bell = CGSize(width: 44, height: 110) // domy-ignore: 插畫尺寸
    private static let candle = CGSize(width: 50, height: 52) // domy-ignore: 插畫尺寸
    private static let jar = CGSize(width: 52, height: 63) // domy-ignore: 插畫尺寸
    private static let cloth = CGSize(width: 210, height: 92) // domy-ignore: 插畫尺寸
    /// 站的線往下多少是擺飾的底、墊布的底
    private static let propFoot: CGFloat = 8 // domy-ignore: 插畫位置
    private static let clothFoot: CGFloat = 20 // domy-ignore: 插畫位置

    var body: some View {
        let sillTop: CGFloat = sky - HomeScene.sillRise
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                Color.clear.frame(height: max(0, sillTop + HomeScene.sillHeight - 1))
                Image("Home-Front").resizable()
            }
            // 窗框底邊塞到窗台後面一點，接縫才不會露出牆
            if let place: HomeWindow = HomeWindow.of(sky: sky, width: width, open: open) {
                window(place)
            }
            Image("Home-Sill")
                .resizable()
                .frame(width: width, height: HomeScene.sillHeight)
                .padding(.top, max(0, sillTop))
            // 2026-12-27 窗台清乾淨：蠟燭看 RoomRule.sillCandle，關著不畫
            if RoomRule.sillCandle {
                prop("Home-Candle", HomeScene.candle, x: Sp.s4 + HomeScene.candle.width / 2, foot: HomeScene.propFoot)
            }
            // 地瓜罐也收了（RoomRule.sillJar）：地瓜當場餵，長到哪看木櫃上的成長條
            if RoomRule.sillJar {
                prop("Home-Jar", HomeScene.jar, x: width - Sp.s4 - HomeScene.jar.width / 2, foot: HomeScene.propFoot)
            }
            prop("Home-Cloth", cloth, x: width / 2, foot: HomeScene.clothFoot)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 窗戶打開的時候墊布小一點，才不會擋到窗景下面的落腳處
    private var cloth: CGSize {
        let scale: CGFloat = (open ? 0.76 : 1) * clothScale
        return CGSize(width: HomeScene.cloth.width * scale, height: HomeScene.cloth.height * scale)
    }

    private func prop(_ name: String, _ size: CGSize, x: CGFloat, foot: CGFloat) -> some View {
        Image(name)
            .resizable()
            .frame(width: size.width, height: size.height)
            .position(x: x, y: sky + foot - size.height / 2)
    }

    private func window(_ place: HomeWindow) -> some View {
        let bar: CGFloat = HomeScene.bar
        let caps = EdgeInsets(top: bar + Sp.s1, leading: bar + Sp.s1, bottom: bar + Sp.s1, trailing: bar + Sp.s1) // domy-ignore: 窗框九宮格的切線
        let hole: CGRect = place.hole
        let picture: CGRect = place.picture
        return ZStack(alignment: .topLeading) {
            Image("View-" + view.rawValue)
                .resizable()
                .saturation(HomeTune.saturation)
                .frame(width: picture.width, height: picture.height)
            ForEach(things) { thing in
                let side: CGFloat = HomeThing.size * picture.width
                KeepsakeImage(item: thing.item, side: side)
                    .saturation(HomeTune.thingSaturation)
                    .brightness(dim)
                    .position(x: CGFloat(thing.spot.x) * picture.width, y: CGFloat(thing.spot.y) * picture.height - side / 2)
            }
            // 灰藍蓋在窗景和撿的東西上面、牠的下面：出去玩的那一隻不跟著變灰
            Theme.roomHaze
                .opacity(HomeTune.haze(scheme))
                .frame(width: picture.width, height: picture.height)
            ForEach(guests) { guest in
                HomeGuestView(guest: guest, picture: picture.size, moving: moving)
                    .transition(.identity)
            }
        }
        .frame(width: picture.width, height: picture.height, alignment: .topLeading)
        .offset(x: picture.minX - hole.minX, y: picture.minY - hole.minY)
        .frame(width: hole.width, height: hole.height, alignment: .topLeading)
        .overlay(alignment: .topLeading) {
            if balloon { parked(place.balloon(view, open: open), hole: hole) }
        }
        .overlay {
            if !open { panes(hole.size).transition(.opacity) }
        }
        .clipped()
        .overlay(alignment: .topTrailing) {
            // 窗夠高才掛風鈴，不然會打到牠
            if let bell = place.bell { chime(bell).padding(.trailing, Sp.s5) }
        }
        .frame(width: place.frame.width, height: place.frame.height)
        .overlay {
            Image("Home-Frame").resizable(capInsets: caps, resizingMode: .stretch)
        }
    }

    /// 關著的窗：一層淡淡的玻璃、一直一橫的窗格（窗把手就裝在直的那根上）
    private func panes(_ size: CGSize) -> some View {
        let at: CGFloat = size.height < HomeScene.shortHole ? HomeScene.transomAtShort : HomeScene.transomAt
        return ZStack {
            Theme.roomGlass
            paneBar(CGSize(width: size.width, height: HomeScene.transom))
                .position(x: size.width / 2, y: size.height * at)
            paneBar(CGSize(width: HomeScene.mullion, height: size.height))
                .position(x: size.width / 2, y: size.height / 2)
        }
        .frame(width: size.width, height: size.height)
    }

    /// 一根窗格：右下一道影子，跟窗外的景分開
    private func paneBar(_ size: CGSize) -> some View {
        Theme.roomMullion
            .frame(width: size.width, height: size.height)
            .shadow(color: Theme.roomEdge.opacity(0.35), radius: 1, x: 1, y: 1)
    }

    /// 晚上窗外的東西暗一點
    private var dim: Double { scheme == .dark ? -0.18 : 0 }

    /// 停在窗外的氣球，慢慢浮
    private func parked(_ at: CGRect, hole: CGRect) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !moving || reduceMotion)) { timeline in
            let t: Double = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            let bob: CGFloat = !moving || reduceMotion ? 0 : CGFloat(3 * sin(t * 2 * Double.pi / 5))
            Image("Trip-balloon")
                .resizable()
                .frame(width: at.width, height: at.height)
                .saturation(HomeTune.thingSaturation)
                .brightness(dim)
                .offset(x: at.minX - hole.minX, y: at.minY - hole.minY + bob)
        }
    }

    /// 風鈴繞著頂端慢慢晃；被撞到就大晃幾下
    private func chime(_ size: CGSize) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / (bellHit == nil ? 20 : 60), paused: !moving || reduceMotion)) { timeline in
            let t: Double = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            let sway: Double = !moving || reduceMotion ? 0 : 2.4 * sin(t * 2 * Double.pi / 4.5) * (0.6 + 0.4 * sin(t * 2 * Double.pi / 18))
            let knocked: Double = bellHit.map { max(0, timeline.date.timeIntervalSince($0)) } ?? 99
            let swing: Double = reduceMotion ? 0 : 26 * exp(-knocked * 0.9) * sin(knocked * 6)
            Image("Home-Bell")
                .resizable()
                .frame(width: size.width, height: size.height)
                .rotationEffect(.degrees(sway + swing), anchor: .top)
        }
    }
}

/// 窗景裡的一隻：腳踩在落腳處。每一隻畫起來一樣大，不看長到哪一級
struct HomeGuestView: View {
    var guest: HomeGuest
    /// 整張窗景圖畫多大
    var picture: CGSize
    var moving: Bool

    var body: some View {
        let look: SlimeLook = guest.look
        let spot: HomeSpot = guest.spot
        let width: CGFloat = CGFloat(spot.size) * picture.width / SlimeView.bodyScale(look.stage)
        let foot = CGFloat(SlimeShape.of(look.kind).bottom)
        let height: CGFloat = SlimeView.height(look.kind, width: width)
        SlimeView(look: look, width: width, asleep: spot.face == .shut, moving: moving)
            .environment(\.slimeMood, spot.face == .happy ? .happy : (spot.face == .squeeze ? .squeeze : nil))
            .rotationEffect(.degrees(spot.tilt), anchor: UnitPoint(x: 0.5, y: foot))
            .position(x: CGFloat(spot.x) * picture.width, y: CGFloat(spot.y) * picture.height + height * (0.5 - foot))
    }
}

// MARK: - 牠的表情

/// 一時的表情，蓋過睜眼、打盹。照捏捏史萊姆的眼睛
enum SlimeMood: Equatable {
    /// 瞇眼笑：吃到地瓜、捏完放開
    case happy
    /// 擠成 > <：被捏著
    case squeeze
}

private struct SlimeMoodKey: EnvironmentKey {
    static let defaultValue: SlimeMood? = nil
}

extension EnvironmentValues {
    var slimeMood: SlimeMood? {
        get { self[SlimeMoodKey.self] }
        set { self[SlimeMoodKey.self] = newValue }
    }
}
