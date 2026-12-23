import SwiftUI
import VeggieKit

/// 習慣史萊姆接上支援對話（Shuji/SupportChat/）的地方：app 代號、官網網址、這款 app 的顏色和字型。
/// 支援對話那一包不碰這款 app 的型別，值都從這裡傳進去
enum SupportChatSetup {
    /// 網址寫錯時是 nil，設定頁就不出現那一列。
    /// 代號沿用 VeggieConfig 的 slug（shuji），要跟官網 SUPPORT_APPS 白名單一致
    static let config = URL(string: "https://domyweb.org").map {
        SupportChatConfig(appSlug: VeggieConfig.shuji.slug, baseURL: $0, appName: "習慣史萊姆")
    }

    static let style = SupportChatStyle(
        canvas: Theme.wall,
        surface: Theme.paper,
        // 支援對話把這個色直接鋪在牆上（還不能送的送出鈕、圖片還沒載好的框）：凹色在牆上看不出來，給紙
        surfaceMuted: Theme.paper,
        separator: Theme.line,
        fieldBorder: Theme.line,
        accent: Theme.accent,
        onAccent: Theme.onAccent,
        textPrimary: Theme.ink,
        textSecondary: Theme.sub,
        textDisabled: Theme.disabled,
        destructive: Theme.danger,
        titleFont: Ty.title2.font,
        bodyFont: Ty.body.font,
        footnoteFont: Ty.footnote.font
    )

    /// 設定頁那一列讀的未讀數
    static let unreadKey = SupportChatUnread.storageKey(appSlug: VeggieConfig.shuji.slug)

    /// App 打開、回到前景時問一次有沒有新回覆；還沒送過訊息就不連網，失敗就算了
    @MainActor
    static func refreshUnread() async {
        guard let config else {
            return
        }
        await SupportChatUnread.refresh(config: config)
    }
}
