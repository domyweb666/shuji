import AppIntents
import SwiftUI

import UIKit
import WidgetKit

/// 小工具跟 app 用同一套 Domy 代號（Shared/DomyTokens.swift）。
/// 產品色深胡桃石墨（畫風 1，2026-12-27）：套件沒有這一組，值照抄 Shuji/App/Theme.swift 的 Theme.brand，改那邊要一起改
private let brand = DomyTheme(
    name: "walnut",
    canvas: Color(domyLight: 0xD6D0C5, domyDark: 0x2E2C28), // domy-ignore: 照抄 Theme.brand
    accent: Color(domyLight: 0x3A2E26, domyDark: 0xD9C9A8), // domy-ignore: 照抄 Theme.brand
    onAccent: Color(domyLight: 0xF3ECDF, domyDark: 0x22201D), // domy-ignore: 照抄 Theme.brand
    strong: Color(domyLight: 0x2E2520, domyDark: 0xE6DABF), // domy-ignore: 照抄 Theme.brand
    soft: Color(domyLight: 0xD9C9A8, domyDark: 0x5C5243), // domy-ignore: 照抄 Theme.brand
    tint: Color(domyLight: 0xE4DCCB, domyDark: 0x34312C), // domy-ignore: 照抄 Theme.brand
    bright: Color(domyLight: 0xD9C9A8, domyDark: 0xD9C9A8), // domy-ignore: 照抄 Theme.brand
    onBright: Color(domyLight: 0x22201D, domyDark: 0x22201D) // domy-ignore: 照抄 Theme.brand
)
private typealias Ty = DomyTokens.TypeScale
private typealias Sp = DomyTokens.Space

/// 桌面、鎖定畫面、待機模式的小工具（docs/完整版買斷-規格.md 第 1、2 項）。完整版才有：
/// 快照的 full 不是 true，所有尺寸都換成「小工具在完整版裡」那張卡，點了開 app 的付費頁。
/// 桌面那兩種（小的、中的）畫牠（畫法在 WidgetSlime.swift），今天還沒做就多一顆「做了」按鈕，按了不用開 app；
/// 養兩隻以上時中的一隻一列各一顆，小的只放今天還沒做的第一隻。按錯了回 app 復原，這裡不放復原。
/// 鎖定畫面的三種（一行字、長方形、圓形）系統不讓放按鈕，點了開 app。
/// 待機模式用小的那一個，字放大；夜間紅光時牠只留輪廓。
struct ShujiEntry: TimelineEntry {
    let date: Date
    /// 已經換過日、疊上還沒被 app 讀走的按鈕紀錄（WidgetSnapshot.resolved）
    let snap: WidgetSnapshot?
    let today: DayKey
}

/// 「做了」按鈕。跑在小工具自己的行程裡，讀不到 app 的存檔，所以只在 App Group 記一筆（WidgetPending）；
/// 系統跑完會自己重畫小工具，重畫時把這一筆疊在快照上（牠換表情、天數加一）。
/// app 回前景時讀走、記進存檔，來源標 widget（Store.takeWidgetPending）。同一隻同一天按幾次都只有一筆
struct WidgetLogIntent: AppIntent {
    static let title: LocalizedStringResource = "在小工具上記今天做了"
    /// 只給小工具的按鈕用，不列在捷徑 app 裡（那邊有 LogNodeIntent）
    static var isDiscoverable: Bool { false }
    static var openAppWhenRun: Bool { false }

    @Parameter(title: "習慣")
    var habit: String

    init() {}

    init(habit: String) {
        self.habit = habit
    }

    func perform() async throws -> some IntentResult {
        // 沒買完整版的畫面上沒有按鈕；這裡再擋一次
        guard !WidgetSnapshot.locked(WidgetSnapshot.read()) else { return .result() }
        WidgetPending.add(habit: habit, day: DayKey.today())
        return .result()
    }
}

struct ShujiProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShujiEntry {
        ShujiEntry(date: Date(), snap: .sample, today: DayKey.today())
    }

    func getSnapshot(in context: Context, completion: @escaping (ShujiEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : current())
    }

    /// 一條時間線只有現在這一格；下一次換日（凌晨四點）再重算，記了或請假就變回「還沒記」
    func getTimeline(in context: Context, completion: @escaping (Timeline<ShujiEntry>) -> Void) {
        let entry = current()
        let next = entry.today.adding(1).date(hour: 4, minute: 0) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func current() -> ShujiEntry {
        let today: DayKey = DayKey.today()
        let snap: WidgetSnapshot? = WidgetSnapshot.read()?.resolved(today: today, pending: WidgetPending.read())
        return ShujiEntry(date: Date(), snap: snap, today: today)
    }
}

