import SwiftUI

import UIKit
import WidgetKit

/// 小工具跟 app 用同一套 Domy 代號（Shared/DomyTokens.swift），產品色梅紫
private let brand = DomyTheme.plum
private typealias Ty = DomyTokens.TypeScale

/// 桌面與鎖定畫面的小工具：開關句＋今天記了沒。
/// 桌面那兩種（小的、中的）有在養的時候畫牠（docs/史萊姆-不無聊五樣-規格.md 第三節，畫法在 WidgetSlime.swift）；
/// 鎖定畫面的只有字。
/// 沒有按鈕。原型說「開關要在生活裡，不在手機裡」，小工具是被動看到，跟這句不衝突；加按鈕就衝突了。
struct ShujiEntry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot?
    let today: DayKey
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
        ShujiEntry(date: Date(), snap: WidgetSnapshot.read(), today: DayKey.today())
    }
}

struct ShujiWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ShujiEntry

    private var snap: WidgetSnapshot? { entry.snap }
    private var status: WidgetSnapshot.Status { snap?.display(today: entry.today) ?? .empty }

    /// 字串在 Shared/GlanceCopy.swift（.analytics/07 G-2 到 G-7）。還沒記時寫「已長 N 節」，不寫「第 N 節」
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

    private var locked: Bool { snap.map { $0.full != true && $0.status != .empty } ?? false }

    /// 桌面小工具上的那一隻和牠下面的字
    private struct Pet {
        let shape: WidgetSlimeShape
        let kind: String
        let egg: Bool
        let lines: GlanceCopy.WidgetLines
        let trigger: String
        let floor: String
    }

    /// 有在養、今天要餵（還沒餵、餵過了、跳過）才有。舊快照（沒有哪一隻）、還沒開始養、放手中、畢業了都是 nil，
    /// 照原本只有字的樣子
    private var pet: Pet? {
        guard let s = snap, let kind = s.slimeKind, let shape = WidgetSlimeShape.of(kind) else { return nil }
        guard let name = s.slimeName, !name.isEmpty else { return nil }
        let egg: Bool = s.slimeEgg ?? false
        guard let lines = GlanceCopy.widgetSlime(name: name, title: s.title ?? s.floor, nodes: s.nodes,
                                                 status: status, egg: egg) else { return nil }
        return Pet(shape: shape, kind: kind, egg: egg, lines: lines, trigger: s.trigger, floor: s.floor)
    }

    var body: some View {
        if locked {
            lockedView
        } else {
            mainView
        }
    }

    @ViewBuilder
    private var lockedView: some View {
        switch family {
        case .accessoryInline:
            Text("薯記 · 完整版才有小工具")
        case .accessoryRectangular:
            Text("小工具是薯記完整版的功能")
                .font(Ty.caption.font)
                .frame(maxWidth: .infinity, alignment: .leading)
        default:
            VStack(alignment: .leading, spacing: DomyTokens.Space.s2) {
                Text("薯記").font(Ty.caption.font).foregroundStyle(DomyTokens.Neutral.textSecondary)
                Text("小工具是完整版的功能。打開薯記，設定頁可以看看。")
                    .font(Ty.subheadline.font)
                    .foregroundStyle(DomyTokens.Neutral.textPrimary)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private var mainView: some View {
        switch family {
        case .accessoryInline:
            Text("薯記 · " + statusText)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: DomyTokens.Space.s1 / 2) {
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
        case .systemSmall:
            if let p = pet { smallPet(p) } else { plainView }
        case .systemMedium:
            if let p = pet { mediumPet(p) } else { plainView }
        default:
            plainView
        }
    }

    /// 小的：上面牠，下面兩行。餵過了閉眼，右上角 zz
    private func smallPet(_ p: Pet) -> some View {
        VStack(spacing: DomyTokens.Space.s2) {
            WidgetSlimeView(shape: p.shape, kind: p.kind, egg: p.egg, asleep: p.lines.asleep)
                .frame(maxWidth: WidgetSlimeShape.small, maxHeight: WidgetSlimeShape.smallTall)
            VStack(spacing: DomyTokens.Space.s1 / 2) {
                Text(p.lines.top)
                    .font(Ty.subheadline.font.weight(.semibold))
                    .foregroundStyle(DomyTokens.Neutral.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(p.lines.bottom)
                    .font(Ty.caption.font)
                    .foregroundStyle(DomyTokens.Neutral.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            // 字先排，剩下的高度才給牠
            .layoutPriority(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .topTrailing) {
            if p.lines.asleep { snore }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(p.lines.spoken)
    }

    /// 中的：左邊牠，右邊開關句的前半與最小一步
    private func mediumPet(_ p: Pet) -> some View {
        HStack(spacing: DomyTokens.Space.s5) {
            WidgetSlimeView(shape: p.shape, kind: p.kind, egg: p.egg, asleep: p.lines.asleep)
                .frame(width: WidgetSlimeShape.medium)
            VStack(alignment: .leading, spacing: DomyTokens.Space.s1) {
                Text(p.trigger)
                    .font(Ty.footnote.font)
                    .foregroundStyle(DomyTokens.Neutral.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(p.floor)
                    .font(Ty.headline.font)
                    .foregroundStyle(DomyTokens.Neutral.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .topTrailing) {
            if p.lines.asleep { snore }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(p.lines.top)，\(p.trigger)，\(p.floor)")
    }

    /// 睡著的 zz
    private var snore: some View {
        (Text("z").font(Ty.headline.font.bold()) + Text("z").font(Ty.caption.font.bold()))
            .foregroundStyle(brand.accent)
            .accessibilityHidden(true)
    }

    /// 原本只有字的樣子：還沒開始養、放手中、畢業了，或快照是舊的（不知道是哪一隻）
    private var plainView: some View {
            VStack(alignment: .leading, spacing: DomyTokens.Space.s2) {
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
                    Text("打開薯記，養一個習慣。")
                        .font(Ty.subheadline.font)
                        .foregroundStyle(DomyTokens.Neutral.textPrimary)
                }
                Spacer(minLength: 0)
                HStack(spacing: DomyTokens.Space.s1) {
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
        .configurationDisplayName("薯記")
        .description("我的習慣，和今天餵了沒。餵一顆還是要進 app 按住。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
