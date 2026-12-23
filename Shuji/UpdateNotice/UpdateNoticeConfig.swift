import SwiftUI

// 更新提示：App Store 上有新版本時浮出一張可以關掉的卡；更新完第一次打開，跳一次「新功能」。
// 這個資料夾自成一包，不用 app 自己的型別：Bundle ID、存檔 key、顏色、字型、新功能的內容都由外面傳進來。
//
// 搬到別款 app：
// 1. 整個 UpdateNotice/ 複製過去，只放主 app 的 target（不要放進小工具、鍵盤這類擴充）。
// 2. 照習慣史萊姆的 App/UpdateNoticeSetup.swift 寫一份接線（設定、顏色字型、設定頁那一列、測試區），照 App/WhatsNew.swift 寫一份新功能內容。
// 3. 根畫面掛 .modifier(UpdateNoticeHost(...))；打開 app 時先叫 opened(...)，再叫 await checkOnLaunch()。
//    跑測試、假資料模式不要叫這兩個。

/// 每款 app 一份
struct UpdateNoticeConfig {
    let bundleID: String
    /// App Store 的地區（iTunes Lookup 的 country），例如 tw
    let country: String
    /// App Store 上的數字 ID：只有「模擬有新版本」用，真的查到時用 Apple 回的。還沒上架就給空字串，測試鈕改開 App Store 首頁
    let storeID: String
    /// app 顯示名，例如 習慣史萊姆
    let appName: String
    /// 執行中這一版的 CFBundleShortVersionString；讀不到時是空字串，什麼都不會跳
    let version: String
    /// 這包自己的存檔 key 前綴，例如 shuji.update
    let keyPrefix: String
    /// 「看過哪一版」存在哪個 key：app 本來就有記的話沿用，現有使用者才不會亂跳
    let seenKey: String

    /// 使用者關掉「產品更新」
    var offKey: String {
        keyPrefix + ".off.v1"
    }

    /// 上次查的日子
    var dayKey: String {
        keyPrefix + ".checkedDay.v1"
    }

    /// 提示過的最新版本
    var promptedKey: String {
        keyPrefix + ".prompted.v1"
    }
}

/// 一版的新功能：幾條短句
struct WhatsNewEntry: Identifiable, Equatable {
    let version: String
    let points: [String]

    var id: String {
        version
    }
}

/// 畫面用的顏色和字型，由 app 從自己的設計代號傳進來；這包不寫死色碼和字級
struct UpdateNoticeStyle {
    let surface: Color
    let separator: Color
    let shadow: Color
    let accent: Color
    let onAccent: Color
    let textPrimary: Color
    let textSecondary: Color
    /// 「新功能」那頁的大標
    let pageTitleFont: Font
    /// 提示卡的標題、主按鈕
    let titleFont: Font
    /// 內文、次按鈕
    let bodyFont: Font
    /// 右上 ✕
    let iconFont: Font
    /// 提示卡從哪一邊出來：畫面下半是主要操作的 app（習慣史萊姆的地瓜要按住）放上面，其他放下面
    let edge: VerticalEdge
    /// 提示卡離那一邊（安全區）多遠：讓開 app 自己浮在那裡的按鈕、頁點
    let edgeGap: CGFloat
}

/// 這包自己的間距與尺寸。數值都落在全家的刻度上，觸控目標 44
enum UpdateNoticeMetric {
    static let touch: CGFloat = 44
    static let gapXS: CGFloat = 4
    static let gapS: CGFloat = 8
    static let gapM: CGFloat = 12
    static let gapL: CGFloat = 16
    static let gapXL: CGFloat = 24
    static let radius: CGFloat = 14
    static let cardRadius: CGFloat = 24
    static let hairline: CGFloat = 1
    static let shadowOpacity: Double = 0.14
    static let shadowRadius: CGFloat = 12
    static let shadowY: CGFloat = 8
    static let pressDim: Double = 0.6
    private static let fadeSeconds: Double = 0.15
    /// 卡片浮上來、收下去（感知時長寫明，不過頭）
    static let motion = Animation.spring(response: 0.34, dampingFraction: 1)
    /// 減少動態時只淡入淡出
    static let fade = Animation.easeInOut(duration: fadeSeconds)
}

/// 這包畫面上的字
enum UpdateNoticeText {
    static let title = "有新版本"
    static let open = "前往 App Store"
    static let later = "之後再說"
    static let close = "關閉"
    static let toggle = "產品更新"
    static let done = "好"
    static let testGroup = "測試（App Store 正式版看不到）"
    static let testUpdate = "模擬有新版本"
    static let testWhatsNew = "模擬剛更新完"
    static let testClear = "清除更新提示紀錄"
    static let testCleared = "已清除更新提示紀錄"
    /// 「模擬剛更新完」而這一版還沒寫內容時用
    static let demoPoints = ["這是示範文字，這一版還沒寫新功能", "真的更新時，沒寫內容就不會跳這一頁"]

    static func body(app: String, version: String) -> String {
        "\(app) \(version) 可以更新了"
    }

    static func whatsNew(app: String, version: String) -> String {
        "\(app) \(version) 的新功能"
    }
}
