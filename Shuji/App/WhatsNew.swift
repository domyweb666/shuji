import Foundation

/// 每一版的新功能（蔬菜家族共用規格：每版最多三點）。更新後第一次打開跳一次。
///
/// 每次發版怎麼加：
/// 1. 在 all 的最上面加一筆 WhatsNewEntry，新的放最前面。
/// 2. version 跟 Xcode 專案的 MARKETING_VERSION 一模一樣（例如 "1.1"）。只認這一版：1.1.1 沒寫就不跳，不會拿 1.1 的來用。
/// 3. points 最多三句，照這一版真的有的功能寫。
/// 沒寫這一版、或 points 是空的：更新後什麼都不跳。剛裝好的人一律不跳。
///
/// 範例：
///     WhatsNewEntry(version: "1.1", points: [
///         "設定多了「支援對話」，可以直接寫意見給多米",
///         "App Store 有新版本時會提醒你",
///     ]),
enum WhatsNew {
    /// 1.0 還沒上架，沒有「更新上來的人」，先不寫
    static let all: [WhatsNewEntry] = []
}
