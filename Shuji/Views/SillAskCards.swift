import SwiftUI

// 牠在窗台開口問的時候用到的零件（docs/房間三面牆-規格.md 第七節 E 包）。擺在哪裡由 SillAsk.swift 的 SillAskLayer 算，這裡管長相。
// 泡泡 SillAskBubble、木櫃上那一排答案 SillAskAnswerRow、蓋在木櫃上的紙卡 SillAskPaper，
// 紙卡裡的三種內容：四問 SillAskReviewCard、兩個長答案 SillAskChoiceCard、放手兩週到了 SillAskLetGoCard。

/// 這一層自己的尺寸
enum SillAskSize {
    /// 泡泡的頂離牠站的線多高（畫板 10）
    static let bubbleLift: CGFloat = 228 // domy-ignore: 插畫位置，照畫板 10
    /// 紙卡離內容左右多少
    static let cardSide: CGFloat = Sp.s3
    /// 泡泡出現時從多小長出來
    static let bubblePop: CGFloat = 0.85
}

// MARK: - 泡泡

/// 牠開口問的那一句：紙色泡泡，下面一個小尖角指著牠（長相照 SlimeBubble，字加粗、可以換行）。
/// 讀屏念「（名字）說：……」，當這個對話框的標題
struct SillAskBubble: View {
    var text: String
    /// 牠的名字；對不到是哪一隻就給 nil，讀屏只念那一句
    var name: String?

    /// 尖角是一塊轉 45 度的小方塊：多大、圓角、露出泡泡底下多少
    private static let tailSide: CGFloat = 18 // domy-ignore: 插畫尺寸，跟 SlimeBubble 一樣
    private static let tailCorner: CGFloat = 3 // domy-ignore: 插畫尺寸
    private static let tailDrop: CGFloat = 8 // domy-ignore: 插畫位置
    /// 尖角的尖端比泡泡底低多少
    static let tail: CGFloat = 12 // domy-ignore: 插畫尺寸，18 的方塊轉 45 度再往下 8
    /// 一行字的泡泡多高（不含尖角）
    static var height: CGFloat { Ty.body.lineHeight + Sp.s3 * 2 }

    private var spoken: String {
        if let name, !name.isEmpty { return "\(name)說：\(text)" }
        return text
    }

    var body: some View {
        Text(text)
            .domyType(Ty.body)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.fg)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s5)
            .padding(.vertical, Sp.s3)
            .background { shell }
            .padding(.bottom, SillAskBubble.tail)
            // 牆上的字封頂在 xxLarge
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spoken)
            .accessibilityAddTraits(.isHeader)
    }

    private var shell: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
                .fill(Theme.sheetInner)
            RoundedRectangle(cornerRadius: SillAskBubble.tailCorner, style: .continuous)
                .fill(Theme.sheetInner)
                .frame(width: SillAskBubble.tailSide, height: SillAskBubble.tailSide)
                .rotationEffect(Angle.degrees(45))
                .offset(y: SillAskBubble.tailDrop)
        }
        .compositingGroup()
        .domyShadow(DomyTokens.Elevation.level1)
    }
}

// MARK: - 木櫃上那一排答案

/// 短的答案：左邊紙色按鈕（要）、右邊細框按鈕（不要），放在長按排的位子。
/// no 給 nil 就只有一顆，寬跟長按鈕一樣、置中（「回答」）
struct SillAskAnswerRow: View {
    var yes: String
    var no: String?
    var onYes: () -> Void
    var onNo: () -> Void

    var body: some View {
        if let no {
            HStack(spacing: Sp.s3) {
                PaperButton(yes, fullWidth: true, action: onYes)
                GhostButton(no, action: onNo)
            }
        } else {
            PaperButton(yes, fullWidth: true, action: onYes)
                .frame(maxWidth: HomeSize.holdWidth)
                .frame(maxWidth: .infinity)
        }
    }
}

/// 紙卡右上的「晚點再說」：字的按鈕，可點 44
struct SillAskLaterButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("晚點再說")
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg2)
                .lineLimit(1)
                .padding(.horizontal, Sp.s2)
                .frame(minHeight: Sz.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("晚點再說")
    }
}

// MARK: - 蓋在木櫃上的紙卡

/// 紙卡：底邊貼地板線，至少 least 高（木櫃那麼高），內容比較高就往上長，最高 most，再高卡裡可以捲。
/// 內容至少拿到 least 那麼高，裡面可以放 Spacer 把東西推開
struct SillAskPaper<Content: View>: View {
    var least: CGFloat
    var most: CGFloat
    private let content: Content
    /// 量到的內容高
    @State private var fit: CGFloat = 0

