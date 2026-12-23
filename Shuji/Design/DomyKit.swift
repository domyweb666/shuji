import SwiftUI

// Domy Design System 的 SwiftUI 版元件（照 domy-design/src/components 的規格）。
// 套件目前只有 Swift 代號、沒有 Swift 元件，所以先在習慣史萊姆本地組；之後第二款原生 App 也要用，再搬進套件。

// MARK: 字級、陰影、按下效果

extension View {
    /// 套 Domy 字級（跟著系統字級縮放，含中文行高）
    func domyType(_ style: DomyTypeStyle) -> some View {
        font(style.font).lineSpacing(style.lineSpacing)
    }

    func domyShadow(_ e: DomyShadow) -> some View {
        shadow(color: Theme.shadow.opacity(e.opacity), radius: e.radius, x: 0, y: e.y)
    }

    /// 輸入框外觀：標籤放框外，框是紙底細邊；正在打字變產品色，出錯變紅
    func domyField(focused: Bool = false, error: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.md, style: .continuous)
        let border = error ? Theme.danger : (focused ? Theme.accent : Theme.inputBorder)
        return self
            .domyType(Ty.body)
            .foregroundStyle(Theme.fg)
            .tint(Theme.accent)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(minHeight: Sz.field)
            .background(Theme.surface, in: shape)
            .overlay(shape.strokeBorder(border, lineWidth: (error || focused) ? Sz.hairline * 1.5 : Sz.hairline))
    }
}

/// 一般按下：縮小一點；開了「減少動態」就改成變淡
struct DomyPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        configuration.label
            .scaleEffect(down && !reduceMotion ? DomyTokens.Motion.pressScale : 1)
            .opacity(down && reduceMotion ? DomyTokens.Motion.pressedOpacity : 1)
            .animation(Feel.press, value: down)
    }
}

/// 列按下去整列變凹色（列都在紙卡上）
struct DomyRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? Theme.surfaceMuted : Color.clear)
            .animation(Feel.press, value: configuration.isPressed)
    }
}

// MARK: 按鈕

/// 一個畫面最多一顆 primary。危險操作用 destructive，不用產品色。
/// 停用時請換字（例：「四題都點一下才能記」），不要只靠顏色變淡。
/// 大小：large 高 60（一頁的主要動作，規格第二節）、regular 高 52、compact 高 36（可點 44）。
/// 次要鈕與停用鈕的底：放在牆上是紙、放在紙卡上是凹（看 domyOnPaper）。
/// 木櫃上不要用 primary（梅紫壓在木頭上看不清楚），用 HomeKit 的 PaperButton。
struct DomyButton: View {
    enum Variant { case primary, secondary, plain, quiet, destructive }
    enum Size { case large, regular, compact }

    var title: String
    var variant: Variant
    var size: Size
    var fullWidth: Bool
    var disabled: Bool
    var action: () -> Void
    @Environment(\.domyOnPaper) private var onPaper

    init(_ title: String, variant: Variant = .primary, size: Size = .regular,
         fullWidth: Bool? = nil, disabled: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.variant = variant
        self.size = size
        self.fullWidth = fullWidth ?? (size != .compact && variant != .plain && variant != .quiet)
        self.disabled = disabled
        self.action = action
    }

    private var isText: Bool { variant == .plain || variant == .quiet }

    private var colors: (bg: Color, fg: Color) {
        // 牆上的次要底用紙，紙卡上的用凹
        let quietFill: Color = onPaper ? Theme.sunk : Theme.paper
        // 停用的字用 fg2（對紙 6.35／5.86、對凹 5.21／8.02），停用鈕上寫的是要人照做的話，要讀得清楚
        if disabled { return (isText ? .clear : quietFill, Theme.fg2) }
        switch variant {
        case .primary: return (Theme.accent, Theme.onAccent)
        case .secondary: return (quietFill, Theme.fg)
        case .plain: return (.clear, Theme.strong)
        case .quiet: return (.clear, Theme.fg2)
        case .destructive: return (Theme.dangerSoft, Theme.danger)
        }
    }

