import SwiftUI
import UIKit

// 成就貼紙的配色、動畫、字，和一張貼紙怎麼擺（拿到／剪影／進度環／問號）。
// 照豆鍵的成就（E:\豆鍵\.uiux\成就原型-2026-12-09）搬過來：豆鍵是深綠底，習慣史萊姆換成深梅紫到深紫褐，
// 字一樣是奶油色、重點一樣是金色。色碼只寫在 AchievementPalette；App 其他頁照原本的 Theme。

/// 成就卡、成就頁、詳情、拿到那一條的深梅紫配色，和貼紙插畫用的顏色
enum AchievementPalette {
    /// 深梅紫漸層上、下（下面偏紫褐）
    static let top = Color(domyLight: 0x4A2A3C, domyDark: 0x3E2232) // domy-ignore: 成就配色，色碼只寫在這裡
    static let bottom = Color(domyLight: 0x26141D, domyDark: 0x1C0E15) // domy-ignore: 成就配色，色碼只寫在這裡
    static let background = LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    /// 奶油色字（對 top 約 10:1；0.66 那一階約 5.5:1，小字用到這階為止；0.44 只給箭頭這種圖示）
    static let cream = fixed(0xF8EAD2) // domy-ignore: 成就配色，色碼只寫在這裡
    static let creamSecondary = cream.opacity(0.66)
    static let creamTertiary = cream.opacity(0.44)
    /// 金色：日期膠囊、按鈕、進度環、「新」
    static let gold = fixed(0xF3C969) // domy-ignore: 成就配色，色碼只寫在這裡
    static let onGold = fixed(0x2A1520) // domy-ignore: 成就配色，色碼只寫在這裡
    /// 深色底上的淡卡、淡鈕、分隔線
    static let card = Color.white.opacity(0.07)
    static let muted = Color.white.opacity(0.11)
    static let separator = cream.opacity(0.13)
    /// 沒拿到的剪影、進度環的底
    static let silhouette = Color.white
    static let ringTrack = Color.white.opacity(0.16)
    /// 拿到那一條
    static let banner = LinearGradient(colors: [fixed(0x5B3449), fixed(0x36192A)], startPoint: .top, endPoint: .bottom) // domy-ignore: 成就配色，色碼只寫在這裡
    /// 貼紙、那一條底下的影子
    static let shadow = Color.black
    /// 詳情頁貼紙後面那團光
    static let glow = cream

    // MARK: 貼紙插畫（StickerArt 用；淺深色同一組）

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

/// 一張貼紙。拿到的是原圖；沒拿到的是同一張圖壓成半透明白剪影（白邊的輪廓還在），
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
                    .shadow(color: AchievementPalette.shadow.opacity(0.36), radius: size * 0.035, x: 0, y: size * 0.04)
            } else {
                AchievementPalette.silhouette
                    .opacity(item.hidden ? 0.1 : 0.15)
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
                .foregroundStyle(AchievementPalette.cream.opacity(0.72))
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
                .stroke(AchievementPalette.ringTrack, lineWidth: line)
            Circle()
                .trim(from: 0, to: CGFloat(percent) / 100)
                .stroke(AchievementPalette.gold, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: "\(percent)%")
                .font(.system(size: size * 0.12, weight: .bold).monospacedDigit()) // domy-ignore: 插畫
                .foregroundStyle(AchievementPalette.cream)
                // 字放大時「100%」不折成兩行
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, size * 0.05) // domy-ignore: 插畫
        }
        .frame(width: size * 0.42, height: size * 0.42)
        .offset(y: size * 0.02)
    }
}

/// 深色底上的按鈕：金色實心（主要）或淡白（次要）
struct AchievementButtonStyle: ButtonStyle {
    var secondary = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        return configuration.label
            .font(Ty.headline.font)
            .multilineTextAlignment(.center)
            .foregroundStyle(secondary ? AchievementPalette.cream : AchievementPalette.onGold)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s2)
            .frame(maxWidth: .infinity, minHeight: Sz.button)
            .background(secondary ? AchievementPalette.muted : AchievementPalette.gold, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(down && !reduceMotion ? DomyTokens.Motion.pressScale : 1)
            .opacity(down && reduceMotion ? DomyTokens.Motion.pressedOpacity : 1)
            .animation(Feel.press, value: down)
    }
}

/// 金框小膠囊：日期、數到多少
struct AchievementPill: View {
    let text: String
    var color: Color = AchievementPalette.gold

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
            .foregroundStyle(AchievementPalette.onGold)
            .padding(.horizontal, Sp.s2)
            .padding(.vertical, Sp.s1 / 2)
            .background(AchievementPalette.gold, in: Capsule())
            .padding(Sp.s2)
            .accessibilityHidden(true)
    }
}