    init(least: CGFloat, most: CGFloat, @ViewBuilder content: () -> Content) {
        self.least = least
        self.most = most
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        let height: CGFloat = min(max(least, fit), max(least, most))
        ScrollView {
            content
                .padding(Sp.s4)
                .frame(maxWidth: .infinity, minHeight: least, alignment: .top)
                .background {
                    GeometryReader { geo in
                        Color.clear.onChange(of: geo.size.height, initial: true) { _, v in fit = v }
                    }
                }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .frame(height: height)
        .clipShape(shape)
        .background { shape.fill(Theme.paper).domyShadow(DomyTokens.Elevation.level2) }
        .environment(\.domyOnPaper, true)
        .tint(Theme.accent)
        // 木櫃上的字封頂在 accessibility1
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

// MARK: - 四問

/// 開始四問的紙卡：題目在牠的泡泡裡（step 由外面拿去換泡泡的字），卡上是「上一步」、四段進度、「晚點再說」和七格。
/// 規則照 WeekView.swift 的 ReviewQuestions：一題一頁、點了就到下一題、沒有預設分數、四題都答了才送
struct SillAskReviewCard: View {
    var questions: [String]
    @Binding var step: Int
    var onSubmit: ([Double]) -> Void
    var later: () -> Void
    @State private var scores: [Int] = [0, 0, 0, 0]
    /// 點了格子、還沒換到下一題
    @State private var moving: Bool = false

    private var title: String {
        questions.indices.contains(step) ? questions[step] : ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBar
            Spacer(minLength: Sp.s3)
            cells
            Spacer(minLength: 0)
        }
    }

    /// 左「上一步」（第 1 題沒有）、中間四段進度、右「晚點再說」
    private var topBar: some View {
        HStack(spacing: Sp.s3) {
            if step > 0 {
                RoundIconButton("chevron.left", label: "上一步") {
                    guard !moving else { return }
                    withAnimation(Feel.transition) { step -= 1 }
                }
            }
            progress
            SillAskLaterButton(action: later)
        }
        .frame(minHeight: Sz.touch)
    }

    /// 已答與現在這題實心，還沒到的 1pt 空心段
    private var progress: some View {
        HStack(spacing: Sp.s2) {
            ForEach(0..<4, id: \.self) { i in
                segment(i <= step)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("第 \(step + 1) 題，共 4 題")
    }

    @ViewBuilder
    private func segment(_ on: Bool) -> some View {
        if on {
            Capsule().fill(Theme.accent).frame(height: Sp.s1)
        } else {
            Capsule().strokeBorder(Theme.fg2, lineWidth: Sz.hairline).frame(height: Sp.s1)
        }
    }

    private var cells: some View {
        VStack(spacing: Sp.s2) {
            SevenCells(title: title, selection: picked)
                .id("sill-cells-\(step)")
                .accessibilityIdentifier("review-q\(step + 1)")
            HStack {
                Text("完全不像")
                Spacer()
                Text("完全就是")
            }
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.fg2)
            .accessibilityHidden(true)
        }
    }

    private var picked: Binding<Int> {
        Binding<Int>(get: {
            scores.indices.contains(step) ? scores[step] : 0
        }, set: { v in
            guard !moving, scores.indices.contains(step) else { return }
            scores[step] = v
            moving = true
            Task {
                // 讓選到的那格看得見再換題
                try? await Task.sleep(for: .seconds(0.3))
                moving = false
                if step < 3 {
                    withAnimation(Feel.transition) { step += 1 }
                } else if scores.allSatisfy({ $0 >= 1 }) {
                    onSubmit(scores.map { Double($0) })
                }
            }
        })
    }
}

// MARK: - 兩個長答案

/// 答案太長、排不進木櫃那一排的（壓力週）：右上「晚點再說」，下面兩顆整排的按鈕
struct SillAskChoiceCard: View {
    var yes: String
    var no: String
    var onYes: () -> Void
    var onNo: () -> Void
    var later: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            SillAskLaterButton(action: later)
            Spacer(minLength: Sp.s1)
            VStack(spacing: Sp.s2) {
                DomyButton(yes) { onYes() }
                DomyButton(no, variant: .secondary) { onNo() }
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - 放手兩週到了

/// 放手兩週到了：題目在牠的泡泡裡，卡上憑感覺點一個天數再記下來。沒有預設天數（照 LetGoEndView）。
/// onDone 的 nil 是「記不清楚」
struct SillAskLetGoCard: View {
    var onDone: (Int?) -> Void
    /// nil 還沒選；-1 是「記不清楚」
    @State private var days: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            Text("放手兩週到了。不用翻紀錄，憑感覺回想就好。")
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.fg2)
                .fixedSize(horizontal: false, vertical: true)
            DayCountPicker(selection: $days, unsure: Copy.t(.p3unsure))
            DomyButton(days == nil ? Copy.t(.p3disabled) : Copy.t(.p3button), disabled: days == nil) {
                guard let d: Int = days else { return }
                onDone(d < 0 ? nil : d)
            }
        }
    }
}
