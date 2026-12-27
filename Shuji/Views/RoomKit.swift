import SwiftUI
import Observation

// 「房間三面牆」共用元件（2026-12-25，docs/房間三面牆-規格.md 第六節；實際簽名在同一份文件第十節）。
// 這個檔：尺寸代號 RoomSize、版面 RoomLayout、牆與地板 RoomWall／RoomFloor、開關 RoomState、環境值 \.sillAsking、
// 便條 RoomNote、「新」NewBadge、木櫃上的細框按鈕 GhostButton。
// 窗台上的在 RoomSillKit.swift，架子牆的在 RoomShelfKit.swift，月曆牆的在 RoomCalendarKit.swift。
// 都只有外觀：手勢與讀屏名字由用的人加（有 action 的那幾個自帶按鈕與一個預設名字，外面再加一次會蓋掉）。
// 形狀、尺寸照 .uiux/房間三面牆-2026-12-25/gen.py；顏色在 Theme.swift「房間三面牆」那一段。

/// 房間自己的尺寸（Domy 代號沒有的那幾個）。都是插畫尺寸，畫面檔只准用這裡的代號
enum RoomSize {
    // 版面
    /// 地板線離分頁膠囊那一條（bottomInset）多高
    static let floorGap: CGFloat = 24
    /// 踢腳板：壓在地板線上的那道深影
    static let baseboard: CGFloat = 6
    /// 地板比木櫃暗多少
    static let floorDim: Double = 0.14
    /// 木櫃高：8＋成長條 22＋12＋長按排 60＋12＋抽屜 52＋12＋櫃門 65
    /// （2026-12-27 多一行成長條，木櫃比原本的 213 高 30，窗跟著矮 30）
    static let cabinet: CGFloat = 243
    /// 木櫃上、長按排上面那一行成長條多高
    static let growRow: CGFloat = 22
    /// 牠站的線到木櫃頂（跟 TodayStage.strip 同一個值）
    static let strip: CGFloat = 36
    /// 抽屜面板、櫃門多高
    static let drawer: CGFloat = 52
    static let doors: CGFloat = 65
    /// 窗最高多少，多的留給窗上的牆
    static let windowTallest: CGFloat = 460
    /// 牆矮於這個高度（牆頂到地板線），軟木板改一列
    static let corkTwoRows: CGFloat = 620

    // 便條
    static let noteLeft: CGFloat = 32
    static let noteDrop: CGFloat = 22
    /// 窗矮於這個高度（iPhone SE）：便條貼到窗框頂，窗把手換到右邊窗框上，位子讓給牠
    static let shortWindow: CGFloat = 320
    static let noteDropShort: CGFloat = 6
    /// 矮窗（多米 2026-12-27：SE 上牠太小）：牠頭上沒東西的時候，可以往上躲進便條下緣後面這麼多。
    /// 便條畫在牠前面，字不會被蓋到。改回 0 就是原本的大小
    static let noteTuck: CGFloat = 28
    /// 矮窗的墊布跟著牠縮：牠的位子這麼寬時墊布是原尺寸，再窄就照比例縮，最小縮到幾成
    static let clothFits: CGFloat = 190
    static let clothSmallest: CGFloat = 0.6
    static let noteNarrowest: CGFloat = 168
    static let noteWidest: CGFloat = 220
    static let noteShare: CGFloat = 0.5
    static let notePad: CGFloat = 14
    static let noteBigTop: CGFloat = 28
    static let noteCorner: CGFloat = 3
    static let noteTilt: Double = -2.5
    static let noteBigTilt: Double = -1
    static let tape = CGSize(width: 52, height: 17)
    static let tapeBig = CGSize(width: 74, height: 22)
    static let tapeFade: Double = 0.82

    // 「新」
    static let badge: CGFloat = 20
    static let badgeEdge: CGFloat = 2

