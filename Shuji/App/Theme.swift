import SwiftUI
import UIKit

// 介面色、字級、間距、圓角全部來自 Domy Design System（Shared/DomyTokens.swift，從 domy-design 複製，不要手改）。
// 畫面程式只准用這裡的代號，不寫色碼、字級、間距數字。田園畫布是插畫，自己的顏色留在 Garden。

typealias Sp = DomyTokens.Space
typealias Ty = DomyTokens.TypeScale
typealias Sz = DomyTokens.Size
typealias Rd = DomyTokens.Radius

/// 動作代號表：畫面的動畫曲線只從這裡取，不各寫各的。
/// 用系統內建的彈簧（跟手、可以中途打斷）。按下縮多少、變多淡照舊用 DomyTokens.Motion。
///
/// | 情境 | 動畫 | 震動 |
/// |---|---|---|
/// | 按壓可點元件 | press | 無 |
/// | 切換選項、換分頁 | change／transition | Haptic.select |
/// | 新增、數字變化 | change | 無 |
/// | 移除、撤銷、清除 | change | Haptic.remove |
/// | 記一節 | 大鈕自己的進度圈 | Haptic.holdBeat 三段漸強，最後一下最飽 |
/// | 種下去 | transition | Haptic.bloom |
/// | 拔地瓜 | open | Haptic.pull |
/// | 四問拉到兩端 | open | Haptic.edge |
/// | 捏史萊姆 | 跟手指，放開用 open 彈回 | Haptic.squeeze，按住那一下一次 |
/// | 回來開花 | 花瓣 0.8 秒慢慢開 | 無（記一節已經震過），只有一聲輕鈴 |
/// | 出錯 | 不位移 | Haptic.error，外加一句怎麼辦 |
/// | 換頁、浮層進出、狀態換場 | transition | 無 |
enum Feel {
    /// 按下、放開
    static let press = Animation.snappy
    /// 清單增刪、數字換值、列的出現消失
    static let change = Animation.snappy
    /// 換頁、提示條進出、今天的狀態換場
    static let transition = Animation.smooth
    /// 記好之後地瓜裂開
    static let open = Animation.bouncy
}

enum Theme {
    /// 習慣史萊姆的產品色：深胡桃石墨（畫風 1「收斂可愛」2026-12-27，取代梅紫）。
    /// 套件 Shared/DomyTokens.swift 沒有這一組，所以在這裡自己定；名字照舊（accent、strong…），用的畫面不用改。
    /// 小工具 ShujiWidget.swift 自己抄了一份同樣的值，改這裡要一起改；AccentColor 資產也是同一個 accent。
    /// - accent：選中的籤、主要按鈕的底、強調圖示。淺色深胡桃、深色沙色
    /// - onAccent：壓在 accent 上的字。淺 11.18、深 9.96
    /// - strong：強調字。淺色對牆 9.77、對紙 11.62、對 soft 9.18；深色對牆 10.05、對紙 8.17、對 soft 5.52
    /// - soft：長按進度、選到的籤底。淺色沙色（主字壓上去 9.96）、深色暗沙（主字 6.45）
    /// - tint：最淡的一層底（主字淺 11.91、深 10.91）
    /// - bright／onBright：亮面（淺深同色），字 9.96
    static let brand = DomyTheme(
        name: "walnut",
        canvas: Color(domyLight: 0xD6D0C5, domyDark: 0x2E2C28),
        accent: Color(domyLight: 0x3A2E26, domyDark: 0xD9C9A8),
        onAccent: Color(domyLight: 0xF3ECDF, domyDark: 0x22201D),
        strong: Color(domyLight: 0x2E2520, domyDark: 0xE6DABF),
        soft: Color(domyLight: 0xD9C9A8, domyDark: 0x5C5243),
        tint: Color(domyLight: 0xE4DCCB, domyDark: 0x34312C),
        bright: Color(domyLight: 0xD9C9A8, domyDark: 0xD9C9A8),
        onBright: Color(domyLight: 0x22201D, domyDark: 0x22201D)
    )

