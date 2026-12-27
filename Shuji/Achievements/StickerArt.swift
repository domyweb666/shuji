import SwiftUI

// 成就徽章的圖（2026-12-27 多米：畫風 1「收斂可愛」，貼紙改素徽章）。
// 以前是 16 張史萊姆貼紙圖（Assets 的 "Sticker-<id>"，原檔留在 .uiux/圖示與貼紙-史萊姆版/定稿/），
// 現在全部用程式畫：一個形狀底＋一圈深邊＋細內框＋中間一個數字或 SF Symbol。沒有臉、沒有腮紅、沒有角色。
//
// 形狀照成就的分組：一天一天＝圓、回來＝盾、長大＝六角、養成了＝圓角方。
// 金屬分三階：黃銅、銀灰、深鐵。顏色只用 Theme 的名字（房間裡的銅、釘子、木櫃框線、木櫃上的字），不寫色碼；
// 這幾個都是淺深同色，所以徽章像印好的東西，深色模式不換色。
// 尺寸全部照外框邊長乘比例；小的（櫃門上 44 點）不畫內框。
//
// 對外介面沒變：`StickerArt(id:)`，照給的位子塞滿（正方形）。型別名沿用 Sticker，別的檔不用改。

/// 徽章的形狀
enum BadgeForm: Equatable {
    /// 圓：一天一天
    case coin
    /// 盾：回來
    case shield
    /// 六角：長大
    case hexagon
    /// 圓角方：養成了
    case plate

    /// 中間的圖要往上提多少（對邊長的比例；盾的下半是尖的，重心偏上）
    var lift: CGFloat {
        switch self {
        case .shield: return -0.04
        case .coin, .hexagon, .plate: return 0
        }
    }

    /// 中間數字最寬可以多寬（對邊長的比例）
    var room: CGFloat {
        switch self {
        case .coin, .plate: return 0.62
        case .shield: return 0.56
        case .hexagon: return 0.54
        }
    }
}

/// 徽章的金屬
enum BadgeMetal: Equatable {
    case brass, silver, iron

    /// 底
    var base: Color {
        switch self {
        case .brass: return Theme.roomBrass
        case .silver: return Theme.roomNail
        case .iron: return Theme.roomEdge
        }
    }

    /// 底上再蓋一層淡的：深鐵蓋一點銀灰，才不會是一塊死黑
    var wash: Color {
        switch self {
        case .brass, .silver: return Color.clear
        case .iron: return Theme.roomNail.opacity(0.22)
        }
    }

    /// 外圈那道邊：亮的金屬用深邊，深鐵用銀灰邊（深色牆、深木櫃上才看得出形狀）
    var edge: Color {
        switch self {
        case .brass, .silver: return Theme.roomLine
        case .iron: return Theme.roomNail
        }
    }

    /// 中間的數字、圖示與內框
    var ink: Color {
        switch self {
        case .brass, .silver: return Theme.roomEdge
        case .iron: return Theme.cream
        }
    }
}

/// 徽章中間放什麼
enum BadgeMark: Equatable {
    /// 數字
    case number(String)
    /// SF Symbol 的名字
    case symbol(String)
}

/// 一枚徽章長怎樣
struct BadgeSpec: Equatable {
    let form: BadgeForm
    let metal: BadgeMetal
    let mark: BadgeMark
    /// 底下一排小點（回來 5 次、畢業 3 隻）；0 不畫
    var pips: Int = 0
}

/// 一枚徽章的圖，照給的位子塞滿（正方形）。只有圖，拿到沒拿到、進度環由 StickerView 處理
struct StickerArt: View {
    let id: String

    /// 邊長不到這個數就不畫內框（櫃門上 44 點那種）
    static let frameFrom: CGFloat = 60

    /// 不認得的代號用這一枚，不會當掉
    static let fallback = BadgeSpec(form: .coin, metal: .iron, mark: .symbol("star.fill"))

