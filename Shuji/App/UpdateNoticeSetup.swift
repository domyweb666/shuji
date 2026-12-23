import SwiftUI
import VeggieKit

/// 習慣史萊姆接上更新提示（Shuji/UpdateNotice/）的地方：Bundle ID、存檔 key、習慣史萊姆的顏色和字型、設定頁那一列和測試區。
/// 更新提示那一包不碰習慣史萊姆的型別，習慣史萊姆的值都從這裡傳進去。新功能的內容在 App/WhatsNew.swift
@MainActor
enum UpdateNoticeSetup {
    static let notice = UpdateNotice(
        config: UpdateNoticeConfig(
            bundleID: "org.domyweb.shuji",
            country: "tw",
            // 還沒上架、沒有數字 ID：空字串，「模擬有新版本」的按鈕改開 App Store 首頁。上架後填 VeggieSetup 的 appStoreID 就會跟著有
            storeID: VeggieConfig.shuji.appStoreID ?? "",
            appName: VeggieConfig.shuji.name,
            version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
            keyPrefix: "shuji.update",
            seenKey: "shuji.update.seenVersion.v1"
        ),
        entries: WhatsNew.all,
        defaults: .standard,
        now: { Date() },
        load: { try await UpdateLookup.load($0) }
    )

    static let style = UpdateNoticeStyle(
        surface: Theme.surface,
        separator: Theme.separator,
        shadow: Theme.shadow,
        accent: Theme.accent,
        onAccent: Theme.onAccent,
        textPrimary: Theme.fg,
        textSecondary: Theme.fg2,
        pageTitleFont: Ty.title2.font,
        titleFont: Ty.headline.font,
        bodyFont: Ty.body.font,
        iconFont: Ty.subheadline.font.weight(.semibold),
        // 放上面：今天頁下半是要按住的地瓜，卡片不能蓋到它
        edge: .top,
        edgeGap: Sp.s2
    )

    /// 單元測試、截圖測試把 app 當宿主跑起來時是 true：不記「看過哪一版」，也不連 App Store
    static let underTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// 打開 app（冷啟動）時叫一次：更新後第一次打開跳「新功能」，然後在背景查 App Store 有沒有新版本。
    /// freshInstall＝從沒種過（首次設定那一頁）：只記下這一版，不跳
    static func launched(freshInstall: Bool) async {
        guard !underTest else {
            return
        }
        notice.opened(freshInstall: freshInstall, canShow: true)
        await notice.checkOnLaunch()
    }
}

/// 設定頁「一般」的「產品更新」：關掉就不查新版本、不跳提示
struct UpdateNoticeRow: View {
    @ObservedObject var notice: UpdateNotice

    var body: some View {
        VeggieToggleRow(
            icon: "bell.badge", title: UpdateNoticeText.toggle,
            isOn: Binding(get: { notice.enabled }, set: { notice.setEnabled($0) })
        )
        .padding(.horizontal, Sp.s4)
    }
}

/// 設定頁最下面的測試區：只有開發版和 TestFlight 看得到（UpdateNotice.testable）
struct UpdateNoticeTestGroup: View {
    let notice: UpdateNotice
    let onCleared: () -> Void

    var body: some View {
        DomySection(title: UpdateNoticeText.testGroup) {
            RowButton(text: UpdateNoticeText.testUpdate, chevron: false, tone: .action) { notice.pretendUpdate() }
            RowSep()
            RowButton(text: UpdateNoticeText.testWhatsNew, chevron: false, tone: .action) { notice.pretendUpdated() }
            RowSep()
            RowButton(text: UpdateNoticeText.testClear, chevron: false, tone: .action) {
                notice.clearRecords()
                onCleared()
            }
        }
    }
}