    // MARK: 牠的家（介面重新規劃 2026-12-23，docs/介面重新規劃-規格.md 第二節）
    // 整個 app 只有三種材質：牆、木頭（Home-Front／Home-Sill 圖）、紙。對比用程式算過，寫在每個色後面。
    // 畫風 1（2026-12-27）：牆灰米、木頭深胡桃、紙米灰、字近黑暖灰；深色是中性偏暖的深灰（不再偏紫）。

    /// 牆：每一頁的底。值跟 homeWall(_:) 同一組，跟窗框圖是同一面牆
    static let wall = Color(domyLight: 0xD6D0C5, domyDark: 0x2E2C28)
    /// 紙：卡片、木櫃上的按鈕。比牆亮一階（淺 1.19:1、深 1.23:1）
    static let paper = Color(domyLight: 0xE9E2D4, domyDark: 0x3D3A34)
    /// 線：卡內分隔線、分段控制的底。淺深都比牆暗（對牆淺 1.24、深 1.18；對紙淺 1.48、深 1.45）
    static let line = Color(domyLight: 0xC2BBAE, domyDark: 0x211F1C)
    /// 凹：紙上的次要按鈕底、進度條底、鎖住的東西。放在牆上幾乎看不出來（淺 1.04:1），牆上的次要底用紙
    static let sunk = Color(domyLight: 0xDBD4C7, domyDark: 0x282623)
    /// 主字：淺色對牆 10.59、對紙 12.61；深色對牆 11.74、對紙 9.55
    static let ink = Color(domyLight: 0x22201D, domyDark: 0xF1EBE0)
    /// 次字：淺色對牆 4.64、對紙 5.52、對凹 4.83；深色對牆 8.32、對紙 6.76、對凹 9.00
    static let sub = Color(domyLight: 0x5E574E, domyDark: 0xCFC7BA)
    /// 更淡的字：淺色對紙 4.74，對牆只有 3.98（牆上只給圖示、箭頭用，字用 sub）；深色對牆 6.56、對紙 5.34
    static let faint = Color(domyLight: 0x686157, domyDark: 0xB9B1A4)
    /// 木櫃上的字與圖示（淺深同色）：對 Home-Front 最亮處白天 8.8、夜晚 11.4；對窗台 Home-Sill 最亮處白天 4.6、夜晚 7.2
    static let cream = hex(0xE9E2D4)

    /// 主要按鈕、長按鈕、木櫃上的膠囊的高（規格第二節；套件的 Sz.button 是 52）
    static let mainButton: CGFloat = 60 // domy-ignore: 套件沒有這個代號

    // 舊代號全部指到牠的家那一組：用舊代號的畫面不用改就會跟著換
    static let canvas = wall
    static let surface = paper
    static let surfaceMuted = sunk
    static let separator = line
    static let fieldBorder = line
    static let fg = ink
    static let fg2 = sub
    static let fg3 = faint
    /// 停用的字與圖示：淺色對紙 3.79、對牆 3.19；深色對紙 3.65、對牆 4.49（只過 3:1，要人讀的字用 sub）
    static let disabled = Color(domyLight: 0x777066, domyDark: 0x99918A)
    /// 危險字：套件的紅在灰米牆上不夠，各調一階。淺色對牆 4.68、對紙 5.57；深色對牆 6.96、對紙 5.66
    static let danger = Color(domyLight: 0xA32B22, domyDark: 0xFF9D93)
    static let dangerSoft = DomyTokens.Neutral.destructiveSoft
    static let shadow = DomyTokens.Neutral.shadow

    static let accent = brand.accent
    static let onAccent = brand.onAccent
    static let strong = brand.strong
    static let soft = brand.soft
    static let tint = brand.tint
    static let bright = brand.bright
    static let onBright = brand.onBright

    // MARK: 三面牆膠囊（PageTabs，畫風 1 的深底膠囊）