    /// 16 個成就各是哪一枚。代號跟 ShujiAchievements.all 一樣
    static func known(_ id: String) -> BadgeSpec? {
        switch id {
        // 一天一天：圓，中間是天數
        case "node1": return BadgeSpec(form: .coin, metal: .iron, mark: .number("1"))
        case "node7": return BadgeSpec(form: .coin, metal: .iron, mark: .number("7"))
        case "node30": return BadgeSpec(form: .coin, metal: .silver, mark: .number("30"))
        case "node66": return BadgeSpec(form: .coin, metal: .silver, mark: .number("66"))
        case "node100": return BadgeSpec(form: .coin, metal: .brass, mark: .number("100"))
        case "node365": return BadgeSpec(form: .coin, metal: .brass, mark: .number("365"))
        // 回來：盾
        case "return1": return BadgeSpec(form: .shield, metal: .iron, mark: .symbol("arrow.uturn.backward"))
        case "return5": return BadgeSpec(form: .shield, metal: .silver, mark: .symbol("arrow.triangle.2.circlepath"), pips: 5)
        case "skipReason": return BadgeSpec(form: .shield, metal: .iron, mark: .symbol("heart.fill"))
        // 長大：六角
        case "halfway": return BadgeSpec(form: .hexagon, metal: .iron, mark: .symbol("flag.fill"))
        case "estimate": return BadgeSpec(form: .hexagon, metal: .silver, mark: .symbol("flag.checkered"))
        case "review1": return BadgeSpec(form: .hexagon, metal: .iron, mark: .symbol("checklist"))
        case "letgoPass": return BadgeSpec(form: .hexagon, metal: .brass, mark: .symbol("hand.thumbsup.fill"))
        case "twoHabits": return BadgeSpec(form: .hexagon, metal: .silver, mark: .symbol("square.split.2x1"))
        // 養成了：圓角方
        case "potato1": return BadgeSpec(form: .plate, metal: .silver, mark: .symbol("graduationcap.fill"))
        case "potato3": return BadgeSpec(form: .plate, metal: .brass, mark: .symbol("graduationcap.fill"), pips: 3)
        default: return nil
        }
    }

    static func spec(_ id: String) -> BadgeSpec {
        known(id) ?? fallback
    }