    // 窗台
    /// 蠟燭、果凍罐的圖多大（跟 HomeScene 畫的一樣大）
    static let candle = CGSize(width: 50, height: 52)
    static let jar = CGSize(width: 52, height: 63)
    /// 罐子裡一滴多寬（罐寬的幾成）
    static let jarDrop: CGFloat = 0.224
    /// 窗把手：可點的範圍、銅條、提示環的線、「開窗」小籤
    static let latch: CGFloat = 44
    static let latchBar = CGSize(width: 12, height: 30)
    static let latchRing: CGFloat = 3
    static let latchTag: CGFloat = 28
    static let latchGap: CGFloat = 10
    /// 銅件的描邊
    static let brassEdge: CGFloat = 2.5
    /// 抽屜把手、櫃門把手
    static let drawerPull = CGSize(width: 56, height: 14)
    static let doorPull = CGSize(width: 8, height: 26)
    /// 木櫃上的框線粗細、櫃門上的貼紙多大、櫃門左右留多少
    static let cabinetLine: CGFloat = 2
    static let sticker: CGFloat = 44
    static let doorPad: CGFloat = 6

    // 架子牆
    /// 軟木板：高是寬的幾成（兩列／一列）、框多粗、框到明信片、明信片之間、白邊、圖釘
    static let corkRatio: CGFloat = 0.58
    static let corkRatioOneRow: CGFloat = 0.34
    static let corkFrame: CGFloat = 6
    static let corkPad: CGFloat = 11
    static let corkGap: CGFloat = 14
    static let cardEdge: CGFloat = 4
    static let cardCorner: CGFloat = 3
    static let pin: CGFloat = 12
    /// 帽架：桿多粗、掛鉤、桿的兩頭各縮多少、一件多大、戴著的那格虛線框
    static let rail: CGFloat = 10
    static let railInset: CGFloat = 16.5
    static let outfit: CGFloat = 44
    static let outfitPicked = CGSize(width: 56, height: 44)
    /// 穿戴的小圖至少照幾個單位寬來裁（太小的東西才不會放得比帽子還大）
    static let outfitLeastSpan: Double = 30
    /// 紙箱
    static let box = CGSize(width: 112, height: 74)
    /// 紙箱的底壓過地板線多少、離左邊多少
    static let boxSink: CGFloat = 18
    static let boxLeft: CGFloat = 24

    // 月曆牆
    /// 掛曆：釘子、釘子到紙、梅紫裝訂條、裝訂孔、紙的圓角、月份列、星期列、每列、底部翻頁鈕
    static let nail: CGFloat = 12
    static let bind: CGFloat = 18
    static let bindHole: CGFloat = 10
    static let bindInset: CGFloat = 40
    static let calendarCorner: CGFloat = 8
    static let calendarSide: CGFloat = 26
    static let monthRow: CGFloat = 48
    static let weekRow: CGFloat = 20
    static let dayRow: CGFloat = 40
    /// 牆高有剩的時候，一列最高長到多高
    static let dayRowTall: CGFloat = 54
    static let flipRow: CGFloat = 44
    /// 一疊信：整疊、一個信封、信封的線、右下那滴果凍
    static let letters = CGSize(width: 224, height: 156)
    static let envelope = CGSize(width: 204, height: 132)
    static let envelopeCorner: CGFloat = 6
    static let envelopeLine: CGFloat = 2
    static let letterDrop: CGFloat = 26
    /// 草帽：預設多寬、高是寬的幾成、歪幾度、鉤子多大、帽子往上疊進鉤子多少
    static let hat: CGFloat = 132
    static let hatRatio: CGFloat = 70.0 / 120.0
    static let hatTilt: Double = -5
    static let hook = CGSize(width: 30, height: 34)
    static let hookOverlap: CGFloat = 17
}

/// 三面牆共用的版面：地板線、木櫃、牠站的線、窗、牆頂在哪（都是那一頁自己的座標，原點在畫面左上角）。
/// size 是畫面寬高，top 是上安全區，bottomInset 讀 `\.domyBottomInset`（分頁膠囊加手勢條）。
/// 用法：`let room = RoomLayout(size: geo.size, top: top, bottomInset: inset)`
struct RoomLayout: Equatable {
    var size: CGSize
    var top: CGFloat
    var bottomInset: CGFloat