struct ShujiWidgetView: View {
    @Environment(\.widgetFamily) private var family
    /// 待機模式會把小工具的底拿掉
    @Environment(\.showsWidgetContainerBackground) private var hasBackground
    @Environment(\.widgetRenderingMode) private var mode
    let entry: ShujiEntry

    private var snap: WidgetSnapshot? { entry.snap }
    private var status: WidgetSnapshot.Status { snap?.display(today: entry.today) ?? .empty }
    private var locked: Bool { WidgetSnapshot.locked(snap) }
    /// 待機模式：小的那一個、沒有底。字放大
    private var standBy: Bool { family == .systemSmall && !hasBackground }
    /// 顏色被系統抽掉的時候（鎖定畫面、待機模式夜間紅光、著色的主畫面）：按鈕改成一圈線
    private var flat: Bool { mode != .fullColor }

    /// 字串在 Shared/GlanceCopy.swift（.analytics/07 G-2 到 G-7）。還沒記時寫「已做 N 天」，不寫「第 N 天」
    private var statusText: String {
        let n = snap?.nodes ?? 0
        switch status {
        case .empty: return GlanceCopy.t(.widgetEmpty)
        case .dug: return GlanceCopy.t(.widgetDug)
        case .letgo: return GlanceCopy.t(.widgetLetGo)
        case .done: return GlanceCopy.t(.widgetDone, ["n": "\(n)"])
        case .leave: return GlanceCopy.t(.widgetLeave)
        case .none: return GlanceCopy.widgetNone(nodes: n)
        }
    }

    private var statusIsDone: Bool { status == .done }

    /// 畫得出來的一隻和牠下面的字
    private struct Look {
        let pet: WidgetSnapshot.Pet
        let shape: WidgetSlimeShape
        let kind: String
        let egg: Bool
        let lines: GlanceCopy.WidgetLines
    }

    /// 有在養、今天要做（還沒做、做了、跳過）才有。舊快照（沒有哪一隻）、還沒開始養、放手中、畢業了都是 nil，
    /// 照原本只有字的樣子
    private func look(_ p: WidgetSnapshot.Pet) -> Look? {
        guard let kind = p.slimeKind, let shape = WidgetSlimeShape.of(kind) else { return nil }
        guard let name = p.slimeName, !name.isEmpty else { return nil }
        let egg: Bool = p.slimeEgg ?? false
        guard let lines = GlanceCopy.widgetSlime(name: name, title: p.title, nodes: p.nodes,
                                                 status: p.status, egg: egg) else { return nil }
        return Look(pet: p, shape: shape, kind: kind, egg: egg, lines: lines)
    }

    /// 現在顯示的那一隻：今天還沒做的第一隻，都做了就原本那一隻（WidgetSnapshot.resolved 挑好了）
    private var pet: Look? {
        guard let s = snap else { return nil }
        return look(s.focus)
    }

    /// 畫牠。小工具上每個地方的牠都從這裡出去（之後要帶穿戴，改 WidgetSlimeView 就好）
    private func slime(_ p: Look) -> WidgetSlimeView {
        let wear = WidgetWear(hat: WidgetWear.live(p.pet.wearHat), head: WidgetWear.live(p.pet.wearHead),
                              face: WidgetWear.live(p.pet.wearFace))
        return WidgetSlimeView(shape: p.shape, kind: p.kind, egg: p.egg, asleep: p.lines.asleep,
                               wear: wear.isEmpty ? nil : wear)
    }

