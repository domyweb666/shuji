import SwiftUI

// 「牠的家」共用元件（介面重新規劃 2026-12-23）。整個 app 只有一個世界：牆、木頭、紙。
// 用法與舊代號對照在 docs/介面重新規劃-規格.md 第七節；尺寸照 .uiux/介面重新規劃-2026-12-23/gen.py 的畫板。
// 這裡沒有的先看 Components.swift、DomyKit.swift 有沒有現成的（紙卡 Card、列 RowButton／RowLabel／RowSep、
// 主色主要按鈕 DomyButton、大標題 DomyScreen／DomyHeader），同一個意思只留一種元件。

/// 牠的家自己的尺寸（Domy 代號沒有的那幾個）
enum HomeSize {
    /// 長按鈕的寬
    static let holdWidth: CGFloat = 280 // domy-ignore: 畫板的長按鈕寬，套件沒有這個代號
    /// 木板（架子）的厚度
    static let plank: CGFloat = 16 // domy-ignore: 插畫尺寸
    /// 木櫃上的紙色按鈕底下那道硬邊
    static let edge: CGFloat = 3 // domy-ignore: 插畫尺寸
    /// 按鈕裡的地瓜多寬
    static let dropInButton: CGFloat = 40 // domy-ignore: 插畫尺寸
    /// 月曆格裡墊在日期後面的果凍
    static let dropOnCalendar: CGFloat = 34 // domy-ignore: 插畫尺寸
}

// MARK: 牆與紙

extension View {
    /// 牆色頁底：鋪到安全區外（狀態列、手勢條那兩條也是牆色），導覽列捲上去也是牆色。
    /// 套在每一頁最外層；包 DomyScreen 的頁已經有了，不用再套
    func wallPage() -> some View {
        self
            .background(Theme.wall.ignoresSafeArea())
            .toolbarBackground(Theme.wall, for: .navigationBar)
    }

    /// 紙卡：紙色底、圓角 20、卡內距 16，寬度撐滿。裡面是一列一列的改用 Card { RowButton… }（列自己有內距）。
    /// 卡裡的次要按鈕、籤會自動改用凹色
    func paperCard(pad: CGFloat = Sp.s4) -> some View {
        self
            .padding(pad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
            .environment(\.domyOnPaper, true)
    }

    /// 木櫃上的紙色東西底下那道硬邊（不暈開），看起來是立在木頭上的。
    /// 只套在底板形狀上（`.background { 形狀.fill(…).woodEdge() }`）；套在整顆按鈕上，字也會被投一份變成重影
    func woodEdge(_ on: Bool = true) -> some View {
        shadow(color: Theme.shadow.opacity(on ? 0.3 : 0), radius: 0, x: 0, y: HomeSize.edge)
    }
}

// MARK: 分頁膠囊

/// 最下面的分頁膠囊：深底（Theme.tabBar），選到的那一項沙色底深字，沒選到的淺字（畫風 1，2026-12-27）。可以點，高 44。
/// 擺在哪由 RootView 管（底邊離安全區 8）；左右滑照舊，兩邊同步靠 selection
struct PageTabs: View {
    var names: [String]
    @Binding var selection: Int

