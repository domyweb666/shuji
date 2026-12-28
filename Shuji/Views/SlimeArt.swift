import SwiftUI

// 史萊姆的長相（docs/史萊姆-規格.md）。身體是圖（Assets 的 Slime-<id>，沉穩色、沒有腮紅，tools/slime/calm.py 做的），眼睛、花紋、配件、草帽、蛋由這裡畫。
// 座標單位一律是「身體寬的 1/100」，原點在身體那張圖的左上角；樣子先在網頁草稿調好再搬過來。

/// 插畫用的顏色。只有這個檔用，介面不准拿
private enum SlimeInk {
    // 2026-12-27 畫風 1「收斂可愛」：全部降彩。改之前的色碼寫在每行後面，要改回來照抄
    // 時段的光
    static let morning = Theme.hex(0xC98A74) // domy-ignore: 插畫色，原 FF8E72
    static let day = Theme.hex(0xD4B66A) // domy-ignore: 插畫色，原 FFC531
    static let night = Theme.hex(0x5A6C9C) // domy-ignore: 插畫色，原 4A68E0
    // 回來那天頭上開的那一朵
    static let petal = Theme.hex(0xB98F94) // domy-ignore: 插畫色，原 F59DBB
    static let core = Theme.hex(0xC7AE6E) // domy-ignore: 插畫色，原 FFD35C
    // 小芽
    static let stem = Theme.hex(0x5F7A4E) // domy-ignore: 插畫色，原 5E9A3C
    static let leafLeft = Theme.hex(0x7F9A6A) // domy-ignore: 插畫色，原 7CC25A
    static let leafRight = Theme.hex(0x6B8A58) // domy-ignore: 插畫色，原 5FAE45
    // 小旗子
    static let pole = Theme.hex(0x8A6A4C) // domy-ignore: 插畫色，原 B58456
    static let flag = Theme.hex(0xB5694F) // domy-ignore: 插畫色，原 F2805F
    static let knob = Theme.hex(0xC9AE6B) // domy-ignore: 插畫色，原 FFD36A
    // 鉛筆
    static let eraser = Theme.hex(0xB98A8F) // domy-ignore: 插畫色，原 F29AAE
    static let metal = Theme.hex(0xB4B8BE) // domy-ignore: 插畫色，原 C9CED6
    static let pencil = Theme.hex(0xC9A24E) // domy-ignore: 插畫色，原 F9BE3C
    static let pencilDark = Theme.hex(0xAD873A) // domy-ignore: 插畫色，原 E79F24
    static let wood = Theme.hex(0xDCCBAE) // domy-ignore: 插畫色，原 F6DDB8
    static let lead = Theme.hex(0x2E2A28) // domy-ignore: 插畫色，原 4A3B36
    // 草帽
    static let brimUnder = Theme.hex(0xA8875A) // domy-ignore: 插畫色，原 C9903F
    static let brim = Theme.hex(0xCDB282) // domy-ignore: 插畫色，原 EBC073
    static let strawLight = Theme.hex(0xDCC79A) // domy-ignore: 插畫色，原 F8DA98
    static let strawDark = Theme.hex(0xBFA272) // domy-ignore: 插畫色，原 E2B162
    static let weave = Theme.hex(0x8E6F42) // domy-ignore: 插畫色，原 B0762C
    static let ribbon = Theme.hex(0x6B5560) // domy-ignore: 插畫色，原 8B5A71
    // 影子
    static let shade = Theme.hex(0x46281C) // domy-ignore: 插畫色
}

/// 2026-12-27 畫風 1「收斂可愛」調的幾個數字，都集中在這裡。要改回原本的樣子：照每行後面的「原」改
private enum SlimeTune {
    /// 時段的光最濃多少（原 0.62）
    static let lightFade: Double = 0.3
    /// 眼睛的半寬、半高乘多少（原 1）
    static let eyeScale: Double = 0.8
    /// 眼睛的線（閉眼、表情）粗細乘多少（原 1）
    static let eyeLine: Double = 0.9
    /// 越熟眼睛越大，滿了大多少（原 0.14）
    static let eyeGrow: Double = 0.07
    /// 眼睛裡那顆亮點，半徑是眼睛半寬的幾成（原 0.34）
    static let glint: Double = 0.3
    /// 熟過半之後右下多一顆小亮點（原 true）
    static let secondGlint: Bool = false
    /// 身上的花紋畫成花（原 true）；false 就是素的小圓斑
    static let flowerMarks: Bool = false
    /// 小圓斑的半徑（身體寬的 1/100）和透明度
    static let markRadius: Double = 3.4
    static let markFade: Double = 0.85
}

/// 一隻的尺寸和顏色。眼睛位置、R、眼睛大小照規格的表；位置都是圖寬高的比例
/// 改這張表（眼睛位置、圖檔）要同步改 ShujiWidget/WidgetSlime.swift，小工具自己那份圖（ShujiWidget/Assets.xcassets）也要重新複製
struct SlimeShape {
    /// 圖高／圖寬
    let ratio: Double
    let eyes: [CGPoint]
    let eyeSize: Double
    /// 身體半徑占圖寬多少
    let radius: Double
    /// 身體下緣
    let bottom: Double
    /// 頭頂：配件、草帽放這裡；headTurn 是度數
    let head: CGPoint
    let headTurn: Double
    let ink: Color
    // 蛋殼、斑點、亮面
    let shell: Color
    let spot: Color
    let lite: Color
    /// 六個花紋（現在畫成小圓斑）放哪，避開眼睛、花崗岩的黑點
    let flowers: [CGPoint]

    private static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    static func of(_ kind: SlimeKind) -> SlimeShape {
        switch kind {
        case .honey: return honey
        case .mint: return mint
        case .taro: return taro
        case .peach: return peach
        case .xiancao: return xiancao
        case .diedou: return diedou
        case .qishui: return qishui
        case .buding: return buding
        case .tangyuan: return tangyuan
        case .zhennai: return zhennai
        }
    }