    init(size: CGSize, top: CGFloat, bottomInset: CGFloat) {
        self.size = size
        self.top = top
        self.bottomInset = bottomInset
    }

    /// 地板那一條多高（RoomWall 畫在最底下的那一條）
    var floorHeight: CGFloat { bottomInset + RoomSize.floorGap }
    /// 地板線。393×852 的畫板是 730，iPhone SE 是 579
    var floorY: CGFloat { size.height - floorHeight }
    /// 木櫃上緣；木櫃下緣就是地板線
    var cabinetTop: CGFloat { floorY - RoomSize.cabinet }
    /// 牠站的線（窗台面）。畫板 451，SE 300
    var sky: CGFloat { cabinetTop - RoomSize.strip }
    /// 牆頂：軟木板頂、掛曆的釘子
    var wallTop: CGFloat { top + Sp.s4 }
    /// 牆頂到地板線
    var wallHeight: CGFloat { floorY - wallTop }
    /// 軟木板幾列：牆夠高兩列，不夠一列
    var corkRows: Int { wallHeight < RoomSize.corkTwoRows ? 1 : 2 }

    /// 窗框底（照 HomeWindow.of 的算法：塞到窗台後面一點）
    var windowBottom: CGFloat { sky - HomeScene.sillRise + Sp.s1 }
    /// 窗框頂：安全區下 20；窗高超過 460 的時候往下讓，多的留給窗上的牆
    var windowTop: CGFloat { max(top + Sp.s5, windowBottom - RoomSize.windowTallest) }
    var windowHeight: CGFloat { max(0, windowBottom - windowTop) }
    /// HomeScene、HomeWindow.of 要的 sky：把 HomeScene 放在 y = windowTop 的時候，牠站的線離那一塊的頂多高
    var sceneSky: CGFloat { sky - windowTop }

    /// 內容最寬多少（大螢幕封頂，牆色照樣鋪滿）與它的左緣
    var contentWidth: CGFloat { min(size.width, Theme.contentMaxWidth) }
    var contentLeft: CGFloat { (size.width - contentWidth) / 2 }

    /// 成長條那一行：木櫃頂往下 8，高 22，左右 20
    var growRow: CGRect {
        CGRect(x: contentLeft + Sz.screenMargin, y: cabinetTop + Sp.s2,
               width: max(0, contentWidth - Sz.screenMargin * 2), height: RoomSize.growRow)
    }

    /// 長按排：成長條下 12，高 60，左右 20
    var holdRow: CGRect {
        let above: CGRect = growRow
        return CGRect(x: above.minX, y: above.maxY + Sp.s3, width: above.width, height: Theme.mainButton)
    }

    /// 抽屜面板：長按排下 12，高 52
    var drawer: CGRect {
        let row: CGRect = holdRow
        return CGRect(x: row.minX, y: row.maxY + Sp.s3, width: row.width, height: RoomSize.drawer)
    }

    /// 兩扇櫃門：抽屜下 12，高 65，下緣就是地板線
    var doors: CGRect {
        let above: CGRect = drawer
        return CGRect(x: above.minX, y: above.maxY + Sp.s3, width: above.width, height: RoomSize.doors)
    }

    /// 窗框上的便條：寬是畫面寬的一半（168…220），左上角在窗頂往下 22、左 32
    var noteWidth: CGFloat {
        min(RoomSize.noteWidest, max(RoomSize.noteNarrowest, size.width * RoomSize.noteShare))
    }
    var noteOrigin: CGPoint {
        CGPoint(x: contentLeft + RoomSize.noteLeft, y: windowTop + noteDrop)
    }
    /// 便條離窗框頂多遠
    var noteDrop: CGFloat { short ? RoomSize.noteDropShort : RoomSize.noteDrop }

    /// 窗很矮（iPhone SE）
    var short: Bool { windowHeight < RoomSize.shortWindow }
}

// MARK: 牆與地板

