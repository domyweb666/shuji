import SwiftUI

/// 「長好了」那張卡（手感第 6 點，2026-12-20）：手指按著地瓜往上拖，越往上越重，拖夠遠「啵」一聲拔出來。
/// 沒拖夠就放開會彈回土裡。讀屏、切換控制拖不了，多給一顆「挖地瓜」。
struct PullPotato: View {
    var title: String
    var onPull: () -> Void
    var onNo: () -> Void

    /// 手指往上拖了多遠；放開自己彈回 0
    @GestureState(resetTransaction: Transaction(animation: Feel.open)) private var up: CGFloat = 0
    @State private var out = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    private static let boxHeight: CGFloat = 220
    /// 土面離上緣多遠
    private static let ground: CGFloat = 150
    private static let potatoWidth: CGFloat = 160
    /// 還沒拔時地瓜中心：下半截埋在土裡
    private static let rest: CGFloat = 152
    /// 拔出來之後離原位多高
    private static let outLift: CGFloat = 84

    var body: some View {
        SheetFrame {
            Text(title)
                .domyType(Ty.title2)
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            bed
            VStack(spacing: Sp.s2) {
                if voiceOver || switchControl {
                    DomyButton("挖地瓜") { pull() }
                } else {
                    Text("按著地瓜往上拖，拔出來")
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.fg2)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, Sp.s2)
                }
                DomyButton("再種一陣子", variant: .secondary) { onNo() }
                    .disabled(out)
            }
        }
    }

    private var bed: some View {
        let garden = Theme.garden(scheme)
        let lift = out ? PullPotato.outLift : CGFloat(FeelMath.lift(Double(up)))
        return ZStack(alignment: .top) {
            PotatoView(width: PullPotato.potatoWidth)
                .offset(y: PullPotato.rest - PullPotato.potatoWidth * 0.45 - lift)
                .animation(reduceMotion ? nil : Feel.open, value: out)
            SoilFront()
                .fill(LinearGradient(colors: [garden.soil, garden.soilDeep], startPoint: .top, endPoint: .bottom))
                .frame(height: PullPotato.boxHeight - PullPotato.ground)
                .padding(.top, PullPotato.ground)
        }
        .frame(maxWidth: .infinity)
        .frame(height: PullPotato.boxHeight, alignment: .top)
        .background(Theme.sheetInner)
        .clipShape(RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
        .contentShape(Rectangle())
        // 搶在卡片自己的拖動前面，往上拖的是地瓜不是卡片
        .highPriorityGesture(
            DragGesture(minimumDistance: 0)
                .updating($up) { value, state, _ in state = max(0, -value.translation.height) }
                .onChanged { value in
                    if -value.translation.height >= CGFloat(FeelMath.pullDistance) { pull() }
                }
        )
        .accessibilityHidden(true)
    }

    /// 只拔一次。讓她看到整顆跳出來，再換到「挖出來了」那頁
    private func pull() {
        guard !out else { return }
        out = true
        Haptic.pull()
        SoundPlayer.shared.pop()
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0.2 : 0.5))
            onPull()
        }
    }
}

/// 蓋在地瓜前面的土，上緣有一點起伏
private struct SoilFront: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + 4))
        var x = rect.minX
        while x < rect.maxX + 8 {
            p.addLine(to: CGPoint(x: x, y: rect.minY + 4 + 3 * CGFloat(sin(Double(x) * 0.045))))
            x += 8
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}