    static let height: CGFloat = Sz.touch
    /// 捲動內容底部要讓出多少（不含手勢條那一段）：離安全區 8、膠囊 44、上面再留 12
    static var clearance: CGFloat { Sp.s2 + height + Sp.s3 }
    /// 提示條要墊多高才不蓋到膠囊：離安全區 8、膠囊 44、兩個之間 8
    static var toastClearance: CGFloat { Sp.s2 + height + Sp.s2 }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                tab(i, name)
            }
        }
        .frame(height: PageTabs.height)
        // 影子只投在深色底板上，字與選到的那塊不投影
        .background { Capsule().fill(Theme.tabBar).domyShadow(DomyTokens.Elevation.level1) }
        // 膠囊字級封頂在 xLarge，大字的人長按看放大版
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .animation(Feel.change, value: selection)
        .accessibilityElement(children: .contain)
        // 房間三面牆（2026-12-25）：架子｜窗台｜月曆
        .accessibilityLabel("三面牆")
    }

    private func tab(_ i: Int, _ name: String) -> some View {
        let on: Bool = i == selection
        return Button {
            guard !on else { return }
            Haptic.select()
            selection = i
        } label: {
            // 選到的那塊看起來 34，上下補到可點 44
            Text(name)
                .font(Ty.subheadline.font.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(on ? Theme.tabOnInk : Theme.tabInk)
                .padding(.horizontal, Sp.s4)
                .frame(height: Sz.pickerHeight)
                .background(on ? Theme.tabOn : Color.clear, in: Capsule())
                .padding(.horizontal, Sp.s1)
                .frame(height: PageTabs.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? [.isSelected] : [])
        .accessibilityShowsLargeContentViewer()
    }
}

// MARK: 果凍滴

/// 果凍滴的外形：一顆不太圓的軟糖（畫板 drop() 的四個角）。
/// 月曆格要墊在日期後面就直接當底：`.background(色, in: JellyDropShape())`
struct JellyDropShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w: CGFloat = rect.width
        let h: CGFloat = rect.height
        // 四分之一橢圓的貝茲係數
        let k: CGFloat = 0.5523
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * w, y: rect.minY + y * h)
        }
        var path = Path()
        path.move(to: p(0.58, 0))
        path.addCurve(to: p(1, 0.56), control1: p(0.58 + 0.42 * k, 0), control2: p(1, 0.56 - 0.56 * k))
        path.addCurve(to: p(0.45, 1), control1: p(1, 0.56 + 0.44 * k), control2: p(0.45 + 0.55 * k, 1))
        path.addCurve(to: p(0, 0.62), control1: p(0.45 - 0.45 * k, 1), control2: p(0, 0.62 + 0.38 * k))
        path.addCurve(to: p(0.58, 0), control1: p(0, 0.62 - 0.62 * k), control2: p(0.58 - 0.58 * k, 0))
        path.closeSubpath()
        return path
    }
}

/// 一滴果凍。color 給這隻史萊姆的亮色（`SlimeShape.of(kind).shell`；蛋給蛋殼色）。
/// filled: true 實心（有反光與暗邊）；false 只有外圈（週報沒做的那天），空圈的 color 給 Theme.faint。
/// edge：實心的外面再疊一圈細邊（透明度 0.5、粗 1.5），給這隻史萊姆的墨色 `SlimeShape.of(kind).ink`。
/// 自帶的淡邊在深色牆上看不到、深殼那隻（黑曜石）會糊，放在牆上或深色底的要給；不給就只有自帶的淡邊。
/// 位子是 寬 size、高 size × 0.9。純裝飾，讀屏不唸
struct JellyDrop: View {
    var color: Color
    var size: CGFloat = HomeSize.dropInButton
    var filled: Bool = true
    var edge: Color? = nil

    /// 高是寬的幾成
    private static let squat: CGFloat = 0.9
    private static let outline: CGFloat = Sz.hairline * 1.5
    /// edge 那圈細邊的透明度
    private static let edgeFade: Double = 0.5