    /// 膠囊的底：淺色近黑（對牆 10.59）；深色再暗一階，比牆暗（對牆 1.32，靠影子與裡面的沙色分出來）
    static let tabBar = Color(domyLight: 0x22201D, domyDark: 0x161412)
    /// 選到的那一塊（淺深同色）：對膠囊底淺 9.96、深 11.26
    static let tabOn = hex(0xD9C9A8)
    /// 選到的那一塊上的字（淺深同色）：9.96
    static let tabOnInk = hex(0x22201D)
    /// 沒選到的字（淺深同色）：對膠囊底淺 9.01、深 10.18
    static let tabInk = hex(0xC8C0B2)

    /// 分頁頁大標題離安全區上緣（多米 iOS 開發準則 3-46 的 pageTop）
    static let pageTop: CGFloat = 40 // domy-ignore: 1.6.0 的 Layout.pageTop，升複本時換掉
    /// 懸浮分頁列底下要讓出來的高度（不含安全區，ScrollView 自己會算）
    static let tabBarClearance = Sz.tabBarBottom + Sz.tabBar + Sp.s4
    /// 內容最寬多少（iPad、橫放時不要拉滿）
    static let contentMaxWidth: CGFloat = 560 // domy-ignore: 閱讀寬度上限，套件沒有這個代號

    // MARK: 彈出卡與輸入框（Domy 1.1.0 沒有這幾個代號，先放這裡）

    /// 彈出卡的卡底：牆（2026-12-23 起跟頁底同一面牆）
    static let sheetBackground = wall
    /// 彈出卡裡的格子（卡、理由格）：紙
    static let sheetInner = paper
    /// 輸入框的邊：淺 #777066（對紙 3.79、對牆 3.19）、深 #9C958B（對紙 3.82、對牆 4.70）
    static let inputBorder = Color(domyLight: 0x777066, domyDark: 0x9C958B)

    // MARK: 房間三面牆（2026-12-25，docs/房間三面牆-規格.md 第六節）
    // 都是房間裡的東西自己的顏色（便條、軟木板、帽架、銅把手、紙箱、草帽），不是字與底的介面色。
    // 畫風 1（2026-12-27）整組降彩：值不再照 .uiux/房間三面牆-2026-12-25/gen.py，以這裡為準。

