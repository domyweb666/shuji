import SwiftUI
import UIKit

// 成就貼紙的配色、動畫、字，和一張貼紙怎麼擺（拿到／剪影／進度環／問號）。
// 貼紙的畫法照豆鍵的成就（E:\豆鍵\.uiux\成就原型-2026-12-09）。
// 2026-12-23 介面重新規劃：原本的深梅紫漸層卡拿掉，成就卡、成就頁、詳情、拿到那一條都跟 App 其他頁同一套
// （牆 Theme.wall、紙 Theme.paper、字 Theme.ink／sub、重點用梅紫 Theme.strong／accent），顏色直接用 Theme。
// AchievementPalette 只剩貼紙插畫自己的顏色。

/// 貼紙插畫用的顏色（StickerArt 用；淺深色同一組）。介面的顏色不放這裡，用 Theme
enum AchievementPalette {
    /// 金色（插畫）
    static let gold = fixed(0xF3C969) // domy-ignore: 成就配色，色碼只寫在這裡

    /// die-cut 白邊
    static let paper = fixed(0xFFFCF5) // domy-ignore: 成就配色，色碼只寫在這裡
    /// 粗黑線（偏紫的深褐，跟梅紫地瓜搭）
    static let ink = fixed(0x3A1D2B) // domy-ignore: 成就配色，色碼只寫在這裡
    static let blush = fixed(0xF29AB0) // domy-ignore: 成就配色，色碼只寫在這裡
    static let leaf = fixed(0x6DBE4B) // domy-ignore: 成就配色，色碼只寫在這裡
    static let leafDark = fixed(0x3E8E2F) // domy-ignore: 成就配色，色碼只寫在這裡
    static let wood = fixed(0xF1D3A2) // domy-ignore: 成就配色，色碼只寫在這裡
    static let woodDark = fixed(0xC9935A) // domy-ignore: 成就配色，色碼只寫在這裡
    static let goldDeep = fixed(0xE0A93B) // domy-ignore: 成就配色，色碼只寫在這裡
    static let red = fixed(0xE5534B) // domy-ignore: 成就配色，色碼只寫在這裡
    static let pink = fixed(0xF4A6BE) // domy-ignore: 成就配色，色碼只寫在這裡
    static let orange = fixed(0xF29B38) // domy-ignore: 成就配色，色碼只寫在這裡
    static let teal = fixed(0x4FA3A5) // domy-ignore: 成就配色，色碼只寫在這裡
    static let soil = fixed(0xB88A63) // domy-ignore: 成就配色，色碼只寫在這裡
    static let basket = fixed(0xD69A57) // domy-ignore: 成就配色，色碼只寫在這裡
    static let basketDark = fixed(0x9C6532) // domy-ignore: 成就配色，色碼只寫在這裡
    static let basketInside = fixed(0x5A3420) // domy-ignore: 成就配色，色碼只寫在這裡

    private static func fixed(_ hex: UInt32) -> Color {
        Color(uiColor: UIColor(domyHex: hex))
    }
}

/// 成就的動畫。換場用 Feel；Feel 沒有的照豆鍵 AchievementMotion 的秒數定在這裡
enum AchievementMotion {
    /// 拿到那一條滑下來、收起來
    static let banner = Feel.transition
    /// 大貼紙放開手彈回原本的角度（Feel.open 就是 0.5 秒、彈 0.3）
    static let settle = Feel.open
    /// 新拿到的貼紙「啪」貼上來；等全螢幕蓋上來再開始
    static let stick = Animation.spring(duration: 0.62, bounce: 0.35).delay(0.2)
    /// 「啪」那一下大約落在第幾秒（震動對這個時間）
    static let stickLands = 0.45
    /// 那一條幾秒後自己收
    static let bannerSeconds = 5.0
}

/// 成就畫面上的字。成就名稱、條件在 ShujiAchievements
enum AchievementText {
    static let title = "成就"
    static let seeAll = "所有成就"
    static let secretName = "？？？"
    static let secretCondition = "先不說。碰到了就知道。"
    static let newTag = "新"
    static let notYet = "還沒拿到"
    static let close = "關閉"
    static let hintGot = "拖著轉轉看，光會跟著走"
    static let hintLocked = "還沒拿到，也可以拿起來轉"
    static let bannerHint = "點一下拿起來看"
    static let footnote = "只數做了的，不數連續。斷了也不會拿走。"

    /// 「3／16 張」
    static func score(_ got: Int, of total: Int) -> String {
        "\(got)／\(total) 張"
    }

    static func bannerTitle(_ a: VeggieAchievement) -> String {
        "拿到新貼紙：\(a.title)"
    }

    /// 秘密的沒拿到時不說名稱
    static func shownName(_ a: VeggieAchievement, got: Bool) -> String {
        a.hidden && !got ? secretName : a.title
    }

