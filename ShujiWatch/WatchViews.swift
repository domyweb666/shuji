import SwiftUI
import WatchKit

// 手錶的畫面。一隻一頁，養多隻上下滑。
// 尺寸只在這個檔用，集中放在 WatchSize。

enum WatchSize {
    /// 牠最高多高
    static let slime: CGFloat = 62
    /// 只有一句話的畫面上面那隻（比一隻一頁的小）
    static let noteSlime: CGFloat = 48
    /// 按住的鈕、做完那一條的高（手錶上手指按得到的最小高度是 44）
    static let pill: CGFloat = 44
    static let gap: CGFloat = 6
    static let side: CGFloat = 8
    /// 按住要多久
    static let hold: Double = 1.5
}

struct WatchRootView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        if let state = model.state {
            if !state.full {
                // 上面畫牠（紫水晶，紫色那隻），下面那一句；斷在逗號後面，「上買」不會孤在第二行
                WatchNote(text: "手錶在完整版裡，\n請在 iPhone 上買", kind: "taro")
            } else if model.pets.isEmpty {
                WatchNote(text: "還沒開始養。先在 iPhone 上養一隻。")
            } else {
                TabView {
                    ForEach(model.pets) { pet in
                        WatchPetPage(pet: pet)
                    }
                }
                .tabViewStyle(.verticalPage)
            }
        } else {
            WatchNote(text: "先打開 iPhone 上的習慣史萊姆一次，這裡就會出現你養的那隻。")
        }
    }
}

/// 只有一句話的畫面（沒買、還沒養、還沒連過手機）
/// kind：有給就在那句話上面畫那一種的牠（小一點，純裝飾，讀屏不念）
struct WatchNote: View {
    var text: String
    var kind: String? = nil

    var body: some View {
        VStack(spacing: WatchSize.gap) {
            if let kind {
                WatchSlimeView(look: WatchSlimeLook.of(kind), egg: false, happy: false)
                    .frame(maxHeight: WatchSize.noteSlime)
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.body)
                .multilineTextAlignment(.center)
                // 小錶面一行放不下的時候先縮一點字，不多斷一行
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, WatchSize.side)
    }
}

/// 一隻一頁：牠、習慣那一句、按住的鈕（做完換成做完的樣子）
struct WatchPetPage: View {
    @Environment(WatchModel.self) private var model
    var pet: WatchPet

    var body: some View {
        let look: WatchSlimeLook = WatchSlimeLook.of(pet.kind)
        VStack(spacing: WatchSize.gap) {
            WatchSlimeView(look: look, egg: pet.egg, happy: pet.status == .done)
                .frame(maxHeight: WatchSize.slime)
            Text(pet.line)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            switch pet.status {
            case .open:
                WatchHoldPill(tint: look.body) {
                    if model.record(pet.id) {
                        WKInterfaceDevice.current().play(.success)
                    }
                }
            case .done:
                WatchStatePill(text: "今天做了", symbol: "checkmark", tint: look.body)
            case .skip:
                WatchStatePill(text: "今天跳過了", symbol: nil, tint: look.body)
            case .rest:
                WatchStatePill(text: "現在不用記", symbol: nil, tint: look.body)
            }
        }
        .padding(.horizontal, WatchSize.side)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(pet.name)
    }
}

/// 按住的鈕：按著的時候顏色從左邊填過來，按滿 1.5 秒算數。中途放開就退回去
struct WatchHoldPill: View {
    var tint: Color
    var done: () -> Void
    @State private var filled: CGFloat = 0

    var body: some View {
        Text("做完按住")
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: WatchSize.pill)
            .background {
                ZStack {
                    Color.white.opacity(0.18)
                    tint.opacity(0.7)
                        .scaleEffect(x: filled, y: 1, anchor: .leading)
                }
                .clipShape(Capsule())
            }
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: WatchSize.hold, maximumDistance: 40) {
                filled = 0
                done()
            } onPressingChanged: { pressing in
                withAnimation(pressing ? .linear(duration: WatchSize.hold) : .easeOut(duration: 0.2)) {
                    filled = pressing ? 1 : 0
                }
            }
            .accessibilityElement()
            .accessibilityLabel("記今天做了")
            .accessibilityAddTraits(.isButton)
            // 讀屏開著按不了那麼久，點兩下就記
            .accessibilityAction { done() }
    }
}

/// 不能按的那一條：今天做了、今天跳過了、現在不用記
struct WatchStatePill: View {
    var text: String
    var symbol: String?
    var tint: Color

    var body: some View {
        HStack(spacing: WatchSize.gap) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.headline.weight(.bold))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(tint)
        .frame(maxWidth: .infinity)
        .frame(height: WatchSize.pill)
        .overlay(Capsule().strokeBorder(tint.opacity(0.6), lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }
}