    /// 便條的紙：米白，深色只調暗一階（還是淺底）。淺色對牆 1.23
    static let roomNote = Color(domyLight: 0xECE6DA, domyDark: 0xD8D1C4)
    /// 便條上的主字（淺深同色）：對便條淺 13.08、深 10.71
    static let roomNoteInk = hex(0x22201D)
    /// 便條上的次字（淺深同色）：對便條淺 5.73、深 4.69
    static let roomNoteSub = hex(0x5E574E)
    /// 軟木板的面與框：面對牆淺 1.47、深 2.35；框對淺色牆 3.81
    static let roomCork = Color(domyLight: 0xBDAA8C, domyDark: 0x6E6253)
    static let roomCorkLine = Color(domyLight: 0x7A6048, domyDark: 0x453C33)
    /// 帽架那根桿：深胡桃。對牆淺 7.40；深色亮一階才看得到（1.97）
    static let roomRail = Color(domyLight: 0x4A3628, domyDark: 0x6B5443)
    /// 銅：窗把手、抽屜把手、櫃門把手、掛鉤、便條上的膠帶（淺深同色，降彩的舊銅）。對木櫃面 5.85
    static let roomBrass = hex(0xC2A46A)
    /// 房間裡插畫的描邊（深胡桃，淺深同色）：對銅 4.76、對草帽 5.13 以上、對紙箱的籤 10.93
    static let roomLine = hex(0x4A3628)
    /// 木櫃上的框線（抽屜、櫃門）與地板線上的那道深影，用的時候配透明度
    static let roomEdge = hex(0x1A120C)
    /// 還沒拿到的明信片那格虛線、空圖釘：對牆淺 7.40、深 9.56
    static let roomEmpty = Color(domyLight: 0x4A3628, domyDark: 0xDDD5C6)
    /// 釘著明信片的圖釘（磚紅，降彩）：對軟木板淺 2.32、深 1.68；牆上的釘子
    static let roomPin = Color(domyLight: 0xA8534A, domyDark: 0xC96F64)
    static let roomNail = hex(0xB9B2AA)
    /// 明信片的白邊（印好的，淺深同色）
    static let roomCard = hex(0xFFFFFF)
    /// 草帽三色：帽簷、帽頂、編織紋（散開的草也用帽頂色）
    static let roomStraw = hex(0xD4BC85)
    static let roomStrawCrown = hex(0xC7AB6E)
    static let roomStrawWeave = hex(0xA88A4F)
    /// 草帽的帽帶（印好的灰藍，淺深同色；以前是梅紫）
    static let roomStrawBand = hex(0x4F5D7E)
    /// 草帽還沒編到的那一圈虛線：深色牆上換成淺的（對牆淺 7.40、深 8.92）
    static let roomStrawGhost = Color(domyLight: 0x4A3628, domyDark: 0xD6CEC0)
    /// 關著的窗：窗格的木條（跟窗框圖同一種深胡桃）、玻璃那一層淡白
    static let roomMullion = Color(domyLight: 0x4A3628, domyDark: 0x3E2F26)
    static let roomGlass = Color.white.opacity(0.1)
    /// 窗景上蓋的那層灰藍（HomeTune.calm 開著才蓋，把糖果色的窗景壓沉；深色是暗的藍灰）。用的時候配透明度
    static let roomHaze = Color(domyLight: 0x8D99AD, domyDark: 0x1C222D)
    /// 紙箱：箱蓋、箱身、封箱膠帶、箱上的籤（籤上的字用 roomLine）
    static let roomBoxFlap = hex(0xC9AE88)
    static let roomBox = hex(0xB89B74)
    static let roomBoxTape = hex(0xDCCFB4)
    static let roomBoxLabel = hex(0xFFFAF3)
    /// 燭火、火心、光暈（光暈用的時候配透明度）
    static let roomFlame = hex(0xFFB43B)
    static let roomFlameCore = hex(0xFFE9A8)
    static let roomGlow = hex(0xFFD678)

    // MARK: 插畫色（Garden）開始
    // tools/check-ui-tokens.mjs 檢查：從這行到「插畫色（Garden）結束」不准引用介面的主色代號
    // （accent、strong、soft、tint、bright、brand）。值都寫成色碼，調介面主色時地瓜和花不會被一起拉走。
    // 畫風 1（2026-12-27）：地瓜皮壓暗成紅褐、花從粉紅改成米色，對比用程式算過。

    /// 地瓜藤那塊畫布用的顏色（插畫，不走介面代號）。
    /// 分兩層：土、藤、葉是場景；地瓜、花、跳過圈是角色。介面元件檔不准用這裡的顏色。
    struct Garden {
        // 場景
        let soil: Color
        let soilDeep: Color
        /// 鬆土：能按的時候地瓜後面那塊亮土（A 版）。深色不畫鬆土，值跟 soil 一樣
        let looseSoil: Color
        let grain: Color
        let leaf: Color
        let leafDark: Color
        let vine: Color
        let root: Color
        // 角色
        /// 地瓜皮：淺色對鬆土 4.49；深色對深土 4.17
        let potatoSkin: Color
        /// 跳過那天的地瓜（上面的字是白的）
        let potatoSkip: Color
        /// 深色時跳過、放手中兩種地瓜的 2pt 描邊；淺色不畫（.clear）
        let potatoOutline: Color
        /// 地瓜外圈，不透明
        let ring: Color
        /// 地瓜身上的細根與蒸氣（以前跟外圈共用 potatoRing，改外圈之前先拆開）
        let potatoRoot: Color
        /// 花瓣
        let flowerPetal: Color
        /// 16pt 以下的小花瓣（月曆、週卡），比 flowerPetal 深一階，對淺色紙 3.19:1
        let flowerPetalSmall: Color
        /// 花心
        let flowerCore: Color
        /// 跳過那天的空心圈（主色留給能按的東西，這裡用深土）：對淺色紙 3.81
        let skipMark: Color
    }

