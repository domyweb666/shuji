import SwiftUI

// 窗台那面牆自己的零件（docs/房間三面牆-規格.md 第二節「窗台」，A 包）。外觀元件在 RoomKit／RoomSillKit，這裡接上資料與點擊：
// 便條（窗框上那張 SillNoteButton、點開的大卡 SillNoteSheet、第二行寫什麼 SillNoteWords）、
// 蠟燭與地瓜罐 SillProps、窗戶那顆按鈕 SillWindowDoor、木櫃下半（抽屜與櫃門貼紙）SillCabinetBase。
// TodayView、TodayStage、TodayEmpty 共用。

/// 窗台自己的尺寸（RoomSize 沒有的那幾個）
enum SillSize {
    /// 便條大卡的一列多高、左右離畫面多少、壓暗多少（畫板 07）
    static let noteRow: CGFloat = 56 // domy-ignore: 畫板 07 的列高
    static let bigSide: CGFloat = 28 // domy-ignore: 畫板 07 大卡的左右邊距
    static let bigDrop: CGFloat = 70 // domy-ignore: 畫板 07 大卡離窗頂多遠
    static let dim: Double = 0.38
    /// 窗框上那張便條大概多高（兩行句子加一行小字）。牠與窗把手照這個讓位，不去量實際的高
    static let noteTall: CGFloat = 100 // domy-ignore: 估的高度，排位置用
    /// 蠟燭、罐子的底在牠站的線下面多少（跟 HomeScene 畫的同一個值）
    static let propFoot: CGFloat = 8 // domy-ignore: 插畫位置
    /// 窗把手晃一下：左右各多遠、晃多久
    static let shake: CGFloat = 5 // domy-ignore: 插畫位移
    static let shakeSeconds: Double = 0.4
}

// MARK: 便條上的字

enum SillNoteWords {
    /// 便條第二行。照狀態：放手中、今天做了且有犒賞、連漏兩天且有備案，其他是「〔習慣名〕· 做了 N 天」
    static func sub(_ state: AppState, today t: DayKey) -> String {
        guard let h: Habit = state.habit else { return "" }
        if state.letgoDaysLeft(today: t) != nil {
            if let end: String = state.letgoEndText { return "放手中，不用記 · \(end)" }
            return "放手中，不用記"
        }
        let log: DayLog? = state.log(on: t)
        if let log, log.t == .done, !h.reward.isEmpty { return "給自己：\(h.reward)" }
        if log == nil, state.consecutiveMissed(today: t) >= 2, !h.backup.isEmpty { return "不順的時候：\(h.backup)" }
        let nodes: Int = state.stats(today: t).nodes
        return "\(h.title) · \(SlimeRule.fedText(nodes: nodes))"
    }

    /// 讀屏念的整句
    static func spoken(trigger: String, floor: String) -> String {
        "便條：如果\(trigger)，我就\(floor)。"
    }
}

// MARK: 窗框上的便條

/// 窗框左上那張便條：整張是一顆按鈕，點了開大卡。寬度由外面給（`room.noteWidth`）
struct SillNoteButton: View {
    var trigger: String
    var floor: String
    var sub: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            RoomNote(trigger: trigger, floor: floor, sub: sub)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SillNoteWords.spoken(trigger: trigger, floor: floor))
        .accessibilityValue(sub)
        .accessibilityHint("點兩下打開")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

// MARK: 便條大卡

/// 便條大卡上的一列
struct SillNoteRow: Identifiable {
    var id: String
    var title: String
    /// 右邊的小字（「蠟燭不會熄」）
    var note: String? = nil
    var action: () -> Void
}