/// 一面牆：牆色鋪滿，最底下一條地板（高是 `\.domyBottomInset` 加 24），地板線上壓一道踢腳板的深影。
/// 外面的人包直向 ScrollView 並給 minHeight ＝ 畫面高；內容不超高時地板貼底，三面牆同一條線，超高時地板跟著內容走。
/// floor: false 不畫地板（木櫃自己畫到底的時候）。
/// 用法：`ScrollView { RoomWall { 牆上的東西 }.frame(minHeight: geo.size.height) }`
struct RoomWall<Content: View>: View {
    var floor: Bool
    private let content: Content
    @Environment(\.domyBottomInset) private var bottomInset

    init(floor: Bool = true, @ViewBuilder content: () -> Content) {
        self.floor = floor
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            if floor {
                RoomFloor(height: bottomInset + RoomSize.floorGap)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Theme.wall)
    }
}

/// 地板：木櫃下面那一條。用木櫃同一張木頭圖（Home-Front）靠下取樣、壓暗一點，最上面一道 6 點深影（踢腳板）。
/// 寬度撐滿，純裝飾。用法：`RoomFloor(height: room.floorHeight)`
struct RoomFloor: View {
    var height: CGFloat

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: max(0, height))
            .background(alignment: .bottom) {
                Image("Home-Front")
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .overlay(Theme.shadow.opacity(RoomSize.floorDim))
            .overlay(alignment: .top) {
                Theme.roomEdge.opacity(0.28)
                    .frame(height: RoomSize.baseboard)
            }
            .accessibilityHidden(true)
    }
}

// MARK: 開關

/// 房間裡自己疊的兩層開著沒：抽屜（DrawerTray.swift）、便條大卡（NoteSheet）。開著的時候 RootView 把分頁膠囊藏起來。
/// 用法：`RoomState.shared.drawerOpen = true`
@MainActor
@Observable
final class RoomState {
    static let shared = RoomState()

    /// 抽屜拉開了
    var drawerOpen: Bool = false
    /// 便條大卡開著
    var noteOpen: Bool = false

    /// 這兩層有一層開著：分頁膠囊要藏
    var coversTabs: Bool { drawerOpen || noteOpen }

    init() {}

    /// 兩層都收起來（截圖測試每張開拍前叫一次）
    func reset() {
        drawerOpen = false
        noteOpen = false
    }
}

private struct SillAskingKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    /// 牠正在窗台開口問（SillAskLayer 在畫）：為真時窗台不畫長按排與泡泡，那一排留給牠的答案。RootView 設
    var sillAsking: Bool {
        get { self[SillAskingKey.self] }
        set { self[SillAskingKey.self] = newValue }
    }
}

// MARK: 便條

/// 便條：淺黃的紙、上面一段膠帶，「如果〔時機〕，我就〔最小一步〕。」加一行小字。寬度撐滿給的位子，自己歪一點（小 −2.5°、大 −1°）。
/// - 小的（窗框上）：句子最多 3 行、小字 1 行，超過截斷。
/// - big: true（便條大卡）：小字在上、句子放大不截斷；extra 是接在句子下面的東西（那三列），會照淺色畫（紙是淺的）。
/// 用法：`RoomNote(trigger: h.trigger, floor: h.floor, sub: line).frame(width: room.noteWidth)`
/// 大卡：`RoomNote(trigger: t, floor: f, sub: line, big: true) { 三列 }`
struct RoomNote<Extra: View>: View {
    var trigger: String
    var floor: String
    var sub: String
    var big: Bool
    private let extra: Extra