    private static let honey = SlimeShape(
        ratio: 804.0 / 904, eyes: [p(0.373, 0.515), p(0.622, 0.515)], eyeSize: 1, radius: 0.470, bottom: 0.971,
        head: p(0.60, 0.035), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0xBDA66D), spot: Theme.hex(0x9A8451), lite: Theme.hex(0xD9CFA6), // domy-ignore: 插畫色
        flowers: [p(0.82, 0.74), p(0.20, 0.72), p(0.50, 0.85), p(0.62, 0.26), p(0.40, 0.29), p(0.80, 0.35)])

    private static let mint = SlimeShape(
        ratio: 768.0 / 954, eyes: [p(0.298, 0.526), p(0.547, 0.494)], eyeSize: 0.95, radius: 0.445, bottom: 0.970,
        head: p(0.44, 0.035), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0x81A094), spot: Theme.hex(0x657F75), lite: Theme.hex(0xB5CBC4), // domy-ignore: 插畫色
        flowers: [p(0.79, 0.72), p(0.22, 0.76), p(0.48, 0.86), p(0.46, 0.28), p(0.25, 0.30), p(0.70, 0.30)])

    private static let taro = SlimeShape(
        ratio: 770.0 / 950, eyes: [p(0.334, 0.529), p(0.573, 0.516)], eyeSize: 0.88, radius: 0.447, bottom: 0.970,
        head: p(0.40, 0.035), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0x736B88), spot: Theme.hex(0x595270), lite: Theme.hex(0xAFA9BE), // domy-ignore: 插畫色
        flowers: [p(0.79, 0.76), p(0.21, 0.76), p(0.50, 0.86), p(0.46, 0.29), p(0.24, 0.29), p(0.68, 0.32)])

    private static let peach = SlimeShape(
        ratio: 790.0 / 974, eyes: [p(0.367, 0.499), p(0.604, 0.506)], eyeSize: 1.1, radius: 0.436, bottom: 0.971,
        head: p(0.41, 0.04), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0x9E7376), spot: Theme.hex(0x80595C), lite: Theme.hex(0xC9B0B3), // domy-ignore: 插畫色
        flowers: [p(0.82, 0.74), p(0.34, 0.80), p(0.58, 0.86), p(0.48, 0.29), p(0.25, 0.28), p(0.72, 0.31)])

    private static let xiancao = SlimeShape(
        ratio: 844.0 / 930, eyes: [p(0.409, 0.494), p(0.658, 0.482)], eyeSize: 0.8, radius: 0.456, bottom: 0.973,
        head: p(0.46, 0.14), headTurn: -3, ink: Theme.hex(0xE9E2D4), // domy-ignore: 插畫色
        shell: Theme.hex(0x56504B), spot: Theme.hex(0x8A847E), lite: Theme.hex(0x726B65), // domy-ignore: 插畫色
        flowers: [p(0.79, 0.70), p(0.30, 0.75), p(0.55, 0.86), p(0.82, 0.25), p(0.22, 0.32), p(0.54, 0.30)])

    private static let tangyuan = SlimeShape(
        ratio: 844.0 / 800, eyes: [p(0.361, 0.529), p(0.603, 0.564)], eyeSize: 1.15, radius: 0.489, bottom: 0.975,
        head: p(0.33, 0.04), headTurn: 4, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0xEFECE9), spot: Theme.hex(0xA39F9B), lite: Theme.hex(0xFAF9F7), // domy-ignore: 插畫色
        flowers: [p(0.80, 0.76), p(0.20, 0.76), p(0.50, 0.89), p(0.46, 0.28), p(0.30, 0.32), p(0.72, 0.40)])

    private static let diedou = SlimeShape(
        ratio: 806.0 / 952, eyes: [p(0.453, 0.515), p(0.694, 0.529)], eyeSize: 0.9, radius: 0.446, bottom: 0.971,
        head: p(0.60, 0.035), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0x58668C), spot: Theme.hex(0x414E70), lite: Theme.hex(0x8B9BBD), // domy-ignore: 插畫色
        flowers: [p(0.83, 0.74), p(0.19, 0.72), p(0.50, 0.85), p(0.62, 0.26), p(0.42, 0.29), p(0.82, 0.36)])

    private static let qishui = SlimeShape(
        ratio: 760.0 / 966, eyes: [p(0.444, 0.502), p(0.686, 0.503)], eyeSize: 1, radius: 0.439, bottom: 0.970,
        head: p(0.42, 0.035), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0xAFCAD1), spot: Theme.hex(0x86A3AC), lite: Theme.hex(0xD3E3E5), // domy-ignore: 插畫色
        flowers: [p(0.82, 0.76), p(0.31, 0.78), p(0.57, 0.86), p(0.46, 0.30), p(0.24, 0.29), p(0.70, 0.31)])

    private static let buding = SlimeShape(
        ratio: 786.0 / 936, eyes: [p(0.359, 0.462), p(0.596, 0.479)], eyeSize: 1.1, radius: 0.453, bottom: 0.971,
        head: p(0.50, 0.04), headTurn: 0, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0xD1C593), spot: Theme.hex(0x9B7659), lite: Theme.hex(0xE6E1BF), // domy-ignore: 插畫色
        flowers: [p(0.74, 0.74), p(0.22, 0.74), p(0.48, 0.84), p(0.60, 0.16), p(0.34, 0.17), p(0.80, 0.31)])

    private static let zhennai = SlimeShape(
        ratio: 832.0 / 886, eyes: [p(0.340, 0.522), p(0.591, 0.521)], eyeSize: 1, radius: 0.479, bottom: 0.972,
        head: p(0.36, 0.04), headTurn: 4, ink: Theme.hex(0x14161C), // domy-ignore: 插畫色
        shell: Theme.hex(0xA48E77), spot: Theme.hex(0x3A2A20), lite: Theme.hex(0xC9BFAB), // domy-ignore: 插畫色
        flowers: [p(0.84, 0.63), p(0.17, 0.65), p(0.56, 0.27), p(0.34, 0.28), p(0.76, 0.33), p(0.18, 0.36)])
}

// MARK: - 一隻史萊姆

/// 佔的位子是成體那麼大（寬 width、高照那隻的比例），小的站在同一條底線上。
/// 頭上的配件、草帽會超出位子上緣，最多 width × headroom，擺的時候自己留
struct SlimeView: View {
    var look: SlimeLook
    var width: CGFloat
    /// 打盹：眼睛彎彎閉著，呼吸慢一點
    var asleep: Bool = false
    /// 沒人在看就給 false
    var moving: Bool = true
    /// 頭上開一朵花（回來那一節）
    var bloom: Bool = false
    /// 換裝頁的試穿：沒買完整版也照 look.outfit 畫。其他地方不給，沒買、退款的人就不畫穿戴
    var tryOn: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.slimeMood) private var mood
    /// 先停在靜止的樣子（窗台那隻換成物理那一層的時候）
    @Environment(\.slimeHush) private var hush
    /// 從什麼時候開始慢慢動回來。平常是很久以前（照常動）；停著的時候是很久以後（一點都不動）
    @State private var easeFrom: Date = Date.distantPast

    /// 配件、草帽、穿戴的帽子最多高出位子多少（寬的倍數）。
    /// 穿戴的帽子都畫在這個高度裡（.uiux/外觀與佈置-2026-12-25/穿戴.py，最高的離帽緣 25.3 個單位）
    static let headroom: CGFloat = 0.24
    /// 只有呼吸的、會跳的各多久畫一次
    private static let calm: Double = 1.0 / 20
    private static let lively: Double = 1.0 / 30

    static func height(_ kind: SlimeKind, width: CGFloat) -> CGFloat {
        width * CGFloat(SlimeShape.of(kind).ratio)
    }

    /// 高矮不一：照寬給，太高的縮到剛好這麼高
    static func fitted(_ kind: SlimeKind, width: CGFloat, height: CGFloat) -> CGFloat {
        min(width, height / CGFloat(SlimeShape.of(kind).ratio))
    }

    /// 嘴大概在位子裡的哪裡（點，原點在位子左上角）。今天頁按滿之後地瓜飛到這裡
    static func mouth(_ look: SlimeLook, width: CGFloat) -> CGPoint {
        let p = SlimeDraw.mouth(look, shape: SlimeShape.of(look.kind))
        return CGPoint(x: p.x / 100 * width, y: p.y / 100 * width)
    }

    /// 這個體型畫成位子的幾倍（幼體、少年比位子小，腳站在同一條底線上）
    static func bodyScale(_ stage: SlimeStage) -> CGFloat { SlimeDraw.scale(stage) }

    /// 位子裡的一點（寬、高的比例）照體型縮到牠身上之後在哪（點，原點在位子左上角）。
    /// 動作的泡泡、身上的泥點用
    static func spot(_ unit: CGPoint, look: SlimeLook, width: CGFloat) -> CGPoint {
        let shape: SlimeShape = SlimeShape.of(look.kind)
        let s: CGFloat = SlimeDraw.scale(look.stage)
        let height: CGFloat = width * CGFloat(shape.ratio)
        let floor: CGFloat = height * CGFloat(shape.bottom)
        return CGPoint(x: width / 2 + (unit.x - 0.5) * width * s, y: floor + (unit.y * height - floor) * s)
    }

    /// 讀屏念的：「紫水晶，少年」
    static func label(_ look: SlimeLook) -> String { "\(look.kind.name)，\(look.stage.label)" }

    /// 沒看著、減少動態、省電模式、進背景都不動
    private var still: Bool {
        !moving || reduceMotion || scenePhase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// 偶爾跳一下的才需要 30fps，只有呼吸 20 就夠
    private var interval: Double { look.traits.contains(.quick) ? SlimeView.lively : SlimeView.calm }

    /// 真的要畫的樣子：穿戴只留完整版能用、目錄裡有的；沒買、退款就整組拿掉（存檔裡的不動）
    private func dressed(full: Bool) -> SlimeLook {
        var out: SlimeLook = look
        out.outfit = look.worn(full: full)
        return out
    }

    var body: some View {
        let look: SlimeLook = dressed(full: tryOn || Purchases.shared.can(.outfit))
        let frozen: Bool = still || hush
        return TimelineView(.animation(minimumInterval: interval, paused: frozen)) { timeline in
            let pose = frozen
                ? SlimePose.rest
                : SlimePose.at(timeline.date, look: look, asleep: asleep)
                    .eased(SlimePose.wake(timeline.date, since: easeFrom))
            SlimeFigure(look: look, width: width, asleep: asleep, blink: pose.blink, dark: scheme == .dark, mood: mood)
                .equatable()
                .overlay { headFlower(look) }
                .rotationEffect(.degrees(pose.tilt), anchor: .bottom)
                .scaleEffect(x: CGFloat(pose.wide), y: CGFloat(pose.tall), anchor: .bottom)
                .offset(y: -CGFloat(pose.lift) * width)
        }
        .frame(width: width, height: SlimeView.height(look.kind, width: width))
        // 停住的那一刻先記成「還沒開始」，放開之後才從靜止的樣子慢慢動回來，中間不會跳一下
        .onChange(of: hush) { _, quiet in
            easeFrom = quiet ? Date.distantFuture : Date()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SlimeView.label(look))
        .accessibilityAddTraits(.isImage)
    }

    /// 回來那天頭上的花：等藤上的花打開才跟著開，收掉時不等
    private func headFlower(_ look: SlimeLook) -> some View {
        let shape = SlimeShape.of(look.kind)
        let size = width * 0.24 * SlimeDraw.scale(look.stage)
        let spot = SlimeDraw.headFlower(look, shape: shape)
        let x = spot.x / 100 * width
        let y = spot.y / 100 * width
        let opening: Animation = bloom ? Feel.open.delay(FeelMath.bloomDelay) : Feel.change
        return SlimeFlowerMark()
            .frame(width: size, height: size)
            .scaleEffect(bloom ? 1 : 0.01)
            .opacity(bloom ? 1 : 0)
            .animation(reduceMotion ? nil : opening, value: bloom)
            .position(x: x, y: y)
    }
}