    var body: some View {
        Group {
            if locked {
                lockCard
            } else {
                content
            }
        }
        // 鎖卡點了開付費頁；其他的照系統預設開 app
        .widgetURL(locked ? WidgetLink.paywall : nil)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryInline:
            Text(statusText)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                if let s = snap, status != .empty {
                    Text("如果\(s.trigger)，我就\(s.floor)。")
                        .font(Ty.headline.font)
                        .lineLimit(2)
                }
                Text(statusText)
                    .font(Ty.caption.font)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryCircular:
            circular
        case .systemSmall:
            if let p = pet { smallPet(p) } else { plainView }
        case .systemMedium:
            if let rows = snap?.pets, rows.count > 1 {
                mediumRows(rows)
            } else if let p = pet {
                mediumPet(p)
            } else {
                plainView
            }
        default:
            plainView
        }
    }

    // MARK: 鎖卡

    /// 沒買完整版：每個尺寸都是這張。不放牠（付費相關的畫面不放史萊姆，準則 3-9）
    @ViewBuilder
    private var lockCard: some View {
        let title: String = GlanceCopy.t(.widgetLocked)
        let hint: String = GlanceCopy.t(.widgetLockedHint)
        switch family {
        case .accessoryInline:
            Text(title)
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "lock.fill")
                    .font(Ty.headline.font)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(title)，\(hint)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                Text(title)
                    .font(Ty.headline.font)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(hint)
                    .font(Ty.caption.font)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: Sp.s2) {
                Image(systemName: "lock.fill")
                    .font(Ty.title3.font)
                    .foregroundStyle(brand.accent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(family == .systemSmall ? Ty.headline.font : Ty.title3.font)
                    .foregroundStyle(DomyTokens.Neutral.textPrimary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text(hint)
                    .font(Ty.caption.font.weight(.semibold))
                    .foregroundStyle(brand.strong)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    // MARK: 按鈕

    /// 「做了」那一顆。low、high 是高度最少、最多多少
    private func logButton(_ p: WidgetSnapshot.Pet, text: String, low: CGFloat, high: CGFloat, wide: Bool) -> some View {
        Button(intent: WidgetLogIntent(habit: p.id)) {
            Text(text)
                .font(Ty.callout.font)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(flat ? Color.primary : brand.onAccent) // domy-ignore: 鎖定畫面與待機模式由系統上色，只能用 primary
                .padding(.horizontal, Sp.s4)
                .frame(maxWidth: wide ? .infinity : nil)
                .frame(minHeight: low, maxHeight: high)
                .background {
                    Capsule().fill(flat ? Color.clear : brand.accent)
                }
                .overlay {
                    if flat {
                        Capsule().strokeBorder(Color.primary, lineWidth: 1.5) // domy-ignore: 線寬
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(GlanceCopy.t(.widgetLogSpoken, ["title": p.title]))
    }

    // MARK: 鎖定畫面圓形

    /// 牠的臉，做完打勾。畫不出牠（還沒開始養、放手中、畢業了）就只有勾或圈
    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            if let p = pet {
                slime(p)
                    .padding(Sp.s2)
            } else {
                Image(systemName: statusIsDone ? "checkmark" : "circle.dotted")
                    .font(Ty.headline.font)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if statusIsDone, pet != nil {
                Image(systemName: "checkmark.circle.fill")
                    .font(Ty.footnote.font.weight(.bold))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(pet?.lines.spoken ?? statusText)
    }

    // MARK: 小的（待機模式也是這個）

    /// 上面牠，下面兩行。做了閉眼，右上角 zz。今天還沒做：下面改成習慣名和「今天做了」按鈕
    private func smallPet(_ p: Look) -> some View {
        VStack(spacing: Sp.s2) {
            VStack(spacing: Sp.s2) {
                slime(p)
                    .frame(maxWidth: WidgetSlimeShape.small, maxHeight: WidgetSlimeShape.smallTall)
                VStack(spacing: Sp.s1 / 2) {
                    Text(p.pet.canLog ? p.lines.bottom : p.lines.top)
                        .font(standBy ? Ty.title3.font : Ty.subheadline.font.weight(.semibold))
                        .foregroundStyle(DomyTokens.Neutral.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if !p.pet.canLog {
                        Text(p.lines.bottom)
                            .font(standBy ? Ty.subheadline.font : Ty.caption.font)
                            .foregroundStyle(DomyTokens.Neutral.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                // 字先排，剩下的高度才給牠
                .layoutPriority(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(p.lines.spoken)
            if p.pet.canLog {
                logButton(p.pet, text: GlanceCopy.t(.widgetLog), low: smallButton, high: smallButton, wide: true)
                    .layoutPriority(2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if p.lines.asleep { snore }
        }
    }

    /// 小的那顆按鈕多高
    private var smallButton: CGFloat { DomyTokens.Size.buttonCompact + Sp.s1 }

    // MARK: 中的

    /// 只養一隻：左邊牠，右邊開關句的前半與最小一步；今天還沒做下面多一顆按鈕，做了寫第幾天
    private func mediumPet(_ p: Look) -> some View {
        HStack(spacing: Sp.s5) {
            slime(p)
                .frame(width: WidgetSlimeShape.medium)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Sp.s1) {
                VStack(alignment: .leading, spacing: Sp.s1) {
                    Text(p.pet.trigger)
                        .font(Ty.footnote.font)
                        .foregroundStyle(DomyTokens.Neutral.textSecondary)
                        .lineLimit(p.pet.canLog ? 1 : 2)
                        .minimumScaleFactor(0.8)
                    Text(p.pet.floor)
                        .font(Ty.headline.font)
                        .foregroundStyle(DomyTokens.Neutral.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    if p.pet.status == .done {
                        Text("\(p.lines.top) · \(p.lines.bottom)")
                            .font(Ty.caption.font.weight(.semibold))
                            .foregroundStyle(brand.strong)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(p.lines.spoken)，\(p.pet.trigger)，\(p.pet.floor)")
                if p.pet.canLog {
                    logButton(p.pet, text: GlanceCopy.t(.widgetLog), low: DomyTokens.Size.buttonCompact,
                              high: DomyTokens.Size.buttonCompact, wide: false)
                        .padding(.top, Sp.s1)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            if p.lines.asleep { snore }
        }
    }

    /// 養兩隻以上：一隻一列，左邊牠和習慣名，右邊還沒做的是按鈕，做了的打勾寫第幾天
    private func mediumRows(_ rows: [WidgetSnapshot.Pet]) -> some View {
        VStack(spacing: Sp.s1) {
            ForEach(rows) { row in
                petRow(row)
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func petRow(_ row: WidgetSnapshot.Pet) -> some View {
        let done: Bool = row.status == .done
        let side: String = GlanceCopy.widgetRow(status: row.status, nodes: row.nodes)
        return HStack(spacing: Sp.s2) {
            HStack(spacing: Sp.s2) {
                if let p = look(row) {
                    slime(p)
                        .frame(maxWidth: rowSlime, maxHeight: rowSlime)
                }
                Text(row.title)
                    .font(Ty.subheadline.font.weight(.semibold))
                    .foregroundStyle(DomyTokens.Neutral.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: Sp.s2)
                if !row.canLog {
                    if done {
                        Image(systemName: "checkmark.circle.fill")
                            .font(Ty.caption.font)
                            .foregroundStyle(brand.accent)
                    }
                    Text(side)
                        .font(Ty.caption.font.weight(done ? .semibold : .regular))
                        .foregroundStyle(done ? brand.strong : DomyTokens.Neutral.textSecondary)
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(side.isEmpty ? row.title : "\(row.title)，\(side)")
            if row.canLog {
                logButton(row, text: GlanceCopy.t(.widgetLogShort), low: rowButtonLow, high: rowButtonHigh, wide: false)
            }
        }
    }

    /// 一列裡的牠最大多大
    private var rowSlime: CGFloat { Sp.s8 }
    /// 一列的按鈕：養到五隻時一列只剩二十幾點高，按鈕跟著縮，最多 32
    private var rowButtonLow: CGFloat { Sp.s5 }
    private var rowButtonHigh: CGFloat { Sp.s8 }

    /// 睡著的 zz
    private var snore: some View {
        (Text("z").font(Ty.headline.font.bold()) + Text("z").font(Ty.caption.font.bold()))
            .foregroundStyle(brand.accent)
            .accessibilityHidden(true)
    }

    /// 原本只有字的樣子：還沒開始養、放手中、畢業了，或快照是舊的（不知道是哪一隻）
    private var plainView: some View {
            VStack(alignment: .leading, spacing: Sp.s2) {
                Text("我的習慣")
                    .font(Ty.caption.font)
                    .foregroundStyle(brand.strong)
                if let s = snap, status != .empty {
                    (Text("如果") + Text(s.trigger).bold() + Text("，我就") + Text(s.floor).bold() + Text("。"))
                        .font(family == .systemSmall ? Ty.subheadline.font : Ty.title3.font.weight(.regular))
                        .foregroundStyle(DomyTokens.Neutral.textPrimary)
                        .lineLimit(family == .systemSmall ? 4 : 3)
                        .minimumScaleFactor(0.8)
                } else {
                    Text("打開習慣史萊姆，養一個習慣。")
                        .font(Ty.subheadline.font)
                        .foregroundStyle(DomyTokens.Neutral.textPrimary)
                }
                Spacer(minLength: 0)
                HStack(spacing: Sp.s1) {
                    Image(systemName: statusIsDone ? "checkmark.circle.fill" : "circle")
                        .font(Ty.caption.font)
                        .foregroundStyle(statusIsDone ? brand.accent : DomyTokens.Neutral.textTertiary)
                    Text(statusText)
                        .font(Ty.caption.font.weight(statusIsDone ? .semibold : .regular))
                        .foregroundStyle(statusIsDone ? brand.strong : DomyTokens.Neutral.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

@main
struct ShujiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ShujiWidget", provider: ShujiProvider()) { entry in
            ShujiWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    DomyTokens.Neutral.surface
                }
        }
        .configurationDisplayName("習慣史萊姆")
        .description("看牠今天吃了沒。放在主畫面的可以直接按「今天做了」。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline, .accessoryCircular])
    }
}