    init(trigger: String, floor: String, sub: String, big: Bool = false, @ViewBuilder extra: () -> Extra) {
        self.trigger = trigger
        self.floor = floor
        self.sub = sub
        self.big = big
        self.extra = extra()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: big ? Sp.s5 : 0) {
            words
            extra
                .environment(\.colorScheme, .light)
        }
        .padding(.top, big ? RoomSize.noteBigTop : Sp.s4)
        .padding(.horizontal, big ? Sp.s5 : RoomSize.notePad)
        .padding(.bottom, big ? Sp.s5 : Sp.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { paper }
        .overlay(alignment: .top) { tapeStrip }
        .rotationEffect(.degrees(big ? RoomSize.noteBigTilt : RoomSize.noteTilt))
        // 便條上的字封頂在 xxLarge，再大看大卡
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    private var paper: some View {
        RoundedRectangle(cornerRadius: RoomSize.noteCorner, style: .continuous)
            .fill(Theme.roomNote)
            .domyShadow(DomyTokens.Elevation.level2)
    }

    private var tapeStrip: some View {
        let size: CGSize = big ? RoomSize.tapeBig : RoomSize.tape
        return Rectangle()
            .fill(Theme.roomBrass.opacity(RoomSize.tapeFade))
            .frame(width: size.width, height: size.height)
            .rotationEffect(.degrees(3))
            .offset(y: -size.height / 2)
            .accessibilityHidden(true)
    }

    @ViewBuilder private var words: some View {
        if big {
            VStack(alignment: .leading, spacing: Sp.s2) {
                subLine
                sentence
                    .font(Ty.title2.font.weight(.regular))
                    .lineSpacing(Ty.title2.lineSpacing)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            VStack(alignment: .leading, spacing: Sp.s2) {
                sentence
                    .font(Ty.subheadline.font)
                    .lineSpacing(Ty.subheadline.lineSpacing)
                    .lineLimit(3)
                subLine
            }
        }
    }

    /// 「如果〔時機〕，我就〔最小一步〕。」時機與最小一步是深字，其他是次字
    private var sentence: Text {
        let lead: Text = Text("如果").foregroundStyle(Theme.roomNoteSub)
        let when: Text = Text(trigger).fontWeight(.semibold).foregroundStyle(Theme.roomNoteInk)
        let mid: Text = Text("，\n我就").foregroundStyle(Theme.roomNoteSub)
        let what: Text = Text(floor).fontWeight(.semibold).foregroundStyle(Theme.roomNoteInk)
        let end: Text = Text("。").foregroundStyle(Theme.roomNoteSub)
        return lead + when + mid + what + end
    }

    @ViewBuilder private var subLine: some View {
        if !sub.isEmpty {
            Text(sub)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.roomNoteSub)
                .lineLimit(big ? 2 : 1)
                .minimumScaleFactor(0.8)
        }
    }
}

extension RoomNote where Extra == EmptyView {
    init(trigger: String, floor: String, sub: String, big: Bool = false) {
        self.init(trigger: trigger, floor: floor, sub: sub, big: big, extra: { EmptyView() })
    }
}

// MARK: 「新」與細框按鈕

/// 「新」的小籤：梅紫底白字、外面一圈白邊，高 20。掛在明信片、架上的紀念品右上角（位置由用的人用 overlay 擺）。
/// 讀屏不唸，「新」要寫進那樣東西自己的名字裡。用法：`.overlay(alignment: .topTrailing) { NewBadge().offset(x: 10, y: -12) }`
struct NewBadge: View {
    var body: some View {
        Text("新")
            .font(Ty.caption.font.weight(.bold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Sp.s2)
            .frame(height: RoomSize.badge)
            .background(Theme.accent, in: Capsule())
            .overlay(Capsule().strokeBorder(Theme.onAccent, lineWidth: RoomSize.badgeEdge))
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityHidden(true)
    }
}

/// 木櫃上的次要按鈕：cream 細框膠囊、cream 字，高 60，寬度撐滿給的位子。跟 PaperButton 並排用（「養成了」｜「還沒」）。
/// 用法：`GhostButton("還沒") { no() }`
struct GhostButton: View {
    var title: String
    var action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Ty.headline.font.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Theme.cream)
                .padding(.horizontal, Sp.s4)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.mainButton)
                .overlay(Capsule().strokeBorder(Theme.cream.opacity(0.7), lineWidth: Sz.hairline * 1.5))
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityLabel(title)
    }
}