/// 待機的樣子：底部不動，慢慢呼吸；跳得快的偶爾小跳一下；蛋輕輕晃
struct SlimePose: Equatable {
    var wide: Double = 1
    var tall: Double = 1
    /// 離地多少（寬的倍數）
    var lift: Double = 0
    /// 歪幾度
    var tilt: Double = 0
    var blink: Bool = false

    static let rest = SlimePose()

    /// 停住之後多久動回原本的幅度（秒）
    private static let wakeSeconds: Double = 0.8

    /// 從 since 開始算，現在動回幾成（0 到 1，頭尾放慢）
    static func wake(_ date: Date, since: Date) -> Double {
        let u: Double = max(0, min(1, date.timeIntervalSince(since) / wakeSeconds))
        return u * u * (3 - 2 * u)
    }

    /// 動的幅度打幾折：0 就是靜止的樣子，1 照原本
    func eased(_ k: Double) -> SlimePose {
        guard k < 1 else { return self }
        var out: SlimePose = self
        out.wide = 1 + (wide - 1) * k
        out.tall = 1 + (tall - 1) * k
        out.lift = lift * k
        out.tilt = tilt * k
        return out
    }

    private static let breath: Double = 4
    private static let sleepBreath: Double = 6
    private static let hopEvery: Double = 10
    private static let blinkEvery: Double = 5

    static func at(_ date: Date, look: SlimeLook, asleep: Bool) -> SlimePose {
        // 每隻錯開一點，不要整排一起呼吸。3600 是上面每個週期的倍數，繞回來不會跳
        let order = Double(SlimeKind.allCases.firstIndex(of: look.kind) ?? 0)
        let t = (date.timeIntervalSinceReferenceDate + order * 1.3).truncatingRemainder(dividingBy: 3600)
        var pose = SlimePose()

        if look.stage == .egg {
            // 大部分時間不動，隔一陣子左右晃兩下
            let s = t.truncatingRemainder(dividingBy: 6)
            if s < 1.2 { pose.tilt = 2.4 * sin(s / 1.2 * 4 * Double.pi) * (1 - s / 1.2) }
            return pose
        }

        let cycle = asleep ? sleepBreath : breath
        let k = (1 - cos(t / cycle * 2 * Double.pi)) / 2
        pose.tall = 1 + 0.03 * k
        pose.wide = 1 - 0.012 * k
        if asleep { return pose }

        pose.blink = t.truncatingRemainder(dividingBy: blinkEvery) < 0.14
        if look.traits.contains(.quick) { pose.hop(t.truncatingRemainder(dividingBy: hopEvery)) }
        return pose
    }

    /// 先蹲、跳起來、落地壓一下，不到一秒
    private mutating func hop(_ s: Double) {
        if s < 0.22 {
            squash(0.07 * sin(s / 0.22 * Double.pi))
        } else if s < 0.6 {
            let up = sin((s - 0.22) / 0.38 * Double.pi)
            lift = 0.08 * up
            squash(-0.04 * up)
        } else if s < 0.9 {
            squash(0.06 * sin((s - 0.6) / 0.3 * Double.pi))
        }
    }

    private mutating func squash(_ a: Double) {
        tall *= 1 - a
        wide *= 1 + a * 0.7
    }
}

// MARK: 先停著

private struct SlimeHushKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    /// 窗台那隻換成物理那一層的時候給 true：SlimeView 先停在靜止的樣子（不呼吸、不跳），放開之後慢慢動回來
    var slimeHush: Bool {
        get { self[SlimeHushKey.self] }
        set { self[SlimeHushKey.self] = newValue }
    }
}

// MARK: - 畫

/// 不會動的那一層：呼吸只變形，這裡的輸入沒變就不重畫
private struct SlimeFigure: View, Equatable {
    var look: SlimeLook
    var width: CGFloat
    var asleep: Bool
    var blink: Bool
    var dark: Bool
    var mood: SlimeMood?

    private var shape: SlimeShape { SlimeShape.of(look.kind) }
    private var height: CGFloat { width * CGFloat(shape.ratio) }
    /// 多米 2026-12-27：顏色一律飽和，不再跟著「沒那麼自動」變淡。
    /// 要改回來：把 fadeFloor 改回 0.45（原本是 0.45 + 0.55 * ease）
    private static let fadeFloor: Double = 1
    private var saturation: Double {
        let ease: Double = min(1, max(0, look.ease))
        return SlimeFigure.fadeFloor + (1 - SlimeFigure.fadeFloor) * ease
    }

    var body: some View {
        layers
            .frame(width: width, height: height)
            .scaleEffect(SlimeDraw.scale(look.stage), anchor: UnitPoint(x: 0.5, y: shape.bottom))
    }

    @ViewBuilder
    private var layers: some View {
        if look.stage == .egg {
            Canvas { ctx, _ in
                var g = ctx
                g.scaleBy(x: width / 100, y: width / 100)
                SlimeDraw.egg(&g, shape: shape, light: SlimeDraw.light(look))
            }
            .saturation(saturation)
            .modifier(SlimeHalo(width: width, dark: dark))
        } else {
            jelly
                .saturation(saturation)
                .modifier(SlimeHalo(width: width, dark: dark))
                .overlay { details }
        }
    }

    private var picture: some View {
        Image("Slime-\(look.kind.rawValue)")
            .resizable()
            .interpolation(.high)
    }

    /// 身體加上方一層淡光，光只落在身體裡
    private var jelly: some View {
        picture.overlay {
            if let light = SlimeDraw.light(look) {
                LinearGradient(colors: [light.opacity(SlimeTune.lightFade), light.opacity(0)],
                               startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.48))
                    .mask { picture }
            }
        }
    }

    /// 花、眼睛、配件。畫布四周多留一截，草帽和旗子才不會被切掉
    private var details: some View {
        let pad = width * 0.5
        return Canvas { ctx, _ in
            var g = ctx
            g.translateBy(x: pad, y: pad)
            g.scaleBy(x: width / 100, y: width / 100)
            SlimeDraw.details(g, look: look, shape: shape, asleep: asleep, blink: blink, mood: mood)
        }
        .padding(-pad)
        .allowsHitTesting(false)
    }
}

/// 大理石在白卡上、黑曜石在深色底上都要看得到邊：淺色墊淡淡的影子，深色透一圈微光
private struct SlimeHalo: ViewModifier {
    var width: CGFloat
    var dark: Bool

    func body(content: Content) -> some View {
        let unit = width / 100
        content.shadow(color: dark ? Color.white.opacity(0.32) : SlimeInk.shade.opacity(0.26),
                       radius: unit * (dark ? 1.6 : 2.4), x: 0, y: dark ? 0 : unit * 1.1)
    }
}

/// 一朵小花，塞滿給的框
private struct SlimeFlowerMark: View {
    var body: some View {
        Canvas { ctx, size in
            let r = Double(min(size.width, size.height)) / 2 / 1.15
            SlimeDraw.flower(ctx, at: CGPoint(x: size.width / 2, y: size.height / 2), r: r, turn: -0.2)
        }
    }
}

/// 每一筆怎麼畫。角度是弧度
private enum SlimeDraw {
    static func scale(_ stage: SlimeStage) -> CGFloat {
        switch stage {
        case .baby: return 0.62
        case .teen: return 0.8
        case .egg, .adult, .graduate: return 1
        }
    }

    /// 時段的光。沒有這個基因是 nil
    static func light(_ look: SlimeLook) -> Color? {
        guard let time = look.traits.first(where: { $0.gene == .time }) else { return nil }
        switch time {
        case .morning: return SlimeInk.morning
        case .night: return SlimeInk.night
        default: return SlimeInk.day
        }
    }

    private static func place(_ look: SlimeLook) -> SlimeTrait? {
        look.traits.first(where: { $0.gene == .place })
    }

    private static func flowerCount(_ look: SlimeLook) -> Int {
        for trait in look.traits {
            if case .flowers(let n) = trait { return n }
        }
        return 0
    }