/// 點便條放大的那張紙卡（畫板 07）：壓暗 0.38，上面全文，下面幾列。點紙卡外面收起來。
/// 自己疊的一層，不是系統 sheet：讀屏當成對話框，後面的東西點不到。蓋滿窗台那一頁
struct SillNoteSheet: View {
    var trigger: String
    var floor: String
    var sub: String
    /// 停很久回來才有：「你說這是為了：…」後面那一段
    var why: String? = nil
    var rows: [SillNoteRow]
    /// 紙卡頂離這一頁的頂多遠
    var top: CGFloat
    var onClose: () -> Void

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 0) {
                    card
                        .padding(.horizontal, SillSize.bigSide)
                        .padding(.top, top)
                        .frame(maxWidth: Theme.contentMaxWidth)
                    // 紙卡下面整塊空的：點了收起來（讀屏也找得到這一顆）
                    Button(action: onClose) {
                        Color.clear
                            .frame(maxWidth: .infinity, minHeight: Sp.s12, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("收起來")
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture { onClose() }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { Theme.roomNoteInk.opacity(SillSize.dim).ignoresSafeArea() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("便條")
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose() }
    }

    private var card: some View {
        RoomNote(trigger: trigger, floor: floor, sub: sub, big: true) {
            VStack(alignment: .leading, spacing: Sp.s3) {
                if let why {
                    Text("你說這是為了：\(why)")
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.roomNoteInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ForEach(rows) { row in
                    SillNoteRowView(row: row)
                }
            }
        }
        // 點在紙卡上不算點外面
        .onTapGesture { }
    }
}

/// 大卡上的一列：紙色底、細框，高 56。紙是淺的，字固定用便條的深字
private struct SillNoteRowView: View {
    var row: SillNoteRow

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.md, style: .continuous)
        Button(action: row.action) {
            HStack(spacing: Sp.s3) {
                Text(row.title)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.roomNoteInk)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let note: String = row.note {
                    Text(note)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.roomNoteSub)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(Ty.footnote.font.weight(.semibold))
                    .foregroundStyle(Theme.roomNoteSub)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s2)
            .frame(maxWidth: .infinity, minHeight: SillSize.noteRow)
            .background(Theme.paper, in: shape)
            .overlay(shape.strokeBorder(Theme.line, lineWidth: Sz.hairline * 1.5))
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.note.map { "\(row.title)，\($0)" } ?? row.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { row.action() }
    }
}

// MARK: 蠟燭與地瓜罐

/// 窗台上的蠟燭（連續天數）與地瓜罐（這週做了幾天）：火、光暈、地瓜蓋在 HomeScene 畫的那兩樣上面，各是一顆按鈕。
/// 放在跟 HomeScene 同一塊座標裡（sky 是牠站的線離那一塊的頂多高）。沒有在養的時候罐空、蠟燭不亮。
/// 2026-12-27 兩樣都收起來了（RoomRule.sillCandle、sillJar 都是 false），這一層現在是空的；開關打開就擺回來
struct SillProps: View {
    var sky: CGFloat
    var width: CGFloat
    @Environment(Store.self) private var store
    @State private var paywall: Bool = false

    var body: some View {
        let today: DayKey = store.today
        let candle: RoomCandle = store.state.candle(today: today, full: Purchases.shared.can(.streak))
        let drops: Int = store.state.jarDrops(today: today)
        let candleY: CGFloat = sky + SillSize.propFoot - RoomSize.candle.height / 2
        let jarY: CGFloat = sky + SillSize.propFoot - RoomSize.jar.height / 2
        ZStack {
            // 2026-12-27 窗台清乾淨：蠟燭看 RoomRule.sillCandle，關著就沒有這一顆
            if RoomRule.sillCandle {
                candleButton(candle)
                    .position(x: Sp.s4 + RoomSize.candle.width / 2, y: candleY)
            }
            // 罐子也收了（RoomRule.sillJar）：兩個都關著的時候這一層是空的
            if RoomRule.sillJar {
                jarButton(drops)
                    .position(x: width - Sp.s4 - RoomSize.jar.width / 2, y: jarY)
            }
        }
        .sheet(isPresented: $paywall) { PaywallSheet(from: .streak) }
    }