    var body: some View {
        GeometryReader { geo in
            let side: CGFloat = min(geo.size.width, geo.size.height)
            ZStack {
                if side > 0 {
                    BadgeFace(spec: StickerArt.spec(id), side: side)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - 畫

/// 一枚徽章：底、淡淡的光、外邊、內框、中間的圖、小點
private struct BadgeFace: View {
    let spec: BadgeSpec
    let side: CGFloat

    /// 左上亮、右下暗的一層，讓平的底有一點金屬的起伏
    private static let sheen = LinearGradient(
        stops: [
            Gradient.Stop(color: Color.white.opacity(0.3), location: 0),
            Gradient.Stop(color: Color.white.opacity(0), location: 0.45),
            Gradient.Stop(color: Color.black.opacity(0.18), location: 1),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        let outline = BadgeOutline(form: spec.form, inset: side * 0.04)
        let edgeWidth: CGFloat = max(1, side * 0.028)
        ZStack {
            outline.fill(spec.metal.base)
            outline.fill(spec.metal.wash)
            outline.fill(BadgeFace.sheen)
            outline.stroke(spec.metal.edge, lineWidth: edgeWidth)
            if side >= StickerArt.frameFrom {
                BadgeOutline(form: spec.form, inset: side * 0.115)
                    .stroke(spec.metal.ink.opacity(0.5), lineWidth: max(0.75, side * 0.012))
            }
            glyph
                .offset(y: side * glyphLift)
            if spec.pips > 0 {
                pipRow
                    .offset(y: side * (spec.form.lift + 0.25))
            }
        }
        .frame(width: side, height: side)
    }

    /// 有小點的時候，中間的圖再往上讓一點
    private var glyphLift: CGFloat {
        spec.form.lift + (spec.pips > 0 ? -0.05 : 0)
    }

    /// 數字幾位就多大（對邊長的比例）
    private static func digitScale(_ count: Int) -> CGFloat {
        switch count {
        case 1: return 0.46
        case 2: return 0.38
        default: return 0.28
        }
    }

    @ViewBuilder private var glyph: some View {
        switch spec.mark {
        case .number(let text):
            Text(verbatim: text)
                .font(.system(size: side * BadgeFace.digitScale(text.count), weight: .bold, design: .rounded))
                .foregroundStyle(spec.metal.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: side * spec.form.room)
        case .symbol(let name):
            Image(systemName: name)
                .resizable()
                .scaledToFit()
                .font(.system(size: side * 0.4, weight: .semibold))
                .foregroundStyle(spec.metal.ink)
                .frame(width: side * 0.4, height: side * 0.4)
        }
    }

    private var pipRow: some View {
        let dot: CGFloat = side * 0.045
        return HStack(spacing: side * 0.03) {
            ForEach(0..<spec.pips, id: \.self) { _ in
                Circle()
                    .fill(spec.metal.ink)
                    .frame(width: dot, height: dot)
            }
        }
    }
}

/// 徽章的外形。inset 是往裡縮多少點（外邊縮一點留給描邊，內框縮多一點）
private struct BadgeOutline: Shape {
    let form: BadgeForm
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        let side: CGFloat = min(rect.width, rect.height) - inset * 2
        guard side > 0 else { return Path() }
        let box = CGRect(x: rect.midX - side / 2, y: rect.midY - side / 2, width: side, height: side)
        switch form {
        case .coin:
            return Path(ellipseIn: box)
        case .plate:
            let pad: CGFloat = side * 0.03
            return Path(roundedRect: box.insetBy(dx: pad, dy: pad), cornerRadius: side * 0.2, style: .continuous)
        case .hexagon:
            return BadgeOutline.hexagon(box)
        case .shield:
            return BadgeOutline.shield(box)
        }
    }

    /// 尖朝上的六角，角磨圓
    private static func hexagon(_ box: CGRect) -> Path {
        let radius: CGFloat = box.width / 2
        var points: [CGPoint] = []
        for i in 0..<6 {
            let angle: CGFloat = (CGFloat(i) * 60 - 90) * CGFloat.pi / 180
            points.append(CGPoint(x: box.midX + radius * cos(angle), y: box.midY + radius * sin(angle)))
        }
        return rounded(points, corner: box.width * 0.07)
    }

    /// 多邊形每個角磨圓
    private static func rounded(_ points: [CGPoint], corner: CGFloat) -> Path {
        var path = Path()
        guard points.count >= 3, let last = points.last else { return path }
        let first: CGPoint = points[0]
        path.move(to: CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2))
        for i in 0..<points.count {
            let next: CGPoint = points[(i + 1) % points.count]
            path.addArc(tangent1End: points[i], tangent2End: next, radius: corner)
        }
        path.closeSubpath()
        return path
    }

    /// 盾：上面平、兩個上角磨圓，兩邊往下收成一個尖
    private static func shield(_ box: CGRect) -> Path {
        let w: CGFloat = box.width
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: box.minX + x * w, y: box.minY + y * w)
        }
        var path = Path()
        path.move(to: at(0.5, 0.06))
        path.addArc(tangent1End: at(0.88, 0.06), tangent2End: at(0.88, 0.48), radius: w * 0.09)
        path.addLine(to: at(0.88, 0.48))
        path.addQuadCurve(to: at(0.5, 0.96), control: at(0.88, 0.82))
        path.addQuadCurve(to: at(0.12, 0.48), control: at(0.12, 0.82))
        path.addArc(tangent1End: at(0.12, 0.06), tangent2End: at(0.5, 0.06), radius: w * 0.09)
        path.closeSubpath()
        return path
    }
}