    /// 頭上那朵花的中心（1/100 寬，已經算進體型）。有配件、戴著帽子或頭上的小東西就讓到左邊一點
    static func headFlower(_ look: SlimeLook, shape: SlimeShape) -> CGPoint {
        let s = Double(scale(look.stage))
        let floor = shape.ratio * 100 * shape.bottom
        if look.stage == .egg { return CGPoint(x: 50, y: floor - eggTall) }
        let busy: Bool = place(look) != nil || (look.outfit?.onTop ?? false)
        let side: Double = busy ? -13 : 0
        let x = Double(shape.head.x) * 100 + side
        let y = Double(shape.head.y) * shape.ratio * 100 - (side == 0 ? 2 : -2)
        return CGPoint(x: 50 + (x - 50) * s, y: floor + (y - floor) * s)
    }

    /// 嘴大概在哪（1/100 寬，已經算進體型）：兩眼中間往下一點。牠沒有畫嘴，這裡只是給地瓜一個落點。
    /// 蛋就是蛋的正中間
    static func mouth(_ look: SlimeLook, shape: SlimeShape) -> CGPoint {
        let floor = shape.ratio * 100 * shape.bottom
        if look.stage == .egg { return CGPoint(x: 50, y: floor - eggTall * 0.5) }
        let s = Double(scale(look.stage))
        let count = Double(max(1, shape.eyes.count))
        let ex: Double = shape.eyes.reduce(0.0) { $0 + Double($1.x) } / count
        let ey: Double = shape.eyes.reduce(0.0) { $0 + Double($1.y) } / count
        let x = ex * 100
        let y = (ey + 0.09) * shape.ratio * 100
        return CGPoint(x: 50 + (x - 50) * s, y: floor + (y - floor) * s)
    }

    static func details(_ gc: GraphicsContext, look: SlimeLook, shape: SlimeShape, asleep: Bool, blink: Bool,
                        mood: SlimeMood?) {
        let h = shape.ratio * 100
        let turns: [Double] = [0.2, -0.3, 0.1, 0.4, -0.2, 0.5]
        // 小圓斑大小錯開一點，才不像印上去的
        let sizes: [Double] = [1, 0.82, 0.92, 0.76, 0.96, 0.8]
        // 比身體亮一階；大理石本來就是白的，改用比身體暗一階的灰
        let markColor: Color = look.kind == .tangyuan ? shape.spot.opacity(0.5) : shape.lite.opacity(SlimeTune.markFade)
        for i in 0..<min(flowerCount(look), shape.flowers.count) {
            let p = shape.flowers[i]
            let center = CGPoint(x: p.x * 100, y: p.y * CGFloat(h))
            if SlimeTune.flowerMarks {
                flower(gc, at: center, r: 6.4, turn: turns[i % turns.count])
            } else {
                let r: Double = SlimeTune.markRadius * sizes[i % sizes.count]
                gc.fill(oval(Double(center.x), Double(center.y), r, r * 0.92, turn: turns[i % turns.count]),
                        with: .color(markColor))
            }
        }

        eyes(gc, look: look, shape: shape, asleep: asleep, blink: blink, mood: mood)

        // 穿戴（完整版第 4 項）。疊的順序：眼睛 → 臉上 → 地點配件 → 頭上的小東西與帽子。
        // look.outfit 進來之前 SlimeView 已經濾過（沒買的是 nil）。擺法要跟 .uiux/外觀與佈置-2026-12-25/穿戴.py 的 slime() 一樣
        let wear: SlimeOutfit? = look.outfit
        if let name: String = Wardrobe.image(wear?.face, slot: .face, light: Wardrobe.lightInk(look.kind)) {
            faceWear(gc, name, shape: shape)
        }
        let hatName: String? = Wardrobe.image(wear?.hat, slot: .hat)
        let headName: String? = Wardrobe.image(wear?.head, slot: .head)

        var top = gc
        top.translateBy(x: shape.head.x * 100, y: shape.head.y * CGFloat(h) + 1.2)
        top.rotate(by: .degrees(shape.headTurn))
        // 畢業的沒選帽子就照舊戴草帽；選了帽子，草帽換掉
        let hatted: Bool = hatName != nil || look.stage == .graduate
        guard hatted else {
            let spot: SlimeTrait? = place(look)
            if let spot { accessory(top, spot) }
            if let headName {
                var g = top
                if spot != nil {
                    // 頭上已經有小芽、小旗、鉛筆：往右讓一點、縮一點
                    g.translateBy(x: 12, y: 2.2)
                    g.rotate(by: .degrees(14))
                    g.scaleBy(x: 0.85, y: 0.85)
                }
                wearImage(g, headName)
            }
            return
        }
        // 戴帽子（畢業的草帽或選的那一頂）：配件改插在帽子右邊
        top.translateBy(x: 0, y: 2.4)
        top.rotate(by: .radians(-0.07))
        if let spot = place(look) {
            let pen = spot == .work
            var side = top
            side.translateBy(x: pen ? 17 : 15, y: pen ? -9 : -5)
            side.rotate(by: .radians(pen ? 0.5 : 0.42))
            side.scaleBy(x: 0.86, y: 0.86)
            accessory(side, spot)
        }
        if let hatName {
            wearImage(top, hatName)
        } else {
            hat(top)
        }
        // 頭上的小東西別在帽子左邊
        if let headName {
            var pin = top
            pin.translateBy(x: -12.5, y: -8)
            pin.rotate(by: .degrees(-18))
            pin.scaleBy(x: 0.72, y: 0.72)
            wearImage(pin, headName)
        }
    }

    // MARK: 穿戴