    var body: some View {
        Button(action: action) { label }
        .buttonStyle(DomyPressStyle())
        .disabled(disabled)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private var label: some View {
        let c = colors
        let height: CGFloat = size == .compact ? Sz.buttonCompact : (size == .large ? Theme.mainButton : Sz.button)
        if isText {
            // 文字按鈕可以換行（長句提示），可點範圍至少 44
            Text(title)
                .domyType(size == .compact ? Ty.subheadline : Ty.callout)
                .fontWeight(variant == .plain ? .semibold : .regular)
                .foregroundStyle(c.fg)
                .multilineTextAlignment(.center)
                .padding(.horizontal, Sp.s2)
                .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: Sz.touch)
                .contentShape(Rectangle())
        } else {
            Text(title)
                .domyType(size == .compact ? Ty.callout : Ty.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(c.fg)
                .padding(.horizontal, size == .compact ? Sp.s4 : Sp.s6)
                .frame(maxWidth: fullWidth ? .infinity : nil)
                .frame(height: height)
                .background(c.bg, in: Capsule())
                .frame(minHeight: Sz.touch)
                .contentShape(Capsule())
        }
    }
}

/// 頂列圓鈕：紙色圓 44×44、圖示 17pt、可點 44。全 app 只有這一種。
/// 上一步一律 `RoundIconButton("chevron.left", label: "上一步")`；關掉用 "xmark"。
/// 放在紙卡上時圓換成凹色，不然會跟卡底同色。
struct RoundIconButton: View {
    var systemName: String
    var label: String
    var action: () -> Void
    @Environment(\.domyOnPaper) private var onPaper

    init(_ systemName: String, label: String, action: @escaping () -> Void) {
        self.systemName = systemName
        self.label = label
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(Ty.headline.font)
                .foregroundStyle(systemName == "xmark" ? Theme.fg2 : Theme.fg)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .frame(width: Sz.iconButton, height: Sz.iconButton)
                .background(onPaper ? Theme.sunk : Theme.paper, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(label)
        .accessibilityShowsLargeContentViewer()
    }
}

// MARK: 畫面外框

private struct DomyInSheetKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// 是不是在彈出卡裡（SheetFrame、.fullSheet() 會設成 true）。
    /// 2026-12-23 起卡底跟頁底同一面牆、卡內格子跟卡片同一種紙，顏色不用再看這個；留著給版面判斷用
    var domyInSheet: Bool {
        get { self[DomyInSheetKey.self] }
        set { self[DomyInSheetKey.self] = newValue }
    }
}

private struct DomyOnPaperKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// 是不是放在紙上（Card、.paperCard() 會設成 true；整張彈出卡是紙底的自己設）。
    /// 次要按鈕、籤、圓鈕的底：牆上用紙 Theme.paper，紙上用凹 Theme.sunk
    var domyOnPaper: Bool {
        get { self[DomyOnPaperKey.self] }
        set { self[DomyOnPaperKey.self] = newValue }
    }
}

private struct DomyBottomInsetKey: EnvironmentKey {
    static let defaultValue: CGFloat = Sp.s8
}

extension EnvironmentValues {
    /// 捲動內容底部要留多少（三個分頁頁由 RootView 設成 PageTabs.clearance 加手勢條那一段）
    var domyBottomInset: CGFloat {
        get { self[DomyBottomInsetKey.self] }
        set { self[DomyBottomInsetKey.self] = newValue }
    }
}

/// 畫面外框：牆色頁底、左右 20 邊距、大標題（頂端離安全區 40）、區塊之間 24
struct DomyScreen<Trailing: View, Content: View>: View {
    var title: String?
    var sub: String?
    var trailing: Trailing
    var content: Content
    @Environment(\.domyBottomInset) private var bottomInset

    init(title: String? = nil, sub: String? = nil,
         @ViewBuilder trailing: () -> Trailing,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.sub = sub
        self.trailing = trailing()
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Sp.s6) {
                if let title {
                    DomyHeader(title: title, sub: sub) { trailing }
                }
                content
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, title == nil ? Sp.s2 : Theme.pageTop)
            .padding(.bottom, bottomInset)
            .frame(maxWidth: Theme.contentMaxWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .wallPage()
    }
}

