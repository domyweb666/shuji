import SwiftUI

// 習慣史萊姆的手錶 app（docs/完整版買斷-規格.md「3 Apple Watch 按住記錄」）。
// 只有一個畫面：牠、習慣那一句、一顆按住的鈕。不放設定、紀錄、新增。
// 這個 target 只編 ShujiWatch/ 和 WatchShared/ 兩個資料夾，編不到手機 app 的檔。

@main
struct ShujiWatchApp: App {
    @State private var model = WatchModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(model)
        }
        .onChange(of: scenePhase) { _, phase in
            // 抬手回來：重算今天（凌晨四點換日），順便把沒送到的補送
            if phase == .active { model.wake() }
        }
    }
}