    var body: some View {
        let shape = JellyDropShape()
        let height: CGFloat = size * JellyDrop.squat
        ZStack {
            if filled {
                shape.fill(color)
                // 右下一道暗邊：整顆蓋暗，再把本色往左上挪一點蓋回去
                shape.fill(Theme.shadow.opacity(0.22))
                shape.fill(color).offset(x: -size * 0.07, y: -size * 0.1)
                // 左上的反光
                Ellipse()
                    .fill(Color.white.opacity(0.8)) // domy-ignore: 插畫的反光，淺深同色
                    .frame(width: size * 0.26, height: height * 0.2)
                    .position(x: size * 0.35, y: height * 0.28)
                // 一圈很淡的邊：殼是白色的那隻放在紙上才看得出形狀
                shape.stroke(Theme.shadow.opacity(0.16), lineWidth: Sz.hairline)
            } else {
                shape.stroke(color, lineWidth: JellyDrop.outline)
                    .padding(JellyDrop.outline / 2)
            }
        }
        .frame(width: size, height: height)
        .clipShape(shape)
        .overlay {
            // 疊在裁切外面，整圈 1.5 都看得到
            if filled, let edge {
                shape.stroke(edge.opacity(JellyDrop.edgeFade), lineWidth: JellyDrop.outline)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: 木櫃上的東西

/// 長按膠囊鈕的外觀：紙色膠囊寬 280 高 60，左邊一顆地瓜（按著慢慢烤黃）、一句字，進度從左往右填沙色（Theme.soft）。
/// 只有外觀：手勢、計時、震動、讀屏由 HoldButton.swift 包在外面接。progress 是 0…1
struct HoldPill: View {
    var title: String
    var progress: CGFloat = 0

    var body: some View {
        let filled: CGFloat = min(1, max(0, progress))
        HStack(spacing: Sp.s3) {
            FeedPotato(heat: filled)
            Text(title)
                .domyType(Ty.headline)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, Sp.s4)
        .frame(width: HomeSize.holdWidth, height: Theme.mainButton)
        // 底板（紙色＋進度）自己裁成膠囊、自己投硬邊，字與地瓜不投影（跟 PaperButton 同一種做法）
        .background {
            ZStack(alignment: .leading) {
                Theme.paper
                Theme.soft.frame(width: HomeSize.holdWidth * filled)
            }
            .clipShape(Capsule())
            .woodEdge()
        }
        // 寬高固定，字再大也只到這裡
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// 木櫃上的狀態膠囊（例：「今天做了」）：cream 細框、前面一個勾，不能按。高 60，寬度撐滿給的位子
struct DonePill: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        HStack(spacing: Sp.s2) {
            Image(systemName: "checkmark")
                .font(Ty.headline.font.weight(.bold))
                .accessibilityHidden(true)
            Text(text)
                .domyType(Ty.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(Theme.cream)
        .padding(.horizontal, Sp.s4)
        .frame(maxWidth: .infinity)
        .frame(height: Theme.mainButton)
        .overlay(Capsule().strokeBorder(Theme.cream.opacity(0.6), lineWidth: Sz.hairline * 1.5))
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .combine)
    }
}

/// 紙色按鈕：紙底、深色強調字（Theme.strong）的膠囊。
/// - large：高 60、底下有硬邊，放木櫃上（「出去玩」「先不要」「孵下一顆蛋」）。木櫃上的主要動作也用這個，深色主色底壓在深木頭上看不清楚
/// - small：高 44、沒有硬邊，放牆上（右上的「跳過」「復原」）
struct PaperButton: View {
    enum Size { case large, small }

    var title: String
    var size: Size
    var fullWidth: Bool
    var action: () -> Void

    init(_ title: String, size: Size = .large, fullWidth: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.size = size
        self.fullWidth = fullWidth
        self.action = action
    }

    var body: some View {
        let large: Bool = size == .large
        Button(action: action) {
            Text(title)
                .font((large ? Ty.headline : Ty.subheadline).font.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Theme.strong)
                .padding(.horizontal, large ? Sp.s6 : Sp.s4)
                .frame(maxWidth: fullWidth ? .infinity : nil)
                .frame(height: large ? Theme.mainButton : Sz.touch)
                // 硬邊只投在底板上；套在整顆上面字也會被投一份，看起來像重影
                .background { Capsule().fill(Theme.paper).woodEdge(large) }
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityLabel(title)
    }
}

/// 木板：大家頁的架子。用窗台那張木頭圖（Home-Sill，日夜兩版），厚 16，寬度撐滿。
/// 上面站的東西自己排在木板上緣；純裝飾，讀屏不唸
struct WoodPlank: View {
    var body: some View {
        Image("Home-Sill")
            .resizable()
            .frame(maxWidth: .infinity)
            .frame(height: HomeSize.plank)
            .clipShape(RoundedRectangle(cornerRadius: Rd.sm / 2, style: .continuous))
            .domyShadow(DomyTokens.Elevation.level1)
            .accessibilityHidden(true)
    }
}