extension DomyScreen where Trailing == EmptyView {
    init(title: String? = nil, sub: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(title: title, sub: sub, trailing: { EmptyView() }, content: content)
    }
}

/// 大標題＋一行副標，右邊可以放一個小東西（例：旅行中）
struct DomyHeader<Trailing: View>: View {
    var title: String
    var sub: String?
    var trailing: Trailing

    init(title: String, sub: String? = nil, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.sub = sub
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Sp.s3) {
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(title)
                    .domyType(Ty.largeTitle)
                    .foregroundStyle(Theme.fg)
                    .accessibilityAddTraits(.isHeader)
                if let sub {
                    Text(sub)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.numericText())
                        .animation(Feel.change, value: sub)
                }
            }
            Spacer(minLength: 0)
            trailing
        }
    }
}

extension DomyHeader where Trailing == EmptyView {
    init(title: String, sub: String? = nil) {
        self.init(title: title, sub: sub) { EmptyView() }
    }
}

// MARK: 分組

/// 分組：標題＋一張紙卡＋卡下的說明。相關的列放進同一個 Section，不要每列各包一張卡。
struct DomySection<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s2) {
            if let title { SectionTitle(title) }
            Card { content }
            if let footer, !footer.isEmpty { Foot(footer) }
        }
    }
}

/// 設定列：開關
struct DomyToggleRow: View {
    var label: String
    var mini: String? = nil
    @Binding var isOn: Bool
    var disabled: Bool = false

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                Text(label).domyType(Ty.body).foregroundStyle(Theme.fg)
                if let mini {
                    Text(mini).domyType(Ty.footnote).foregroundStyle(Theme.fg2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(Theme.accent)
        .disabled(disabled)
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s2)
        .frame(minHeight: Sz.row)
        .opacity(disabled ? DomyTokens.Motion.pressedOpacity : 1)
    }
}

/// 設定列：產品色膠囊（淡底＋深字），點了開選單
struct DomyPickerRow<V: Hashable>: View {
    var label: String
    var options: [V]
    @Binding var selection: V
    var title: (V) -> String

    var body: some View {
        HStack(spacing: Sp.s3) {
            Text(label).domyType(Ty.body).foregroundStyle(Theme.fg)
            Spacer(minLength: 0)
            Menu {
                Picker(label, selection: $selection) {
                    ForEach(options, id: \.self) { v in Text(title(v)).tag(v) }
                }
            } label: {
                HStack(spacing: Sp.s2) {
                    Text(title(selection)).domyType(Ty.callout)
                    Image(systemName: "chevron.up.chevron.down").font(Ty.caption.font)
                }
                .foregroundStyle(Theme.strong)
                .padding(.horizontal, Sp.s3)
                .frame(height: Sz.pickerHeight)
                .background(Theme.soft, in: Capsule())
                // 膠囊看起來 34，上下補到可點 44
                .frame(minHeight: Sz.touch)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(label)：\(title(selection))")
            .accessibilityHint("點兩下更改")
        }
        .padding(.horizontal, Sp.s4)
        .frame(minHeight: Sz.row)
    }
}

// MARK: 數字

struct DomyStat: Identifiable {
    var value: String
    var unit: String? = nil
    var label: String
    var id: String { label }
}

/// 統計數字，一張紙卡（卡內距 16）。預設一列 2 格；紀錄頁、畢業頁的三個數字給 columns: 3。
/// 數字用 Title 1，單位縮一級
struct DomyStatGrid: View {
    var items: [DomyStat]
    /// 一列幾格
    var columns: Int = 2

    private var perRow: Int { max(1, columns) }

    private var rows: [[DomyStat]] {
        stride(from: 0, to: items.count, by: perRow).map { Array(items[$0..<min($0 + perRow, items.count)]) }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        VStack(alignment: .leading, spacing: Sp.s4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: Sp.s3) {
                    ForEach(row) { cell($0) }
                    ForEach(row.count..<perRow, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 0) } // domy-ignore: 最後一列沒滿的補空位
                }
            }
        }
        .padding(Sp.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: shape)
    }

    private func cell(_ it: DomyStat) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1 / 2) {
            (Text(it.value).font(Ty.title1.font) + Text(it.unit.map { " " + $0 } ?? "").font(Ty.headline.font))
                .foregroundStyle(Theme.fg)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
                .animation(Feel.change, value: it.value)
            Text(it.label).domyType(Ty.subheadline).foregroundStyle(Theme.fg2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(it.label)：\(it.value)\(it.unit ?? "")")
    }
}