    /// 一件穿戴的圖：畫布 80×80 個單位，原點在正中間（帽子是帽緣中心、頭上的是頭頂、臉上的是兩眼中點）
    private static func wearImage(_ gc: GraphicsContext, _ name: String) {
        let side: Double = Wardrobe.canvas
        gc.draw(Image(name), in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
    }

    /// 臉上的小東西：放在兩眼中點，照兩眼的連線轉，大小照眼距
    private static func faceWear(_ gc: GraphicsContext, _ name: String, shape: SlimeShape) {
        guard shape.eyes.count >= 2 else { return }
        let h: Double = shape.ratio * 100
        let ax: Double = Double(shape.eyes[0].x) * 100
        let ay: Double = Double(shape.eyes[0].y) * h
        let bx: Double = Double(shape.eyes[1].x) * 100
        let by: Double = Double(shape.eyes[1].y) * h
        let gap: Double = ((bx - ax) * (bx - ax) + (by - ay) * (by - ay)).squareRoot()
        guard gap > 1 else { return }
        let k: CGFloat = CGFloat(gap / Wardrobe.faceGap)
        var g = gc
        g.translateBy(x: CGFloat((ax + bx) / 2), y: CGFloat((ay + by) / 2))
        g.rotate(by: .radians(atan2(by - ay, bx - ax)))
        g.scaleBy(x: k, y: k)
        wearImage(g, name)
    }

    // MARK: 眼睛

    /// 大小照捏捏史萊姆：半寬 S×0.056、半高 S×0.080、線寬 S×0.034，再乘 SlimeTune 的縮小倍數
    private static func eyes(_ gc: GraphicsContext, look: SlimeLook, shape: SlimeShape, asleep: Bool, blink: Bool,
                             mood: SlimeMood?) {
        // 越熟眼睛越大一點（捏捏史萊姆養成版的熟度外觀），滿了大多少看 SlimeTune.eyeGrow
        let known: Double = min(1, max(0, look.ease))
        let s: Double = shape.radius * 100 * shape.eyeSize * 1.35 * (1 + SlimeTune.eyeGrow * known)
        let hw: Double = s * 0.056 * SlimeTune.eyeScale
        let hh: Double = s * 0.080 * SlimeTune.eyeScale
        let lineWidth: CGFloat = CGFloat(s * 0.034 * SlimeTune.eyeLine)
        let line = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
        // 還不自動的時候眼皮垂一點，滿了全開
        let open = look.ease < 0.97 ? 0.70 + 0.22 * max(0, look.ease) : 1
        for eye in shape.eyes {
            var g = gc
            g.translateBy(x: eye.x * 100, y: eye.y * CGFloat(shape.ratio * 100))
            if let mood {
                g.stroke(moodLine(mood, hw: hw, hh: hh, left: eye.x == shape.eyes.first?.x), with: .color(shape.ink),
                         style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                continue
            }
            if asleep || blink {
                var lid = Path()
                lid.move(to: pt(-hw * 1.35, -hh * 0.1))
                lid.addQuadCurve(to: pt(hw * 1.35, -hh * 0.1), control: pt(0, hh * (asleep ? 1.05 : 0.5)))
                g.stroke(lid, with: .color(shape.ink), style: line)
                continue
            }
            let drop = 2 * hh * (1 - open)
            var ball = g
            if drop > 0.01 {
                // 眼皮的弧比眼睛平，睏睏的、不兇
                ball.clip(to: Path(CGRect(x: -hw * 3, y: -hh * 3 + drop, width: hw * 6, height: hh * 6)))
                ball.clip(to: oval(0, hh * 0.5 + drop, hw * 1.5, hh * 1.5))
            }
            ball.fill(oval(0, 0, hw, hh), with: .color(shape.ink))
            let dot: Double = hw * SlimeTune.glint * (drop > 0.01 ? 0.8 : 1)
            g.fill(oval(-hw * 0.32, -hh * 0.4 + drop * 0.75, dot, dot), with: .color(Color.white.opacity(0.92)))
            // 熟到一半以後，右下多一顆小亮點（SlimeTune.secondGlint 關掉了）
            let second: Double = SlimeTune.secondGlint ? min(1, max(0, known * 2 - 1)) : 0
            if second > 0.01 {
                g.fill(oval(hw * 0.34, hh * 0.4, hw * 0.21, hw * 0.21), with: .color(Color.white.opacity(0.92 * second)))
            }
        }
    }

    /// 瞇眼笑的彎、擠起來的 > <
    private static func moodLine(_ mood: SlimeMood, hw: Double, hh: Double, left: Bool) -> Path {
        var line = Path()
        switch mood {
        case .happy:
            line.move(to: pt(-hw * 1.1, hh * 0.2))
            line.addQuadCurve(to: pt(hw * 1.1, hh * 0.2), control: pt(0, -hh * 1.1))
        case .squeeze:
            let a: Double = left ? 1 : -1
            line.move(to: pt(-a * hw * 0.9, -hh * 0.55))
            line.addLine(to: pt(a * hw * 0.8, 0))
            line.addLine(to: pt(-a * hw * 0.9, hh * 0.55))
        }
        return line
    }

    // MARK: 花和配件

    /// 五瓣小花，外面一圈白，落在哪個顏色的身上都看得到。現在只有回來那天頭上開的那一朵用；身上的花紋改畫小圓斑
    static func flower(_ gc: GraphicsContext, at p: CGPoint, r: Double, turn: Double) {
        var g = gc
        g.translateBy(x: p.x, y: p.y)
        g.rotate(by: .radians(turn))
        petals(g, r: r, pad: r * 0.15, color: Color.white.opacity(0.7))
        petals(g, r: r, pad: 0, color: SlimeInk.petal)
        g.fill(oval(0, 0, r * 0.3, r * 0.3), with: .color(SlimeInk.core))
    }

    private static func petals(_ gc: GraphicsContext, r: Double, pad: Double, color: Color) {
        for k in 0..<5 {
            var g = gc
            g.rotate(by: .radians(Double(k) * 2 * Double.pi / 5))
            g.fill(oval(0, -r * 0.56, r * 0.36 + pad, r * 0.46 + pad), with: .color(color))
        }
    }

    private static func accessory(_ gc: GraphicsContext, _ place: SlimeTrait) {
        switch place {
        case .road: flag(gc)
        case .work: pencil(gc)
        default: sprout(gc)
        }
    }

    /// 小芽：莖底在原點
    private static func sprout(_ gc: GraphicsContext) {
        var stem = Path()
        stem.move(to: pt(0, 1))
        stem.addQuadCurve(to: pt(0.4, -9), control: pt(-0.6, -5))
        gc.stroke(stem, with: .color(SlimeInk.stem), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        leaf(gc, side: -1, color: SlimeInk.leafLeft)
        leaf(gc, side: 1, color: SlimeInk.leafRight)
    }

    private static func leaf(_ gc: GraphicsContext, side s: Double, color: Color) {
        let x = 0.3
        let y = -8.6
        var blade = Path()
        blade.move(to: pt(x, y))
        blade.addCurve(to: pt(x + s * 13, y - 7.4), control1: pt(x + s * 1.5, y - 7), control2: pt(x + s * 8, y - 10))
        blade.addCurve(to: pt(x, y), control1: pt(x + s * 13, y - 1.5), control2: pt(x + s * 6, y + 2.4))
        blade.closeSubpath()
        gc.fill(blade, with: .color(color))
        var rib = Path()
        rib.move(to: pt(x + s * 2.6, y - 1.6))
        rib.addQuadCurve(to: pt(x + s * 9.4, y - 5.6), control: pt(x + s * 6, y - 3.2))
        gc.stroke(rib, with: .color(Color.white.opacity(0.5)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
    }

    /// 小旗子：桿底在原點
    private static func flag(_ gc: GraphicsContext) {
        var pole = Path()
        pole.move(to: pt(0, 1))
        pole.addLine(to: pt(0, -20))
        gc.stroke(pole, with: .color(SlimeInk.pole), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        var cloth = Path()
        cloth.move(to: pt(1, -19.6))
        cloth.addCurve(to: pt(14.4, -18.4), control1: pt(5, -21.6), control2: pt(8, -17.6))
        cloth.addQuadCurve(to: pt(15, -16.8), control: pt(16, -18.2))
        cloth.addCurve(to: pt(14.6, -10.8), control1: pt(13, -14.6), control2: pt(13.4, -13))
        cloth.addQuadCurve(to: pt(13.4, -9.6), control: pt(15, -9.4))
        cloth.addCurve(to: pt(1, -10.4), control1: pt(8.6, -9.6), control2: pt(5.4, -12.4))
        cloth.closeSubpath()
        gc.fill(cloth, with: .color(SlimeInk.flag))
        gc.fill(oval(5, -17.4, 2.6, 1, turn: 0.1), with: .color(Color.white.opacity(0.35)))
        gc.fill(oval(0, -21, 2, 2), with: .color(SlimeInk.knob))
    }

    /// 鉛筆：斜插著，筆尖朝下
    private static func pencil(_ gc: GraphicsContext) {
        var g = gc
        g.rotate(by: .radians(-0.96))
        g.translateBy(x: -9, y: -5)
        g.fill(bar(19, -2.8, 4.6, 5.6, round: 2), with: .color(SlimeInk.eraser))
        g.fill(bar(17, -2.8, 3, 5.6, round: 0.4), with: .color(SlimeInk.metal))
        g.fill(bar(3, -2.8, 14.6, 5.6, round: 0.6), with: .color(SlimeInk.pencil))
        g.fill(bar(3, -0.2, 14.6, 3, round: 0.6), with: .color(SlimeInk.pencilDark))
        var tip = Path()
        tip.move(to: pt(3.4, -2.8))
        tip.addLine(to: pt(-2, -0.7))
        tip.addQuadCurve(to: pt(-2, 0.7), control: pt(-3, 0))
        tip.addLine(to: pt(3.4, 2.8))
        tip.closeSubpath()
        g.fill(tip, with: .color(SlimeInk.wood))
        g.fill(oval(-1.9, 0, 1.15, 0.95), with: .color(SlimeInk.lead))
    }

    /// 草帽：帽緣中心在原點
    private static func hat(_ gc: GraphicsContext) {
        let weave = GraphicsContext.Shading.color(SlimeInk.weave.opacity(0.36))
        gc.fill(oval(0, 4.2, 27, 5), with: .color(SlimeInk.shade.opacity(0.16)))
        gc.fill(oval(0, 1.5, 33, 7.6), with: .color(SlimeInk.brimUnder))
        gc.fill(oval(0, 0, 33, 7.2), with: .color(SlimeInk.brim))
        gc.stroke(oval(0, -0.4, 28.4, 5.4), with: weave, lineWidth: 0.9)
        gc.stroke(oval(0, -0.8, 23.6, 3.9), with: weave, lineWidth: 0.9)

        var dome = Path()
        dome.move(to: pt(-19, -1.6))
        dome.addCurve(to: pt(-2, -19.8), control1: pt(-18.6, -12), control2: pt(-14, -19.6))
        dome.addCurve(to: pt(19, -1.6), control1: pt(12, -20), control2: pt(18.4, -12.6))
        dome.addQuadCurve(to: pt(-19, -1.6), control: pt(0, 4.6))
        dome.closeSubpath()
        let straw = Gradient(colors: [SlimeInk.strawLight, SlimeInk.strawDark])
        gc.fill(dome, with: .linearGradient(straw, startPoint: pt(-14, -18), endPoint: pt(12, 2)))

        var inside = gc
        inside.clip(to: dome)
        for y in [-15.4, -11.4] {
            inside.stroke(arc(y, dip: 4.6), with: weave, lineWidth: 0.9)
        }
        inside.stroke(arc(-5.4, dip: 6.2), with: .color(SlimeInk.ribbon), lineWidth: 5)
        gc.fill(oval(-9, -14.4, 3.6, 1.5, turn: -0.5), with: .color(Color.white.opacity(0.4)))
    }

    /// 帽子上橫過去的一道弧
    private static func arc(_ y: Double, dip: Double) -> Path {
        var p = Path()
        p.move(to: pt(-21, y))
        p.addQuadCurve(to: pt(21, y), control: pt(0, y + dip))
        return p
    }

    // MARK: 蛋

    private static let eggHalf: Double = 25
    private static let eggTall: Double = 62

    /// 斑點：x、離底多高（蛋高的比例）、半寬、半高、歪多少
    private static let eggSpots: [[Double]] = [
        [36, 0.66, 6, 5, -0.3], [61, 0.80, 4.4, 3.6, 0.4], [66, 0.46, 6.4, 5.4, 0.3], [47, 0.34, 4.4, 3.8, 0],
        [31, 0.30, 4.6, 5, 0.2], [59, 0.14, 5.6, 4.4, -0.2], [52, 0.58, 2.4, 2.1, 0],
    ]

    private static func eggShell(_ floor: Double) -> Path {
        let w = eggHalf
        let h = eggTall
        var p = Path()
        p.move(to: pt(50, floor - h))
        p.addCurve(to: pt(50 + w, floor - h * 0.37), control1: pt(50 + w * 0.72, floor - h), control2: pt(50 + w, floor - h * 0.56))
        p.addCurve(to: pt(50, floor), control1: pt(50 + w, floor - h * 0.1), control2: pt(50 + w * 0.6, floor))
        p.addCurve(to: pt(50 - w, floor - h * 0.37), control1: pt(50 - w * 0.6, floor), control2: pt(50 - w, floor - h * 0.1))
        p.addCurve(to: pt(50, floor - h), control1: pt(50 - w, floor - h * 0.56), control2: pt(50 - w * 0.72, floor - h))
        p.closeSubpath()
        return p
    }

    static func egg(_ gc: inout GraphicsContext, shape: SlimeShape, light: Color?) {
        let floor = shape.ratio * 100 * shape.bottom
        let shell = eggShell(floor)
        let round = Gradient(stops: [.init(color: shape.lite, location: 0), .init(color: shape.shell, location: 0.55)])
        gc.fill(shell, with: .radialGradient(round, center: pt(44, floor - eggTall * 0.62), startRadius: 2, endRadius: 42))

        var inside = gc
        inside.clip(to: shell)
        for s in eggSpots {
            inside.fill(oval(s[0], floor - eggTall * s[1], s[2], s[3], turn: s[4]), with: .color(shape.spot.opacity(0.8)))
        }
        if let light {
            let glow = Gradient(colors: [light.opacity(SlimeTune.lightFade), light.opacity(0)])
            inside.fill(shell, with: .linearGradient(glow, startPoint: pt(50, floor - eggTall), endPoint: pt(50, floor - eggTall * 0.4)))
        }
        let dusk = Gradient(colors: [SlimeInk.shade.opacity(0), SlimeInk.shade.opacity(0.2)])
        inside.fill(shell, with: .linearGradient(dusk, startPoint: pt(50, floor - eggTall * 0.45), endPoint: pt(50, floor)))
        gc.fill(oval(41, floor - eggTall * 0.82, 4.6, 2.4, turn: -0.6), with: .color(Color.white.opacity(0.55)))
    }

    // MARK: 小工具

    private static func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    /// 中心在 (x, y) 的橢圓，可以歪一點
    private static func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, turn: Double = 0) -> Path {
        let flat = Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
        return flat.applying(CGAffineTransform(translationX: CGFloat(x), y: CGFloat(y)).rotated(by: CGFloat(turn)))
    }

    private static func bar(_ x: Double, _ y: Double, _ w: Double, _ h: Double, round: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: CGFloat(round))
    }
}

// MARK: - 基因的小籤

/// 一排小籤，排不下就換行。讀屏一次念完
struct SlimeTraitChips: View {
    var traits: [SlimeTrait]
    var spoken: String

    var body: some View {
        WrapChips(spacing: Sp.s2) {
            ForEach(Array(traits.enumerated()), id: \.offset) { _, trait in
                Chip(trait.label)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

// MARK: - 捏一捏

/// 捏一捏（docs/史萊姆-農場-規格.md 第三批）：身體跟著手指壓扁、拉高，放開彈回來。
/// 今天頁和畢業頁共用。不存檔、不記次數。減少動態時不捏。
/// 掛在 SlimeView 外面：變形的支點在腳底，只有牠身上那一塊收得到手勢，位子不會跟著變形跑。
/// 2026-12-25 一碰就陷：平常手指一碰就有反應、手指那一塊凹下去，有給 lift 的還能拎著走（Core/SlimeSoft.swift）。
/// 瞄準中（拉彈弓）和減少動態走原本那條：按住 delay 再拖
/// 2026-12-27：今天頁窗台那隻（有給 lift 和 portrait）改走第三條，接捏捏史萊姆整套物理，見下面「接捏捏史萊姆的物理」
struct SlimeSqueeze: ViewModifier {
    /// 身體多寬（點），拖多遠算捏到底照這個比
    var width: CGFloat
    /// 變形的支點，通常是腳底
    var anchor: UnitPoint
    /// 點一下要做的事（今天頁：進苗圃）。有給的話，沒按滿 delay 就放開算點一下，按住了就只捏、不算點
    var onTap: (() -> Void)? = nil
    /// 哪一隻、會哪些動作：有給的話，捏完放開牠從會的裡面輪流做一個（今天頁）
    var look: SlimeLook? = nil
    var moves: [SlimeMove] = []
    /// 彈出窗外（今天頁按了「出去玩」、正在瞄準才給）：有給就改成拉彈弓，身體跟著手指壓扁、歪過去。
    /// 沒給的時候牠身上只有捏：沒做、做過、蛋都一樣
    /// onPull 拉到哪（沒按住是 nil）；onFling 放手，回 true 就是飛出去了，不做捏完那些事
    var onPull: ((CGSize?) -> Void)? = nil
    var onFling: ((CGSize) -> Bool)? = nil
    /// 能拎到哪（今天頁窗台那隻才給）。沒給就只捏、身體不走
    var lift: SlimeSoft.Bounds? = nil
    /// 2026-12-27 窗台那隻接捏捏史萊姆的物理（Rig/SlimeRigHost.swift）：給了就是「牠平常的樣子怎麼畫」（表情給進去），
    /// 拍成圖貼在物理上，兩指掰得開、拎得起來甩。要跟 lift 一起給才有用；沒給就照上面那幾條路。
    /// portraitKey：畫出來會變、look 裡又沒有的東西（打盹、頭上的花），變了就重拍
    var portrait: ((SlimeMood?) -> AnyView)? = nil
    var portraitKey: String = ""
    @State private var flung: Bool = false
    /// 輪到第幾個、做了幾次、這次做哪個
    @State private var turn: Int = 0
    @State private var plays: Int = 0
    @State private var doing: SlimeMove? = nil
    /// 剛放開：瞇眼笑
    @State private var pleased: Bool = false
    @State private var smileTask: Task<Void, Never>? = nil
    /// 按住之後手指拖了多遠；沒按住是 nil。放開、被打斷都會自己回到 nil
    @GestureState private var pinch: CGSize? = nil
    /// 一碰就陷那條路：手指、身體現在的樣子、位子多大、這一隻是不是正被捏著、上次啵和落地是幾時
    @GestureState private var touch: SlimeTouch? = nil
    @State private var soft: SlimeSoft = SlimeSoft()
    @State private var seat: CGSize = CGSize.zero
    @State private var gripping: Bool = false
    @State private var poppedAt: Date = Date.distantPast
    @State private var landedAt: Date = Date.distantPast
    /// 接物理那條路：兩塊畫面互相找、拍好的圖、物理那一層正在畫、瞄準中手指拉到哪、回到原位之後要不要做動作
    @State private var rigLink = SlimeRigLink()
    @State private var rigShots = SlimeRigShots()
    @State private var rigActive: Bool = false
    /// 藏著的那一隻先停在靜止的樣子（手放開到換回來這一段）
    @State private var rigHush: Bool = false
    @State private var slingPull: CGSize? = nil
    @State private var moveDue: Bool = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 截圖用：固定畫成被按著、或拎在半空
    @Environment(\.slimeSoftShot) private var shot

    /// 按住多久才算捏（拉彈弓也是同一個）。比這個早滑走的是在捲頁面，比這個早放開的是點一下
    static let delay: Double = 0.15
    /// 放開之後笑多久
    private static let smileSeconds: Double = 0.9
    /// 換成物理那一層的時候，原本那一隻多久淡掉（秒）
    private static let rigFade: Double = 0.08

    /// 一碰就陷：平常都走這條。瞄準中（拉彈弓）、減少動態走原本那條
    private var softMode: Bool { !reduceMotion && onFling == nil }

    func body(content: Content) -> some View {
        Group {
            if rigMode, let lift {
                rigBody(content, lift: lift)
            } else if softMode {
                softBody(content)
            } else {
                oldBody(content)
            }
        }
        .onChange(of: pinch != nil) { _, down in
            if down {
                Haptic.squeeze()
                SoundPlayer.shared.squeeze()
            } else if flung {
                flung = false
            } else {
                SoundPlayer.shared.unsqueeze()
                smile()
                release()
            }
        }
        .onChange(of: pinch) { _, now in onPull?(now) }
        .onChange(of: touch) { old, now in touched(old, now) }
        .onDisappear {
            // 捏到一半畫面收掉：捲動要放開
            guard gripping else { return }
            gripping = false
            SlimeHold.shared.held = false
        }
    }

    // MARK: 原本那條（拉彈弓、減少動態）

    @ViewBuilder
    private func oldBody(_ content: Content) -> some View {
        let held: Bool = pinch != nil
        let shape: CGSize = squished
        // 被捏著擠成 > <，放開笑一下
        let face: SlimeMood? = held ? .squeeze : (pleased ? .happy : nil)
        let figure = acted(content)
            .transformEnvironment(\.slimeMood) { mood in
                if let face { mood = face }
            }
            .modifier(SlimeLean(shift: lean, foot: anchor.y))
            .scaleEffect(x: shape.width, y: shape.height, anchor: anchor)
            // 按住、放開那一下用彈的；拖的過程直接跟手指
            .animation(Feel.open, value: held)
            .contentShape(Rectangle())
        if let onTap {
            if reduceMotion && onFling == nil {
                figure.onTapGesture { onTap() }
            } else {
                // 先看是不是按住：按住那一段成立了，點一下就不算
                figure.gesture(squeeze.exclusively(before: TapGesture().onEnded { onTap() }))
            }
        } else {
            figure.gesture(squeeze, including: reduceMotion ? .subviews : .all)
        }
    }

    // MARK: 一碰就陷（2026-12-25）

    /// 身體畫成位子的幾倍
    private var bodyScale: CGFloat {
        guard let look else { return 1 }
        return SlimeView.bodyScale(look.stage)
    }

    /// 現在要畫的樣子。沒人碰、都回原形的時候就是 Pose.rest，畫面跟沒有這一層一樣
    private var shownPose: SlimeSoft.Pose {
        guard let shot, let lift, seat.width > 0, seat.height > 0 else { return soft.pose }
        return SlimeSoft.sample(shot, width: Double(seat.width), height: Double(seat.height),
                                foot: Double(anchor.y), scale: Double(bodyScale), bounds: lift)
    }

    private func softBody(_ content: Content) -> some View {
        let pose: SlimeSoft.Pose = shownPose
        // 截圖固定畫的那兩種也算被捏著
        let held: Bool = touch != nil || (shot != nil && lift != nil)
        // 被捏著、拎在半空擠成 > <，放開笑一下
        let face: SlimeMood? = (held || pose.lifted) ? SlimeMood.squeeze : (pleased ? SlimeMood.happy : nil)
        let spot: CGPoint = CGPoint(x: CGFloat(pose.dentX) * seat.width, y: CGFloat(pose.dentY) * seat.height)
        let depth: CGFloat = seat.width > 0 ? CGFloat(pose.dent) : 0
        return acted(content)
            .transformEnvironment(\.slimeMood) { mood in
                if let face { mood = face }
            }
            // 凹在最裡面：跟著身體一起壓扁、一起走
            .modifier(SlimeDentFX(spot: spot, radius: width * bodyScale * SlimeSoftTune.dentRadius, depth: depth,
                                  pad: width * SlimeSoftTune.dentPad))
            .modifier(SlimeLean(shift: CGFloat(pose.lean), foot: anchor.y))
            .scaleEffect(x: CGFloat(pose.wide), y: CGFloat(pose.tall), anchor: anchor)
            // 收手勢的那一塊不跟著變形，但跟著牠走（拎在半空也抓得到）
            .overlay { handle }
            .offset(x: CGFloat(pose.dx), y: CGFloat(pose.dy))
            .background { ticker }
    }

    /// 收手勢的那一塊，順便量位子多大
    private var handle: some View {
        GeometryReader { geo in
            Color.clear
                .contentShape(Rectangle())
                .gesture(softDrag(frame: geo.frame(in: .global)))
                .onChange(of: geo.size, initial: true) { _, size in seat = size }
        }
    }

    /// 只有這一個拖的手勢，不疊點擊（疊了會慢，見 AchievementDetailView）。點一下在 touched 裡自己認
    private func softDrag(frame: CGRect) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($touch) { value, state, _ in
                let far: CGFloat = hypot(value.translation.width, value.translation.height)
                if let before = state {
                    state = SlimeTouch(start: before.start, move: value.translation, far: max(before.far, far),
                                       began: before.began, frame: before.frame)
                } else {
                    state = SlimeTouch(start: value.startLocation, move: value.translation, far: far,
                                       began: Date(), frame: frame)
                }
            }
    }

    /// 身體還在動才一格一格算；回原形就停
    private var ticker: some View {
        TimelineView(.animation(minimumInterval: SlimeSoftTune.frame, paused: soft.isResting || shot != nil)) { line in
            Color.clear.onChange(of: line.date) { old, now in tick(now.timeIntervalSince(old)) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tick(_ dt: Double) {
        let events: [SlimeSoft.Event] = soft.step(dt, bounds: lift ?? SlimeSoft.Bounds.none)
        let now: Date = Date()
        for event in events {
            switch event {
            case .unstick:
                // 啵、落地各自隔 fxGap 才再出聲、再震
                if now.timeIntervalSince(poppedAt) > SlimeSoftTune.fxGap {
                    poppedAt = now
                    Haptic.unstick()
                    SoundPlayer.shared.unstick()
                }
            case .land(let power):
                if now.timeIntervalSince(landedAt) > SlimeSoftTune.fxGap {
                    landedAt = now
                    Haptic.bump(power)
                    SoundPlayer.shared.land()
                }
            }
        }
    }

    /// 手指按下、拖、放開（被捲動搶走、被打斷也會到這裡，now 是 nil）
    private func touched(_ old: SlimeTouch?, _ now: SlimeTouch?) {
        if let now {
            if old == nil {
                soft.fit(width: Double(now.frame.width), height: Double(now.frame.height),
                         foot: Double(anchor.y), scale: Double(bodyScale))
                soft.grab(x: Double(now.start.x - now.frame.minX), y: Double(now.start.y - now.frame.minY),
                          canLift: lift != nil)
                gripping = true
                SlimeHold.shared.held = true
                Haptic.squeeze()
                SoundPlayer.shared.squeeze()
            }
            soft.drag(dx: Double(now.move.width), dy: Double(now.move.height))
        } else if let old {
            let lifted: Bool = soft.pose.lifted
            soft.release()
            gripping = false
            SlimeHold.shared.held = false
            SoundPlayer.shared.unsqueeze()
            // 幾乎沒動、很快就放開：點一下
            let quick: Bool = Date().timeIntervalSince(old.began) < SlimeSoftTune.tapSeconds
            if let onTap, quick, old.far < SlimeSoftTune.tapTravel {
                onTap()
                return
            }
            smile()
            // 還在半空就不做動作，等牠掉回去
            if !lifted { release() }
        }
    }

    // MARK: 接捏捏史萊姆的物理（2026-12-27，Rig/SlimeRigHost.swift）

    /// 窗台那隻：有給能拎到哪、有給怎麼拍，而且不是截圖固定畫的那兩種。
    /// 這條路上手指全部由 SlimeRigTouch 收（多指、不用先按住），瞄準中一根手指往下拉就是彈弓；減少動態時不接物理，只剩點一下和彈弓
    private var rigMode: Bool { lift != nil && portrait != nil && shot == nil }

    /// 這些變了就重拍
    private struct RigKey: Equatable {
        var look: SlimeLook?
        var width: CGFloat
        var dark: Bool
        var still: Bool
        var extra: String
    }

    private func rigBody(_ content: Content, lift: SlimeSoft.Bounds) -> some View {
        let pulling: Bool = slingPull != nil
        let shape: CGSize = slingShape
        // 拉彈弓的時候擠成 > <，放開笑一下
        let face: SlimeMood? = pulling ? SlimeMood.squeeze : (pleased ? SlimeMood.happy : nil)
        // 物理那一層蓋多大：左右到能拎到的邊、往上到能拎到的頂，底跟位子的底對齊
        let bodyWide: CGFloat = width * bodyScale
        let under: CGFloat = seat.height * (1 - anchor.y)
        let bodyTall: CGFloat = seat.height * anchor.y * bodyScale
        let hostWide: CGFloat = max(seat.width, bodyWide + CGFloat(lift.left + lift.right))
        let hostTall: CGFloat = max(seat.height, under + bodyTall + CGFloat(lift.up))
        let spot = CGRect(x: (hostWide - seat.width) / 2, y: hostTall - seat.height, width: seat.width, height: seat.height)
        // 收手指的那一塊：平常只蓋牠身上，物理在畫的時候跟那一層一樣大（拎到旁邊也抓得到）
        let padWide: CGFloat = rigActive ? hostWide : min(hostWide, bodyWide + Sp.s4)
        let padTall: CGFloat = rigActive ? hostTall : min(hostTall, under + bodyTall + Sp.s4)
        let colors: SlimeShape? = look.map { SlimeShape.of($0.kind) }
        let key = RigKey(look: look, width: width, dark: scheme == .dark, still: reduceMotion, extra: portraitKey)
        return acted(content)
            .transformEnvironment(\.slimeMood) { mood in
                if let face { mood = face }
            }
            .modifier(SlimeLean(shift: slingLean, foot: anchor.y))
            .scaleEffect(x: shape.width, y: shape.height, anchor: anchor)
            .animation(Feel.open, value: pulling)
            // 物理那一層貼的是牠靜止的樣子：手放開之後這一隻（藏著的）先停在靜止的樣子，換回來的那一格兩邊才會一樣，之後慢慢動回來（SlimeView 讀 slimeHush）
            .environment(\.slimeHush, rigHush)
            // 物理那一層在畫的時候，這一隻先藏起來。藏的那一下很短地淡掉（牠平常在呼吸，跟靜止的圖差一點點，直接換會跳）；換回來不淡
            .opacity(rigActive ? 0 : 1)
            .animation(rigActive ? Animation.linear(duration: SlimeSqueeze.rigFade) : nil, value: rigActive)
            .background {
                GeometryReader { geo in
                    Color.clear.onChange(of: geo.size, initial: true) { _, size in seat = size }
                }
            }
            .overlay(alignment: .bottom) {
                if seat.width > 0, seat.height > 0 {
                    ZStack(alignment: .bottom) {
                        SlimeRigStage(link: rigLink, seat: spot, pad: width * SlimeSoftTune.dentPad,
                                      normal: rigShots.normal, squeezed: rigShots.squeezed,
                                      artScale: rigShots.scale, artKey: String(rigShots.serial),
                                      physics: !reduceMotion, sling: onFling != nil,
                                      tint: colors?.shell ?? Color.white, ink: colors?.ink ?? Color.black,
                                      onActive: { on in rigWoke(on) },
                                      onGrip: { held in rigGrip(held) },
                                      onTap: {
                                          moveDue = false
                                          onTap?()
                                      },
                                      onSling: { pull in slingMoved(pull) },
                                      onSlingEnd: { pull in slingEnded(pull) })
                            .frame(width: hostWide, height: hostTall)
                            .allowsHitTesting(false)
                        SlimeRigTouch(link: rigLink)
                            .frame(width: padWide, height: padTall)
                    }
                    .frame(width: hostWide, height: hostTall, alignment: .bottom)
                    .accessibilityHidden(true)
                }
            }
            .task(id: key) {
                await MainActor.run { shootRig() }
            }
    }

    /// 把牠平常的樣子拍成兩張圖（平常的臉、被捏著的臉），四周多留一截，草帽才不會被切
    @MainActor
    private func shootRig() {
        let next: Int = rigShots.serial + 1
        guard let portrait, !reduceMotion, width > 1 else {
            rigShots = SlimeRigShots(serial: next)
            return
        }
        let pad: CGFloat = width * SlimeSoftTune.dentPad
        let scale: CGFloat = min(SlimeSoftTune.shotScale, displayScale)
        let mode: ColorScheme = scheme
        func take(_ mood: SlimeMood?) -> CGImage? {
            let renderer = ImageRenderer(content: portrait(mood).padding(pad).environment(\.colorScheme, mode))
            renderer.scale = scale
            renderer.isOpaque = false
            return renderer.cgImage
        }
        rigShots = SlimeRigShots(normal: take(nil), squeezed: take(SlimeMood.squeeze), scale: Double(scale), serial: next)
    }

    /// 物理那一層開始畫、畫完回到原位
    private func rigWoke(_ on: Bool) {
        rigActive = on
        guard !on else { return }
        rigHush = false
        // 回到原位了：笑一下，輪到的動作這時候才做
        smile()
        if moveDue {
            moveDue = false
            release()
        }
    }

    /// 有手指按著：頁面先不捲、不翻
    private func rigGrip(_ held: Bool) {
        gripping = held
        SlimeHold.shared.held = held
        if !held, rigActive {
            moveDue = true
            rigHush = true
        }
    }

    /// 瞄準中手指在拉（nil：不拉了、被打斷）
    private func slingMoved(_ pull: CGSize?) {
        let before: CGSize? = slingPull
        slingPull = pull
        onPull?(pull)
        if before == nil, pull != nil {
            Haptic.squeeze()
            SoundPlayer.shared.squeeze()
        }
    }

    /// 瞄準中放手：拉夠遠就飛出去，不夠就彈回原位，當成捏一下
    private func slingEnded(_ pull: CGSize) {
        let flew: Bool = onFling?(pull) ?? false
        slingPull = nil
        onPull?(nil)
        guard !flew else { return }
        SoundPlayer.shared.unsqueeze()
        smile()
        release()
    }

    /// 拉彈弓的時候頭往手指那邊偏多少、身體壓成幾倍（跟原本那條一樣的算法）
    private var slingLean: CGFloat {
        guard let slingPull, !reduceMotion else { return 0 }
        let far = CGFloat(FlingPull.full)
        return max(-far, min(far, slingPull.width)) * 0.42
    }

    private var slingShape: CGSize {
        guard let slingPull, !reduceMotion else { return CGSize(width: 1, height: 1) }
        let tall: Double = FlingPull(dx: Double(slingPull.width), dy: Double(slingPull.height)).tall
        return CGSize(width: 1 / tall.squareRoot(), height: tall)
    }

    /// 有給 look 才掛動作；沒給的（苗圃）跟原本一樣
    @ViewBuilder
    private func acted(_ content: Content) -> some View {
        if let look {
            content.modifier(SlimeMoveFX(look: look, width: width, move: doing, play: plays))
        } else {
            content
        }
    }

    /// 放開之後瞇眼笑一下
    private func smile() {
        smileTask?.cancel()
        pleased = true
        smileTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(SlimeSqueeze.smileSeconds))
            guard !Task.isCancelled else { return }
            pleased = false
        }
    }

    /// 放開：從會的裡面輪流做一個。等身體彈回來一點再做
    private func release() {
        guard look != nil, !moves.isEmpty, !reduceMotion else { return }
        let next: SlimeMove = moves[turn % moves.count]
        turn += 1
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(SlimeSqueeze.delay))
            doing = next
            plays += 1
        }
    }

    /// 原本那條：先按住一下，接著才跟手指。還沒按住就滑走的，按住那一段先失敗，頁面照樣捲
    private var squeeze: some Gesture {
        LongPressGesture(minimumDuration: SlimeSqueeze.delay)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($pinch) { value, state, _ in
                switch value {
                case .second(true, let drag):
                    // 剛按住、手指還沒動的時候 drag 是 nil
                    let moved: CGSize = drag?.translation ?? CGSize.zero
                    state = moved
                default:
                    state = nil
                }
            }
            .onEnded { value in
                guard let onFling, case .second(true, let drag?) = value else { return }
                flung = onFling(drag.translation)
            }
    }

    /// 拉彈弓的時候頭往手指那邊偏多少
    private var lean: CGFloat {
        guard onFling != nil, let pinch, !reduceMotion else { return 0 }
        let far = CGFloat(FlingPull.full)
        return max(-far, min(far, pinch.width)) * 0.42
    }

    /// 現在壓成幾倍。按住還沒拖就先陷下去一點；減少動態時永遠是原形
    private var squished: CGSize {
        guard let pinch, !reduceMotion else { return CGSize(width: 1, height: 1) }
        if onFling != nil {
            let tall: Double = FlingPull(dx: Double(pinch.width), dy: Double(pinch.height)).tall
            return CGSize(width: 1 / tall.squareRoot(), height: tall)
        }
        let s = FeelMath.squish(dx: Double(pinch.width), dy: Double(pinch.height) + FeelMath.squishPress,
                                size: Double(width))
        return CGSize(width: s.wide, height: s.tall)
    }
}

/// 腳不動、頭往旁邊偏。foot 是腳底在位子的哪裡（高的比例）
struct SlimeLean: GeometryEffect {
    var shift: CGFloat
    var foot: CGFloat

    var animatableData: CGFloat {
        get { shift }
        set { shift = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let floor: CGFloat = max(1, size.height * foot)
        return ProjectionTransform(CGAffineTransform(a: 1, b: 0, c: -shift / floor, d: 1, tx: shift, ty: 0))
    }
}
