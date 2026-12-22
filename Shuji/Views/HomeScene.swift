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
        case .yundao: return "窗外是雲上的島"
        case .xueye: return "窗外是雪地小屋"
        case .jingyu: return "窗外有一隻鯨魚"
        case .baobing: return "窗外是剉冰山"
        }
    }

    /// 這一週窗外是哪一扇：每週一換，照順序輪。只看日期，跟有沒有餵無關
    static func of(_ day: DayKey) -> HomeView {
        // dayNumber 0 是 1970-01-01（星期四），加 3 讓星期一當一週的頭
        let week: Int = Int((Double(day.dayNumber + 3) / 7).rounded(.down))
        let n: Int = allCases.count
        return allCases[((week % n) + n) % n]
    }
}

struct HomeScene: View {
    var day: DayKey
    /// 牠站的那條線（窗台面）離這一塊的頂多高
    var sky: CGFloat
    var width: CGFloat
    /// 有人在看：風鈴才晃
    var moving: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 窗台後緣在站的線上面多少、窗台多厚（後緣到前緣底）。前緣底正好接櫃面
    static let sillRise: CGFloat = 16 // domy-ignore: 插畫位置
    static let sillHeight: CGFloat = 53 // domy-ignore: 插畫尺寸
    /// 窗框最寬多少、木條多粗；矮到這個高度以下就不畫窗，只留牆
    private static let windowWidth: CGFloat = 480 // domy-ignore: 插畫尺寸
    private static let bar: CGFloat = 21 // domy-ignore: 插畫尺寸
    private static let windowMin: CGFloat = 110 // domy-ignore: 插畫尺寸
    /// 擺飾：寬、高寬比（圖的比例）
    private static let bell = CGSize(width: 44, height: 110) // domy-ignore: 插畫尺寸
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
            if sillTop + Sp.s1 >= HomeScene.windowMin {
                window(CGSize(width: min(HomeScene.windowWidth, width - Sp.s4 * 2), height: sillTop + Sp.s1))
            }
            Image("Home-Sill")
                .resizable()
                .frame(width: width, height: HomeScene.sillHeight)
                .padding(.top, max(0, sillTop))
            prop("Home-Candle", HomeScene.candle, x: Sp.s4 + HomeScene.candle.width / 2, foot: HomeScene.propFoot)
            prop("Home-Jar", HomeScene.jar, x: width - Sp.s4 - HomeScene.jar.width / 2, foot: HomeScene.propFoot)
            prop("Home-Cloth", HomeScene.cloth, x: width / 2, foot: HomeScene.clothFoot)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func prop(_ name: String, _ size: CGSize, x: CGFloat, foot: CGFloat) -> some View {
        Image(name)
            .resizable()
            .frame(width: size.width, height: size.height)
            .position(x: x, y: sky + foot - size.height / 2)
    }

    private func window(_ size: CGSize) -> some View {
        let bar: CGFloat = HomeScene.bar
        let caps = EdgeInsets(top: bar + Sp.s1, leading: bar + Sp.s1, bottom: bar + Sp.s1, trailing: bar + Sp.s1) // domy-ignore: 窗框九宮格的切線
        let hole = CGSize(width: size.width - bar * 2, height: size.height - bar * 2)
        return ZStack(alignment: .topTrailing) {
            Image("View-" + HomeView.of(day).rawValue)
                .resizable()
                .scaledToFill()
                .frame(width: hole.width, height: hole.height)
                .clipped()
            // 窗夠高才掛風鈴，不然會打到牠
            if hole.height >= HomeScene.bell.height * 1.6 { chime.padding(.trailing, Sp.s5) }
        }
        .frame(width: size.width, height: size.height)
        .overlay {
            Image("Home-Frame").resizable(capInsets: caps, resizingMode: .stretch)
        }
    }

    /// 風鈴繞著頂端慢慢晃
    private var chime: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !moving || reduceMotion)) { timeline in
            let t: Double = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            let sway: Double = !moving || reduceMotion ? 0 : 2.4 * sin(t * 2 * Double.pi / 4.5) * (0.6 + 0.4 * sin(t * 2 * Double.pi / 18))
            Image("Home-Bell")
                .resizable()
                .frame(width: HomeScene.bell.width, height: HomeScene.bell.height)
                .rotationEffect(.degrees(sway), anchor: .top)
        }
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