/// 一行就講完的摘要
struct DomyInfoStrip: View {
    var text: String
    @Environment(\.domyOnPaper) private var onPaper

    var body: some View {
        Text(text)
            .domyType(Ty.subheadline)
            .foregroundStyle(Theme.fg2)
            .multilineTextAlignment(.center)
            .padding(.vertical, Sp.s2)
            .padding(.horizontal, Sp.s4)
            .background(onPaper ? Theme.sunk : Theme.paper, in: RoundedRectangle(cornerRadius: Rd.md, style: .continuous))
            .frame(maxWidth: .infinity)
    }
}

/// 空狀態：說清楚這裡會出現什麼
struct DomyEmptyState: View {
    var icon: String? = nil
    var title: String
    var detail: String? = nil

    var body: some View {
        VStack(spacing: Sp.s3) {
            if let icon {
                Image(systemName: icon)
                    .font(Ty.title2.font)
                    .foregroundStyle(Theme.accent)
                    .frame(width: Sz.emptyIcon, height: Sz.emptyIcon)
                    .background(Theme.soft, in: Circle())
                    .accessibilityHidden(true)
            }
            Text(title)
                .domyType(Ty.headline)
                .foregroundStyle(Theme.fg)
                .multilineTextAlignment(.center)
            if let detail {
                Text(detail)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Sp.s6)
        .padding(.horizontal, Sp.s6)
    }
}

// MARK: 分頁列

/// 懸浮膠囊分頁列。選中的那格：淡產品色底＋深產品色字＋實心圖示。
/// 2026-12-23 起沒有畫面在用：三個分頁改用 HomeKit 的 PageTabs（紙色膠囊、只有字）
struct DomyTabBar: View {
    struct Item {
        let title: String
        let icon: String
    }

    var items: [Item]
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: Sp.s1) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                let on = i == selection
                Button {
                    guard !on else { return }
                    Haptic.select()
                    withAnimation(Feel.transition) { selection = i }
                } label: {
                    VStack(spacing: Sp.s1 / 2) {
                        Image(systemName: on ? item.icon + ".fill" : item.icon)
                            .font(Ty.title3.font)
                            .frame(height: Sp.s6)
                        Text(item.title)
                            .font(Ty.caption.font.weight(on ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(on ? Theme.strong : Theme.fg)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(on ? Theme.soft : Color.clear, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(on ? [.isSelected] : [])
                // 分頁列字級封頂在 xLarge，大字的人長按看放大版
                .accessibilityShowsLargeContentViewer()
            }
        }
        .padding(Sp.s1 + Sp.s1 / 2)
        .frame(width: Sz.tabBarWidth, height: Sz.tabBar)
        .background(Theme.surface, in: Capsule())
        .domyShadow(DomyTokens.Elevation.level2)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .contain)
    }
}

// MARK: 1 到 7 的分數

/// 開始四問用的分數列。沒有預設值，點了才算數
struct ScalePicker: View {
    var title: String
    @Binding var selection: Int
    var range: ClosedRange<Int> = 1...7
    @Environment(\.domyOnPaper) private var onPaper

    var body: some View {
        HStack(spacing: Sp.s1) {
            ForEach(Array(range), id: \.self) { n in
                let on = n == selection
                Button {
                    Haptic.select()
                    selection = n
                } label: {
                    Text("\(n)")
                        .domyType(Ty.callout)
                        .monospacedDigit()
                        .foregroundStyle(on ? Theme.onAccent : Theme.fg)
                        .frame(maxWidth: .infinity)
                        .frame(height: Sz.buttonCompact)
                        .background(on ? Theme.accent : (onPaper ? Theme.sunk : Theme.paper), in: Capsule())
                        .frame(minHeight: Sz.touch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(DomyPressStyle())
                .accessibilityLabel("\(n)")
                .accessibilityAddTraits(on ? [.isSelected] : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}
