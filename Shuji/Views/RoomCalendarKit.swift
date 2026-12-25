import SwiftUI

// 「房間三面牆」月曆那面牆的元件（docs/房間三面牆-規格.md 第六節；實際簽名在第十節）：
// 掛曆 WallCalendar、一疊信 LetterStack、草帽 StrawHat、掛著草帽的鉤子 StrawHatHook。
// WallCalendar 底部的翻頁鈕、LetterStack、StrawHatHook 是按鈕，各自帶一個預設的讀屏名字。

// MARK: 掛曆

/// 掛曆：上面一顆釘子、梅紫裝訂條、一張紙，紙的最下面一顆翻頁鈕（高 44）。寬度撐滿給的位子（左右 26 由用的人留，`RoomSize.calendarSide`）。
/// content 是紙上的東西（月份列 48、星期列 20、每列 40，或翻過去的分析），紙的高跟著 content 走。
/// - flipTitle：翻頁鈕的字（「翻下一頁」「翻回月曆」）；flipIcon：字後面的箭頭，預設往下
/// - onFlip：點翻頁鈕。翻頁的動畫由用的人做（「減少動態」只淡入）
/// 用法：`WallCalendar(flipTitle: "翻下一頁", onFlip: flip) { 月曆格 }`
struct WallCalendar<Content: View>: View {
    var flipTitle: String
    var flipIcon: String
    var onFlip: () -> Void
    private let content: Content