    static let gardenLight = Garden(
        soil: hex(0xB88A63), soilDeep: hex(0x94673F), looseSoil: hex(0xE3C6A2),
        grain: Color(red: 70 / 255, green: 40 / 255, blue: 15 / 255).opacity(0.18),
        leaf: hex(0x4E9F3D), leafDark: hex(0x2F7A2A), vine: hex(0x6B8E3A),
        root: Color(red: 1, green: 236 / 255, blue: 214 / 255).opacity(0.75),
        potatoSkin: hex(0x7A4A3A), potatoSkip: hex(0x5E3A2E).opacity(0.85), potatoOutline: .clear,
        ring: hex(0x7A5232), potatoRoot: hex(0xFFECD6),
        flowerPetal: hex(0xD8CDB8), flowerPetalSmall: hex(0x8F7A5C), flowerCore: hex(0x7A4A3A),
        skipMark: hex(0x94673F)
    )

    static let gardenDark = Garden(
        soil: hex(0x5A3D27), soilDeep: hex(0x3F2919), looseSoil: hex(0x5A3D27),
        grain: Color.black.opacity(0.28),
        leaf: hex(0x4A9339), leafDark: hex(0x2C6A26), vine: hex(0x5C7C33),
        root: Color(red: 1, green: 226 / 255, blue: 196 / 255).opacity(0.45),
        potatoSkin: hex(0xC9A08C), potatoSkip: hex(0x5E3A2E).opacity(0.85), potatoOutline: hex(0xC9A08C),
        ring: hex(0xAC9076), potatoRoot: hex(0xFFE2C4),
        flowerPetal: hex(0xD8CDB8), flowerPetalSmall: hex(0x8F7A5C), flowerCore: hex(0x5E3A2E),
        skipMark: hex(0x94673F)
    )

    /// 烤好剝開的地瓜（插畫，淺深同色）：皮的切邊、肉、肉心、肉上的紋
    static let bakedRim = hex(0xFFECD6)
    static let bakedFlesh = hex(0xF0A23A)
    static let bakedCore = hex(0xFFD27A)
    static let bakedLine = hex(0xC97A1E)
    /// 牠吃的地瓜（FeedPotato）：紅褐皮、外框和皮上的紋（紋淺深同色）。
    /// 皮在淺色對紙 5.68、對長按進度的沙色 4.49；深色皮亮一階，對紙 3.28、對進度色 2.22（外面還有一圈深框）
    static let feedSkin = Color(domyLight: 0x7A4A3A, domyDark: 0xB07F69)
    static let feedLine = hex(0x2E1A13)

    /// 舊名字：細根、蒸氣，以前也當外圈（值沒變）。HoldButton.swift 的 PotatoFace（成就貼紙）還在用；
    /// 新程式外圈用 garden(scheme).ring，細根與蒸氣用 garden(scheme).potatoRoot
    static func potatoRing(_ scheme: ColorScheme) -> Color { garden(scheme).potatoRoot }

    static func garden(_ scheme: ColorScheme) -> Garden { scheme == .dark ? gardenDark : gardenLight }

    /// 今天頁的牆（HomeScene）：跟窗框圖同一面牆。夜晚壓得夠暗，白字才讀得清楚。
    /// 值跟上面的 wall 同一組；新程式用 Theme.wall，這個留給手上有 scheme 的插畫檔
    static func homeWall(_ scheme: ColorScheme) -> Color { scheme == .dark ? hex(0x2E2C28) : hex(0xD6D0C5) }

    // MARK: 插畫色（Garden）結束

    static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}