    private func candleButton(_ candle: RoomCandle) -> some View {
        Button { tapCandle(candle) } label: {
            SillCandle(lit: candle.isLit, size: RoomSize.candle)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("蠟燭")
        .accessibilityValue(candleValue(candle))
    }

    private func jarButton(_ drops: Int) -> some View {
        let streak: String? = RoomRule.sillCandle ? nil
            : store.state.streakLine(today: store.today, full: Purchases.shared.can(.streak))
        let line: String = RoomRule.jarLine(drops, streak: streak)
        return Button { store.show(line) } label: {
            JellyJar(drops: drops, size: RoomSize.jar)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("地瓜罐")
        .accessibilityValue(line)
    }

    private func candleValue(_ candle: RoomCandle) -> String {
        switch candle {
        case .lit(let n): return StreakWords.line(n) ?? "亮著"
        case .off: return "連續天數關著"
        case .locked: return "連續天數在完整版"
        case .out: return "沒有亮"
        }
    }

    private func tapCandle(_ candle: RoomCandle) {
        switch candle {
        case .lit(let n):
            if let line: String = StreakWords.line(n) { store.show(line) }
        case .off:
            store.show("連續天數關著", action: "打開") { turnOn() }
        case .locked:
            store.show("連續天數在完整版", action: "看看") { paywall = true }
        case .out:
            break
        }
    }

    private func turnOn() {
        store.updateSettings { $0.streakOn = true }
    }
}

// MARK: 窗戶

/// 把手晃一下（今天還沒做就點了窗）：times 每加一，左右晃兩個來回
struct SillShake: GeometryEffect {
    var animatableData: CGFloat

    init(times: CGFloat) {
        self.animatableData = times
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x: CGFloat = SillSize.shake * sin(animatableData * CGFloat.pi * 4)
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}

/// 整扇窗是一顆按鈕「窗戶」，值「關著／開著」；把手（WindowLatch）畫在上面，不擋手指。
/// frame 是窗框在這一塊的哪裡，latch 是把手的中心（nil 不畫：窗開著的時候）。
/// ready：今天做了、窗可以開（把手多一圈環與「開窗」小籤）；aiming：瞄準中，再點一下關窗
struct SillWindowDoor: View {
    var frame: CGRect
    var latch: CGPoint?
    /// 把手在右邊窗框上（矮窗）：「開窗」小籤放在把手上面，不壓到罐子
    var latchAside: Bool = false
    var ready: Bool
    var open: Bool
    var aiming: Bool
    /// 把手晃了幾次
    var shakes: Int
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Button(action: action) {
                Color.clear
                    .frame(width: max(0, frame.width), height: max(0, frame.height))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("窗戶")
            .accessibilityValue(open ? "開著" : "關著")
            .accessibilityHint(hint)
            .accessibilityActions {
                if aiming { Button("關窗") { action() } }
            }
            .position(x: frame.midX, y: frame.midY)
            if let latch {
                WindowLatch(ready: ready, tagAbove: latchAside)
                    .modifier(SillShake(times: CGFloat(shakes)))
                    .animation(reduceMotion ? nil : Animation.linear(duration: SillSize.shakeSeconds), value: shakes)
                    .position(x: latch.x, y: latch.y)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }

    private var hint: String {
        if aiming { return "不出去玩了，留在窗台" }
        return ready ? "窗戶會打開，再把牠往下拉、放手" : ""
    }
}

// MARK: 木櫃下半

/// 木櫃上長按排下面的兩樣：抽屜面板（開抽屜）、兩扇櫃門（門上貼著拿到的成就貼紙，點了看全部）。
/// 放在最上面對齊（ZStack 的 .top）的那一塊裡；top 是那一塊的頂在這一頁的哪裡
struct SillCabinetBase: View {
    var room: RoomLayout
    var top: CGFloat
    @Environment(Store.self) private var store

    var body: some View {
        let ids: [String] = RoomRule.doorStickers(unlocked: store.achievements.unlocked)
        VStack(spacing: Sp.s3) {
            CabinetDrawer { openDrawer() }
            StickerDoors(ids: ids) { store.route = [.achievements] }
        }
        .frame(width: max(0, room.drawer.width))
        .padding(.top, max(0, room.drawer.minY - top))
    }

    private func openDrawer() {
        Haptic.select()
        RoomState.shared.drawerOpen = true
    }
}