    static func shownCondition(_ a: VeggieAchievement, got: Bool) -> String {
        a.hidden && !got ? secretCondition : a.detail
    }

    /// 語音朗讀：「三十節，已拿到，2026年12月9日」「三十節，還沒拿到，累積記 30 節，進度百分之 46」
    static func spoken(_ a: VeggieAchievement, date: Date?, progress: VeggieProgress?) -> String {
        if let date {
            return "\(a.title)，已拿到，\(date.formatted(date: .long, time: .omitted))"
        }
        if a.hidden {
            return "秘密貼紙，還沒拿到"
        }
        var text = "\(a.title)，還沒拿到，\(a.detail)"
        if let progress {
            text += "，進度百分之 \(progress.percent)"
        }
        return text
    }

    /// 「2026/12/09」：詳情頁的日期膠囊
    static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d/%02d/%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 「12/09」：設定頁那一排的小卡
    static func shortDay(_ date: Date) -> String {
        String(day(date).dropFirst(5))
    }

    /// 「14／30」：沒拿到的累積型給原始數字
    static func count(_ p: VeggieProgress) -> String {
        "\(p.shownValue.formatted())／\(p.goal.formatted())"
    }
}

/// 一張貼紙。拿到的是原圖；沒拿到的是同一張圖壓成淡色剪影（白邊的輪廓還在，紙上、凹色上、牆上都看得出形狀），
/// 累積型疊一圈進度環，秘密的疊一個問號。圖不給語音朗讀，名稱和狀態由外面那一層唸
struct StickerView: View {
    let item: VeggieAchievement
    let got: Bool
    let size: CGFloat
    /// 進度環；nil 不畫環
    var progress: VeggieProgress? = nil

    var body: some View {
        ZStack {
            if got {
                StickerArt(id: item.id)
                    .shadow(color: Theme.shadow.opacity(0.2), radius: size * 0.035, x: 0, y: size * 0.04)
            } else {
                Theme.faint
                    .opacity(item.hidden ? 0.24 : 0.36)
                    .mask { StickerArt(id: item.id) }
                mark
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var mark: some View {
        if item.hidden {
            Text(verbatim: "?")
                .font(.system(size: size * 0.4, weight: .bold, design: .rounded)) // domy-ignore: 插畫
                .foregroundStyle(Theme.sub)
                .offset(y: size * 0.02)
        } else if let progress, progress.goal > 1 {
            StickerProgressRing(percent: progress.percent, size: size)
        }
    }
}

/// 剪影中間的一圈進度和百分比
private struct StickerProgressRing: View {
    let percent: Int
    let size: CGFloat

    var body: some View {
        let line = size * 0.06
        ZStack {
            Circle()
                .stroke(Theme.paper, lineWidth: line)
            Circle()
                .trim(from: 0, to: CGFloat(percent) / 100)
                .stroke(Theme.accent, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: "\(percent)%")
                .font(.system(size: size * 0.12, weight: .bold).monospacedDigit()) // domy-ignore: 插畫
                .foregroundStyle(Theme.ink)
                // 字放大時「100%」不折成兩行
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, size * 0.05) // domy-ignore: 插畫
        }
        .frame(width: size * 0.42, height: size * 0.42)
        .offset(y: size * 0.02)
    }
}

/// 成就詳情的按鈕：梅紫實心（主要，高 60）或紙色（次要，放牆上）
struct AchievementButtonStyle: ButtonStyle {
    var secondary = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        return configuration.label
            .font(Ty.headline.font)
            .multilineTextAlignment(.center)
            .foregroundStyle(secondary ? Theme.ink : Theme.onAccent)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s2)
            .frame(maxWidth: .infinity, minHeight: secondary ? Sz.button : Theme.mainButton)
            .background(secondary ? Theme.paper : Theme.accent, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(down && !reduceMotion ? DomyTokens.Motion.pressScale : 1)
            .opacity(down && reduceMotion ? DomyTokens.Motion.pressedOpacity : 1)
            .animation(Feel.press, value: down)
    }
}

/// 細框小膠囊：日期（深梅紫）、數到多少（次字）
struct AchievementPill: View {
    let text: String
    var color: Color = Theme.strong

    var body: some View {
        Text(text)
            .font(Ty.caption.font.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(color)
            .padding(.horizontal, Sp.s2 + Sp.s1 / 2)
            .padding(.vertical, Sp.s1)
            .overlay {
                Capsule()
                    .strokeBorder(color, lineWidth: Sz.hairline * 1.5)
            }
    }
}

/// 卡片右上角的「新」
struct AchievementNewTag: View {
    var body: some View {
        Text(AchievementText.newTag)
            .font(Ty.caption.font.weight(.bold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Sp.s2)
            .padding(.vertical, Sp.s1 / 2)
            .background(Theme.accent, in: Capsule())
            .padding(Sp.s2)
            .accessibilityHidden(true)
    }
}