    init(flipTitle: String, flipIcon: String = "chevron.down", onFlip: @escaping () -> Void,
         @ViewBuilder content: () -> Content) {
        self.flipTitle = flipTitle
        self.flipIcon = flipIcon
        self.onFlip = onFlip
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: RoomSize.calendarCorner, style: .continuous)
        VStack(spacing: Sp.s1) {
            RoomPinDot(fill: Theme.roomNail, line: Theme.roomLine, size: RoomSize.nail)
            VStack(spacing: 0) {
                binding
                content
                    .frame(maxWidth: .infinity)
                flipButton
            }
            .background(Theme.paper)
            .clipShape(shape)
            .background { shape.fill(Theme.paper).domyShadow(DomyTokens.Elevation.level2) }
            .environment(\.domyOnPaper, true)
        }
        .frame(maxWidth: .infinity)
    }

    /// 梅紫裝訂條，上面六個孔（露出牆色）
    private var binding: some View {
        HStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { _ in
                Circle()
                    .fill(Theme.wall)
                    .frame(width: RoomSize.bindHole, height: RoomSize.bindHole)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, RoomSize.bindInset)
        .frame(maxWidth: .infinity)
        .frame(height: RoomSize.bind)
        .background(Theme.accent)
        .accessibilityHidden(true)
    }

    private var flipButton: some View {
        Button(action: onFlip) {
            HStack(spacing: Sp.s1) {
                Text(flipTitle)
                    .font(Ty.subheadline.font.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: flipIcon)
                    .font(Ty.footnote.font.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Theme.strong)
            .frame(maxWidth: .infinity)
            .frame(height: RoomSize.flipRow)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(flipTitle)
    }
}

// MARK: 一疊信

/// 一疊信：信封疊著，最上面那一封寫小字「牠寫的信」、大字（第 N 週）、一句（這週做了 N 天。），右下一滴果凍。224×156。
/// - top：最上面那一封（`state.letters(today:).first`）；nil 是「還沒有信」，只有一個信封、不能點
/// - count：一共幾封（1 封畫一個信封、2 封兩個、3 封以上三個）
/// - jelly：右下那滴果凍的顏色（這隻的殼色）；不給不畫
/// 自己是按鈕，讀屏名字「牠寫的信，最上面一封是…」。用法：`LetterStack(top: letters.first, count: letters.count, jelly: shell) { open() }`
struct LetterStack: View {
    var top: RoomLetter?
    var count: Int
    var jelly: Color?
    var action: () -> Void

    init(top: RoomLetter?, count: Int, jelly: Color? = nil, action: @escaping () -> Void) {
        self.top = top
        self.count = count
        self.jelly = jelly
        self.action = action
    }

    var body: some View {
        let has: Bool = top != nil && count > 0
        Button(action: action) {
            ZStack(alignment: .topLeading) {
                if has && count >= 3 {
                    envelope(Theme.sunk).rotationEffect(.degrees(4)).offset(x: Sp.s4, y: Sp.s4 + 2)
                }
                if has && count >= 2 {
                    envelope(Theme.sunk).rotationEffect(.degrees(-3.5)).offset(x: Sp.s1, y: Sp.s3)
                }
                front
                    .rotationEffect(.degrees(-1))
                    .offset(x: Sp.s2, y: 2)
            }
            .frame(width: RoomSize.letters.width, height: RoomSize.letters.height, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .disabled(!has)
        // 牆上的小字封頂在 xxLarge
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityLabel(spoken)
    }

    private var spoken: String {
        guard let top, count > 0 else { return "還沒有信" }
        return "牠寫的信，最上面一封是\(top.title)，\(top.line)"
    }

    private func envelope(_ fill: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: RoomSize.envelopeCorner, style: .continuous)
        return shape
            .fill(fill)
            .overlay(shape.strokeBorder(Theme.line, lineWidth: RoomSize.envelopeLine))
            .frame(width: RoomSize.envelope.width, height: RoomSize.envelope.height)
            .domyShadow(DomyTokens.Elevation.level1)
    }

    /// 最上面那一封
    private var front: some View {
        envelope(Theme.paper)
            .overlay(alignment: .topLeading) { words.padding(Sp.s4) }
            .overlay(alignment: .bottomTrailing) {
                if let jelly, top != nil {
                    JellyDrop(color: jelly, size: RoomSize.letterDrop)
                        .padding(.trailing, Sp.s3)
                        .padding(.bottom, Sp.s3)
                }
            }
    }

    @ViewBuilder private var words: some View {
        if let top, count > 0 {
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text("牠寫的信")
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                Text(top.title)
                    .font(Ty.title2.font)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(top.line)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(width: RoomSize.envelope.width - Sp.s4 * 2, alignment: .leading)
        } else {
            Text("還沒有信")
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.sub)
        }
    }
}

// MARK: 草帽

/// 草帽：帽頂永遠在，帽簷從左邊編到 done（0…1）那裡，沒編到的是一圈虛線加三根散開的草；done 是 1 就是整頂。
/// 寬 width，高是寬的 70/120。純裝飾。用法：`StrawHat(done: 0.5, width: 132)`
struct StrawHat: View {
    var done: Double
    var width: CGFloat = RoomSize.hat

    var body: some View {
        let part: CGFloat = CGFloat(min(1, max(0, done)))
        Canvas { ctx, size in
            // 照畫板 strawhat() 的 120×70 格子畫
            let s: CGFloat = size.width / 120
            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            let brim = Path(ellipseIn: CGRect(x: 4 * s, y: 37 * s, width: 112 * s, height: 26 * s))
            let inner = Path(ellipseIn: CGRect(x: 16 * s, y: 41 * s, width: 88 * s, height: 18 * s))
            let edge = StrokeStyle(lineWidth: 3 * s, lineJoin: .round)

            if part < 1 {
                let cut: CGFloat = 4 + 112 * part
                ctx.stroke(brim, with: .color(Theme.roomStrawGhost.opacity(0.6)),
                           style: StrokeStyle(lineWidth: 2 * s, dash: [4 * s, 5 * s]))
                var woven = ctx
                woven.clip(to: Path(CGRect(x: 0, y: 0, width: cut * s, height: size.height)))
                woven.fill(brim, with: .color(Theme.roomStraw))
                woven.stroke(brim, with: .color(Theme.roomLine), style: edge)
                woven.stroke(inner, with: .color(Theme.roomStrawWeave), lineWidth: 1.5 * s)
                // 三根還沒編進去的草
                let loose: [(CGFloat, CGFloat)] = [(20, -12), (26, 3), (18, 14)]
                for (dx, dy) in loose {
                    let from = CGPoint(x: cut - 2, y: 50 + dy / 2)
                    var straw = Path()
                    straw.move(to: p(from.x, from.y))
                    straw.addQuadCurve(to: p(from.x + dx, from.y + dy), control: p(from.x + dx / 2, from.y + dy))
                    ctx.stroke(straw, with: .color(Theme.roomStrawCrown),
                               style: StrokeStyle(lineWidth: 3 * s, lineCap: .round))
                }
            } else {
                ctx.fill(brim, with: .color(Theme.roomStraw))
                ctx.stroke(brim, with: .color(Theme.roomLine), style: edge)
                ctx.stroke(inner, with: .color(Theme.roomStrawWeave), lineWidth: 1.5 * s)
            }

            var crown = Path()
            crown.move(to: p(30, 50))
            crown.addCurve(to: p(90, 50), control1: p(30, 12), control2: p(90, 12))
            crown.addCurve(to: p(30, 50), control1: p(80, 56), control2: p(40, 56))
            crown.closeSubpath()
            ctx.fill(crown, with: .color(Theme.roomStrawCrown))
            ctx.stroke(crown, with: .color(Theme.roomLine), style: edge)

            var band = Path()
            band.move(to: p(31, 42))
            band.addCurve(to: p(89, 42), control1: p(42, 48), control2: p(78, 48))
            band.addLine(to: p(90, 50))
            band.addCurve(to: p(30, 50), control1: p(80, 56), control2: p(40, 56))
            band.closeSubpath()
            ctx.fill(band, with: .color(Theme.roomStrawBand))
            ctx.stroke(band, with: .color(Theme.roomLine), style: StrokeStyle(lineWidth: 2.5 * s, lineJoin: .round))

            var weave = Path()
            weave.move(to: p(44, 24))
            weave.addQuadCurve(to: p(76, 24), control: p(60, 16))
            weave.move(to: p(40, 33))
            weave.addQuadCurve(to: p(80, 33), control: p(60, 25))
            ctx.stroke(weave, with: .color(Theme.roomStrawWeave), style: StrokeStyle(lineWidth: 1.5 * s, lineCap: .round))
        }
        .frame(width: width, height: width * RoomSize.hatRatio)
        .accessibilityHidden(true)
    }
}

/// 牆上的鉤子，掛著編到一半的草帽。done 給 `state.hatProgress(today:)`：nil（沒在養、還是蛋）只畫空鉤子、不能點。
/// 佔的寬是 width，草帽歪 −5°。草帽是按鈕，讀屏名字「草帽」（點了講哪一句用 `RoomRule.hatLine(done)`，不給數字）。
/// 用法：`StrawHatHook(done: p, width: 132) { say() }`
struct StrawHatHook: View {
    var done: Double?
    var width: CGFloat
    var action: () -> Void

    init(done: Double?, width: CGFloat = RoomSize.hat, action: @escaping () -> Void) {
        self.done = done
        self.width = width
        self.action = action
    }

    var body: some View {
        VStack(spacing: -RoomSize.hookOverlap) {
            hook
                .zIndex(1)
            if let done {
                Button(action: action) {
                    StrawHat(done: done, width: width)
                        .rotationEffect(.degrees(RoomSize.hatTilt))
                        .frame(minHeight: Sz.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(DomyPressStyle())
                .accessibilityLabel("草帽")
            }
        }
        .frame(width: width, alignment: .top)
    }

    /// 釘在牆上的鉤子：一顆釘子、往下一個彎鉤（照畫板 hat_hook() 的 30×34）
    private var hook: some View {
        Canvas { ctx, size in
            let s: CGFloat = size.width / 30
            var bend = Path()
            bend.move(to: CGPoint(x: 15 * s, y: 12 * s))
            bend.addLine(to: CGPoint(x: 15 * s, y: 22 * s))
            bend.addCurve(to: CGPoint(x: 27 * s, y: 22 * s),
                          control1: CGPoint(x: 15 * s, y: 30 * s), control2: CGPoint(x: 27 * s, y: 30 * s))
            ctx.stroke(bend, with: .color(Theme.roomLine), style: StrokeStyle(lineWidth: 3.5 * s, lineCap: .round))
            let nail = Path(ellipseIn: CGRect(x: 10 * s, y: 2 * s, width: 10 * s, height: 10 * s))
            ctx.fill(nail, with: .color(Theme.roomNail))
            ctx.stroke(nail, with: .color(Theme.roomLine), lineWidth: 2.5 * s)
        }
        .frame(width: RoomSize.hook.width, height: RoomSize.hook.height)
        .accessibilityHidden(true)
    }
}
