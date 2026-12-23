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
    /// 習慣史萊姆的產品色：梅紫
    static let brand = DomyTheme.plum

    // MARK: 牠的家（介面重新規劃 2026-12-23，docs/介面重新規劃-規格.md 第二節）
    // 整個 app 只有三種材質：牆、木頭（Home-Front／Home-Sill 圖）、紙。對比用程式算過，寫在每個色後面。

    /// 牆：每一頁的底。值跟 homeWall(_:) 同一組，跟窗框圖是同一面牆
    static let wall = Color(domyLight: 0xF2E7DC, domyDark: 0x3B394A)
    /// 紙：卡片、膠囊、木櫃上的按鈕。比牆亮一階（淺 1.17:1、深 1.19:1）
    static let paper = Color(domyLight: 0xFFFAF3, domyDark: 0x474455)
    /// 線：卡內分隔線、分段控制的底。淺深都比牆暗
    static let line = Color(domyLight: 0xE6D8C6, domyDark: 0x2C2A37)
    /// 凹：紙上的次要按鈕底、進度條底、鎖住的東西。放在牆上幾乎看不出來（1.04:1），牆上的次要底用紙
    static let sunk = Color(domyLight: 0xEFE3D3, domyDark: 0x32303E)
    /// 主字：淺色對牆 12.94、對紙 15.17；深色對牆 9.77、對紙 8.21
    static let ink = Color(domyLight: 0x2A211C, domyDark: 0xF6EEE4)
    /// 次字：淺色對牆 5.41、對紙 6.35、對凹 5.21；深色對牆 6.98、對紙 5.86
    static let sub = Color(domyLight: 0x6A5A4E, domyDark: 0xD6CABE)
    /// 更淡的字：淺色對紙 4.73，對牆只有 4.03（牆上只給圖示、箭頭用，字用 sub）；深色對牆 5.53、對紙 4.64
    static let faint = Color(domyLight: 0x7D6E61, domyDark: 0xC0B4A8)
    /// 木櫃上的字與圖示（淺深同色）：對 Home-Front 白天 5.4 以上、夜晚 9.0 以上
    static let cream = hex(0xFFF3E2)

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
    /// 停用的字與圖示：淺色對紙 3.67、對牆 3.13；深色對紙 3.35、對牆 3.99（只過 3:1，要人讀的字用 sub）
    static let disabled = Color(domyLight: 0x8F8073, domyDark: 0x9D97AC)
    /// 危險字：套件的紅在牆上只有 4.39、深色紙上 3.38，各調一階。淺色對牆 4.71、對紙 5.52；深色對牆 5.61、對紙 4.72
    static let danger = Color(domyLight: 0xBC342A, domyDark: 0xFF9D93)
    static let dangerSoft = DomyTokens.Neutral.destructiveSoft
    static let shadow = DomyTokens.Neutral.shadow

    static let accent = brand.accent
    static let onAccent = brand.onAccent
    static let strong = brand.strong
    static let soft = brand.soft
    static let tint = brand.tint
    static let bright = brand.bright
    static let onBright = brand.onBright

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
    /// 輸入框的邊：淺 #8F8073（對紙 3.67、對牆 3.13）、深 #A39DB2（對紙 3.60、對牆 4.29）
    static let inputBorder = Color(domyLight: 0x8F8073, domyDark: 0xA39DB2)

    // MARK: 插畫色（Garden）開始
    // tools/check-ui-tokens.mjs 檢查：從這行到「插畫色（Garden）結束」不准引用介面的梅紫代號
    // （accent、strong、soft、tint、bright、brand）。值都寫成色碼，調介面梅紫時地瓜和花不會被一起拉走。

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
        /// 地瓜皮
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
        /// 16pt 以下的小花瓣（月曆、週卡），比 flowerPetal 深一階，對白 3.40:1
        let flowerPetalSmall: Color
        /// 花心
        let flowerCore: Color
        /// 跳過那天的空心圈（梅紫留給能按的東西，這裡用深土）
        let skipMark: Color

        /// 舊名字＝花瓣。VineView、WeekVineView、FieldView 還在用，改完再拿掉
        var flower: Color { flowerPetal }
    }

    static let gardenLight = Garden(
        soil: hex(0xB88A63), soilDeep: hex(0x94673F), looseSoil: hex(0xE3C6A2),
        grain: Color(red: 70 / 255, green: 40 / 255, blue: 15 / 255).opacity(0.18),
        leaf: hex(0x4E9F3D), leafDark: hex(0x2F7A2A), vine: hex(0x6B8E3A),
        root: Color(red: 1, green: 236 / 255, blue: 214 / 255).opacity(0.75),
        potatoSkin: hex(0x8B5A71), potatoSkip: hex(0x74485D).opacity(0.85), potatoOutline: .clear,
        ring: hex(0x7A5232), potatoRoot: hex(0xFFECD6),
        flowerPetal: hex(0xD9A7BD), flowerPetalSmall: hex(0xB97895), flowerCore: hex(0x8B5A71),
        skipMark: hex(0x94673F)
    )

    static let gardenDark = Garden(
        soil: hex(0x5A3D27), soilDeep: hex(0x3F2919), looseSoil: hex(0x5A3D27),
        grain: Color.black.opacity(0.28),
        leaf: hex(0x4A9339), leafDark: hex(0x2C6A26), vine: hex(0x5C7C33),
        root: Color(red: 1, green: 226 / 255, blue: 196 / 255).opacity(0.45),
        potatoSkin: hex(0xD7A3BB), potatoSkip: hex(0x74485D).opacity(0.85), potatoOutline: hex(0xD7A3BB),
        ring: hex(0xAC9076), potatoRoot: hex(0xFFE2C4),
        flowerPetal: hex(0xD7A3BB), flowerPetalSmall: hex(0xB97895), flowerCore: hex(0x74485D),
        skipMark: hex(0x94673F)
    )

    /// 烤好剝開的地瓜（插畫，淺深同色）：皮的切邊、肉、肉心、肉上的紋
    static let bakedRim = hex(0xFFECD6)
    static let bakedFlesh = hex(0xF0A23A)
    static let bakedCore = hex(0xFFD27A)
    static let bakedLine = hex(0xC97A1E)
    /// 剝開那塊上面寫的字（回來那天）
    static let bakedInk = hex(0x5A2E0E)

    /// 舊名字：跳過那天的地瓜。HoldButton 還在用，新程式用 garden(scheme).potatoSkip
    static let potatoSkip = gardenLight.potatoSkip

    /// 舊名字：細根、蒸氣，以前也當外圈（值沒變）。HoldButton、HoldFX 還在用；
    /// 新程式外圈用 garden(scheme).ring，細根與蒸氣用 garden(scheme).potatoRoot
    static func potatoRing(_ scheme: ColorScheme) -> Color { garden(scheme).potatoRoot }

    static func garden(_ scheme: ColorScheme) -> Garden { scheme == .dark ? gardenDark : gardenLight }

    /// 農場裡每隻史萊姆腳下那一小塊地（插畫，docs/史萊姆-農場-規格.md）。
    /// 彩度都壓低：淺色比卡底（淡梅紫）深一階，深色比卡底亮一階，史萊姆站上去才分得出來
    struct Farm {
        /// 草原：運動
        let meadow: Color
        /// 森林：閱讀、學習、寫作
        let forest: Color
        /// 月之丘：睡眠、靜心
        let moonHill: Color
        /// 池塘：喝水那類
        let pond: Color
        /// 花園：其他
        let garden: Color
    }

    static let farmLight = Farm(
        meadow: hex(0x9DB58A), forest: hex(0x6F8F76), moonHill: hex(0x5B6388),
        pond: hex(0x8FB2C4), garden: hex(0xD4A5B0)
    )

    static let farmDark = Farm(
        meadow: hex(0x5F7A54), forest: hex(0x46654F), moonHill: hex(0x4A5280),
        pond: hex(0x4F7488), garden: hex(0x8C5E6C)
    )

    static func farm(_ scheme: ColorScheme) -> Farm { scheme == .dark ? farmDark : farmLight }

    /// 今天頁的牆（HomeScene）：跟窗框圖同一面牆。夜晚壓得夠暗，白字才讀得清楚。
    /// 值跟上面的 wall 同一組；新程式用 Theme.wall，這個留給手上有 scheme 的插畫檔
    static func homeWall(_ scheme: ColorScheme) -> Color { scheme == .dark ? hex(0x3B394A) : hex(0xF2E7DC) }

    // MARK: 插畫色（Garden）結束

    /// 給地瓜小圖（深淺自動切換）
    static let vineDynamic = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? uiHex(0x5C7C33) : uiHex(0x6B8E3A)
    })
    static let leafDynamic = Color(uiColor: UIColor { tc in
        tc.userInterfaceStyle == .dark ? uiHex(0x4A9339) : uiHex(0x4E9F3D)
    })

    static func hex(_ v: UInt32) -> Color {
        Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }

    static func uiHex(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
