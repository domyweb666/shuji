import SwiftUI

/// 掛曆翻到分析那一頁的第一行：直接講答案（預估什麼時候養成）。純文字，測試在 RecordPageTests
enum RecordWords {
    /// 例：「照這個步調，2 月中養成。」隔年寫「明年 2 月中」。
    /// 資料不夠就不寫（nil）：種下第一天還沒有步調可以算、推不出日期。
    /// 預計的天數做滿了寫「走完了」；天數是猜的（舊習慣沒有預估）就不寫
    static func answer(_ e: FieldEstimate, today t: DayKey) -> String? {
        if e.done >= e.total { return e.guessed ? nil : "預計的 \(e.total) 天走完了。" }
        guard e.recentDays > 0, let f = e.finish else { return nil }
        let year: String = f.year > t.year ? "明年 " : ""
        return "照這個步調，\(year)\(f.month) 月\(part(f.day))養成。"
    }

    /// 一個月分三段講：預估本來就沒有準到哪一天
    static func part(_ day: Int) -> String {
        if day <= 10 { return "初" }
        return day <= 20 ? "中" : "底"
    }

    /// 這個月漏掉幾天：過去了、沒做也沒跳過的日子。放手、今天還沒記、種下之前都不算
    static func missed(_ m: MonthReport) -> Int {
        m.days.filter { $0.kind == MonthDay.Kind.missed }.count
    }
}

/// 截圖用（ShujiTests/RoomCalendarShots.swift）：月曆牆一打開就停在哪。正式 app 不設，是 nil
struct CalShotStart: Equatable {
    /// 掛曆翻到分析那一頁
    var charts: Bool = false
    /// 信的清單開著
    var letters: Bool = false
    /// 往前翻幾個月
    var back: Int = 0
}

private struct CalShotStartKey: EnvironmentKey {
    static let defaultValue: CalShotStart? = nil
}

extension EnvironmentValues {
    /// 截圖用：月曆牆一打開停在哪（見 CalShotStart）
    var calShotStart: CalShotStart? {
        get { self[CalShotStartKey.self] }
        set { self[CalShotStartKey.self] = newValue }
    }
}

/// 月曆牆（房間三面牆的右邊那一面，2026-12-25；docs/房間三面牆-規格.md 第二節「月曆牆」）。原本是「紀錄」頁。
/// 牆上由上到下：掛曆（WallCalendar）、掛曆下面左邊一疊信（LetterStack）、右邊鉤子上的草帽（StrawHatHook）。
/// 掛曆正面是月曆：做過的日子是一滴果凍，點日子跳小卡（補記昨天、復原都在小卡裡）。
/// 按紙最下面那顆翻到背面是分析：預估哪時候養成、每週做了幾天、星期幾、幾點做、跳過原因、這個月跳過與漏掉幾天。
/// 用按鈕翻，不做上下滑的手勢（三面牆左右滑、牆自己上下捲，再加一個會搶）；「減少動態」只淡入。
/// 大標、獎盃、齒輪拿掉了（貼紙在櫃門、設定在抽屜）；連著幾天在窗台的蠟燭；看過的週報、年度回顧、看這一季都是信（LettersSheet.swift）。
/// 開始四問、長好了嗎不在這裡：時間到了打開 app 自動問（AutoAsk）。
struct FieldView: View {
    /// 掛曆的兩面。字是舊的分段控制留下來的，畫面上不出現
    enum Side: String, CaseIterable { case month = "月曆", charts = "分析" }

    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.calShotStart) private var shotStart
    @Environment(\.domyBottomInset) private var bottomInset
    /// 翻到哪一面；nil 是還沒翻過（正面）
    @State private var flippedTo: Side? = nil
    /// 往前翻到幾個月前；nil 是還沒翻過（這個月）
    @State private var turned: Int? = nil
    /// 點了月曆哪一天：跳那天的小卡
    @State private var dayPick: DayPick? = nil
    /// 信的清單開著
    @State private var lettersOpen: Bool = false

    struct DayPick: Identifiable {
        let day: DayKey
        var id: String { day.string }
    }

    private var t: DayKey { store.today }

    private var side: Side {
        if let flippedTo { return flippedTo }
        let charts: Bool = shotStart?.charts ?? false
        return charts ? Side.charts : Side.month
    }

    /// 往前幾個月
    private var back: Int {
        if let turned { return turned }
        return shotStart?.back ?? 0
    }

    var body: some View {
        GeometryReader { geo in
            let width: CGFloat = min(geo.size.width, Theme.contentMaxWidth)
            ScrollView {
                RoomWall {
                    wall(width: width, dayRow: dayRow(geo.size.height))
                }
                .frame(minHeight: geo.size.height)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
        }
        .wallPage()
        .onChange(of: store.state.habit?.id) {
            dayPick = nil
            turned = nil
        }
        .onAppear {
            if shotStart?.letters == true { lettersOpen = true }
        }
        .sheet(item: $dayPick) { pick in RecordDayCard(day: pick.day) }
        .sheet(isPresented: $lettersOpen) { LettersSheet() }
    }

    // MARK: 牆上的東西

    /// 月曆一列多高：牆有剩就把格子長高（40 到 54），下半面牆才不會空一大塊
    private func dayRow(_ tall: CGFloat) -> CGFloat {
        let m: MonthReport = store.state.monthReport(today: t, back: back) ?? blankMonth()
        let weeks: CGFloat = CGFloat(max(1, (m.lead + m.days.count + 6) / 7))
        // 牆上除了那幾列以外的高：上下留白、釘子、裝訂條、月份列、星期列、翻頁鈕、間隔、一疊信
        let paper: CGFloat = RoomSize.nail + Sp.s1 + RoomSize.bind + RoomSize.monthRow + RoomSize.weekRow + RoomSize.flipRow
        let rest: CGFloat = Sp.s5 * 2 + paper + Sp.s6 + RoomSize.letters.height
        let room: CGFloat = tall - bottomInset - RoomSize.floorGap - rest
        return min(RoomSize.dayRowTall, max(RoomSize.dayRow, (room / weeks).rounded(.down)))
    }

    /// 掛曆左右 26；紙的頂在牆頂下 20（釘子在紙上面 16，所以這一塊離牆頂 4）。
    /// 掛曆到下面那一排至少隔 24，牆還有剩就上下平分
    private func wall(width: CGFloat, dayRow: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            calendar(dayRow: dayRow)
                .padding(.horizontal, RoomSize.calendarSide)
            Spacer(minLength: Sp.s6)
            underCalendar(width: width)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: Theme.contentMaxWidth)
        .padding(.top, Sp.s5)
        .padding(.bottom, Sp.s5)
    }

    /// 掛曆：正面月曆、背面分析，同一張紙
    private func calendar(dayRow: CGFloat) -> some View {
        let flipped: Bool = side == Side.charts
        let slide: AnyTransition = AnyTransition.opacity.combined(with: AnyTransition.move(edge: .bottom))
        let turn: AnyTransition = reduceMotion ? AnyTransition.opacity : slide
        return WallCalendar(flipTitle: flipped ? "翻回月曆" : "翻下一頁",
                            flipIcon: flipped ? "chevron.up" : "chevron.down",
                            onFlip: { flip() }) {
            ZStack(alignment: .top) {
                if flipped {
                    chartPage
                        .transition(turn)
                } else {
                    monthPage(dayRow: dayRow)
                        .transition(turn)
                }
            }
            .frame(maxWidth: .infinity)
            // 掛曆上的字封頂在 xxLarge
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        }
    }

    private func flip() {
        Haptic.select()
        let next: Side = side == Side.charts ? Side.month : Side.charts
        withAnimation(Feel.transition) { flippedTo = next }
    }

    /// 掛曆下面那一排：左邊一疊信，右邊鉤子上的草帽。窄的手機草帽縮一點，不壓到最上面那封信
    private func underCalendar(width: CGFloat) -> some View {
        let all: [RoomLetter] = store.state.letters(today: t)
        let done: Double? = store.state.hatProgress(today: t)
        let left: CGFloat = RoomSize.calendarSide - Sp.s1
        let room: CGFloat = width - left - Sp.s2 - RoomSize.envelope.width - Sp.s1 - Sz.screenMargin
        let hat: CGFloat = min(RoomSize.hat, max(Sz.touch * 2, room))
        let jelly: Color? = slimeShape?.shell
        return ZStack(alignment: .topLeading) {
            StrawHatHook(done: done, width: hat) { sayHat(done) }
                .frame(maxWidth: .infinity, alignment: .topTrailing)
                .padding(.trailing, Sz.screenMargin)
            LetterStack(top: all.first, count: all.count, jelly: jelly) { lettersOpen = true }
                .padding(.leading, left)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    /// 點草帽：跳一句提示條，不給數字
    private func sayHat(_ done: Double?) {
        guard let line: String = RoomRule.hatLine(done) else { return }
        Haptic.select()
        store.show(line)
    }

    /// 預估什麼時候養成，照 fieldEstimate 現成的算法
    private var answerLine: String? {
        store.state.fieldEstimate(today: t).flatMap { RecordWords.answer($0, today: t) }
    }

    /// 現在看的這個習慣的那一隻（還是蛋也有殼色）。月曆的果凍用牠的亮色，上面的日期用牠的墨色
    private var slimeShape: SlimeShape? {
        guard let h = store.state.habit else { return nil }
        guard let profile = store.state.slimeProfile(h.id, today: t) else { return nil }
        return SlimeShape.of(profile.look.kind)
    }

    // MARK: 正面：月曆（月份列 48、星期列 20、每列 40 到 54）

    private func monthPage(dayRow: CGFloat) -> some View {
        let report: MonthReport? = store.state.monthReport(today: t, back: back)
        // 沒有在養的：空白的這個月
        let m: MonthReport = report ?? blankMonth()
        let shape: SlimeShape? = slimeShape
        // 對不到是哪一隻：梅紫淡底配深字（籤的那一組，淺深都讀得清楚）
        let jelly: Color = shape?.shell ?? Theme.soft
        let jellyInk: Color = shape?.ink ?? Theme.strong
        return VStack(spacing: 0) {
            monthHeader(m, blank: report == nil)
            MonthGrid(month: m, today: t, picked: dayPick?.day, jelly: jelly, jellyInk: jellyInk, compact: true,
                      dayRow: dayRow) { d in
                Haptic.select()
                dayPick = DayPick(day: d)
            }
            .padding(.horizontal, Sp.s2)
        }
    }

    /// 這個月每一格都空白（沒有在養的時候畫）
    private func blankMonth() -> MonthReport {
        let first = DayKey(year: t.year, month: t.month, day: 1)
        let next: DayKey = t.month == 12
            ? DayKey(year: t.year + 1, month: 1, day: 1)
            : DayKey(year: t.year, month: t.month + 1, day: 1)
        var days: [MonthDay] = []
        for i in 0..<DayKey.days(from: first, to: next) {
            let d: DayKey = first.adding(i)
            days.append(MonthDay(day: d, kind: d > t ? MonthDay.Kind.future : MonthDay.Kind.before))
        }
        return MonthReport(year: t.year, month: t.month, lead: first.weekday, days: days, done: 0, back: 0, leave: 0)
    }

    /// 今年的月份只寫「12 月」，別的年寫「2025年12月」
    private func monthTitle(_ m: MonthReport) -> String {
        m.year == t.year ? "\(m.month) 月" : "\(m.year)年\(m.month)月"
    }

    /// 月份靠左，右邊「這個月 13 天」與兩個箭頭。翻到別的月才有「今天」鈕。
    /// 「這個月 13 天」下面多一行小字「連著 12 天」（2026-12-27：原本在窗台的蠟燭、後來在地瓜罐，兩樣都收了搬來這裡）：
    /// 完整版、設定開著、看的是這個月才有；沒買、關掉、0 天、翻到別的月都不出現
    private func monthHeader(_ m: MonthReport, blank: Bool) -> some View {
        let count: String = blank ? "現在沒有在養的" : "這個月 \(m.done) 天"
        let streak: String? = blank || back > 0 ? nil
            : store.state.streakLine(today: t, full: Purchases.shared.can(.streak))
        let earlier: Bool = store.state.monthReport(today: t, back: back + 1) != nil
        return HStack(spacing: Sp.s2) {
            Text(verbatim: monthTitle(m))
                .domyType(Ty.title3)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Theme.ink)
                .accessibilityLabel("\(m.year)年\(m.month)月")
                .accessibilityAddTraits(.isHeader)
            // 翻到別的月才出，點了回這個月
            if back > 0 {
                DomyButton("今天", variant: .secondary, size: .compact) {
                    withAnimation(Feel.change) { turned = 0 }
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 0) {
                Text(count)
                    .domyType(Ty.subheadline)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Theme.sub)
                if let streak {
                    Text(streak)
                        .domyType(Ty.footnote)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(Theme.sub)
                }
            }
            // 兩行加起來不高過這一列（48）
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement(children: .combine)
            if !blank {
                HStack(spacing: 0) {
                    monthArrow("chevron.left", "上個月", enabled: earlier) { turned = back + 1 }
                    monthArrow("chevron.right", "下個月", enabled: back > 0) { turned = back - 1 }
                }
            }
        }
        .padding(.leading, Sp.s4)
        .padding(.trailing, blank ? Sp.s4 : Sp.s1)
        .frame(height: RoomSize.monthRow)
    }

    private func monthArrow(_ icon: String, _ label: String, enabled: Bool,
                            _ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(Feel.change) { action() }
        } label: {
            Image(systemName: icon)
                .font(Ty.headline.font)
                .foregroundStyle(enabled ? Theme.strong : Theme.disabled)
                .frame(width: Sz.touch, height: Sz.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: 背面：分析

    @ViewBuilder
    private var chartPage: some View {
        if store.state.habit == nil {
            paperLine("現在沒有在養的")
        } else {
            VStack(spacing: 0) {
                // 第一行直接講答案；資料不夠就不寫
                if let line = answerLine { paperLine(line) }
                if let c = store.state.recordChart(today: t) { WeekChartCard(chart: c) }
                smallCharts
                if let line = store.state.skipLine(today: t) {
                    RowSep()
                    RowLabel(text: "跳過原因", value: line)
                        .accessibilityElement(children: .combine)
                }
                if let m = store.state.monthReport(today: t, back: 0) {
                    RowSep()
                    paperLine("這個月：跳過 \(m.leave) 天・漏掉 \(RecordWords.missed(m)) 天")
                }
            }
        }
    }

    /// 紙上的一行字
    private func paperLine(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.subheadline)
            .monospacedDigit()
            .foregroundStyle(Theme.sub)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
    }

    /// 星期幾、幾點做兩張小卡並排；資料不夠的那張不出，只剩一張就佔整排
    @ViewBuilder
    private var smallCharts: some View {
        let rates = store.state.weekdayRates(today: t)
        let time = store.state.usualTime(today: t)
        if rates != nil || time != nil {
            HStack(alignment: .top, spacing: Sp.s3) {
                if let rates { WeekdayCard(rates: rates) }
                if let time { ClockCard(time: time) }
            }
            // 兩張一樣高
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// 點月曆一天跳的小卡：那天怎樣，加補記（昨天有做／跳過）或復原。跳過就在同一張卡換成選理由
private struct RecordDayCard: View {
    var day: DayKey
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var skipping = false

    var body: some View {
        SheetFrame {
            if skipping {
                SkipPicker(title: "昨天跳過，因為") { reason in
                    Haptic.select()
                    store.skip(day: day, reason: reason)
                    dismiss()
                }
            } else {
                dayContent
            }
        }
    }

    private var dayContent: some View {
        let c = store.state.dayCard(day, today: store.today, editable: store.canEdit(day: day))
        return VStack(alignment: .leading, spacing: Sp.s6) {
            VStack(alignment: .leading, spacing: Sp.s1) {
                Text(c.title)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                Text(c.status)
                    .domyType(Ty.title2)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            actions(c)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func actions(_ c: DayCard) -> some View {
        switch c.action {
        case .goToday:
            DomyButton("回窗台按住", variant: .secondary) {
                dismiss()
                withAnimation(Feel.transition) { store.page = 1 }
            }
        case .undo:
            DomyButton("復原", variant: .secondary) {
                Haptic.remove()
                store.undo(day: day)
                dismiss()
            }
        case .answer:
            // 「有做」固定在右、primary
            HStack(spacing: Sp.s3) {
                DomyButton("跳過", variant: .secondary) {
                    withAnimation(Feel.change) { skipping = true }
                }
                DomyButton("有做") {
                    store.backfill(day: day)
                    dismiss()
                }
            }
        case .none:
            EmptyView()
        }
    }
}

/// 月曆（畫板 Record）：做過的日子墊一滴果凍（這隻史萊姆的亮色）、跳過是虛線圈、今天是梅紫圈、放手是日期下面一個沙漏；
/// 漏掉的只有日期，種下之前和還沒到的日期淡一階。回來那天跟做了同一個樣子（讀屏照樣念「回來」）。
/// 一格可點的範圍：整欄寬 × 52（44 加上下各 4），列跟列之間不留縫
struct MonthGrid: View {
    var month: MonthReport
    var today: DayKey
    /// 點開小卡的那一天；沒點是 nil
    var picked: DayKey?
    /// 果凍的顏色，和壓在果凍上的日期顏色：同一隻史萊姆的殼色與墨色（`SlimeShape.of(kind).shell`／`.ink`）。
    /// 這兩個是一對，淺深模式同色；日期不能用 Theme.ink（深色模式會變成淺字壓在亮果凍上）
    var jelly: Color
    var jellyInk: Color
    /// 掛在牆上的掛曆用：星期列高 20、每列高 40（`RoomSize.weekRow`／`dayRow`），上下不再多留
    var compact: Bool = false
    /// compact 的一列多高；比 40 高的時候果凍與圈照比例長大，最多大兩成（再大左右兩滴會黏在一起）
    var dayRow: CGFloat = RoomSize.dayRow
    var pick: (DayKey) -> Void
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    /// 放手的沙漏（第 8 項改法 2）
    static let letgoMark: CGFloat = 10 // domy-ignore: 沙漏 10pt，規格值
    /// 果凍的高是寬的幾成（跟 HomeKit 的 JellyDrop 一樣）
    private static let squat: CGFloat = 0.9
    /// 果凍最多長大幾倍：欄寬只有螢幕的七分之一，左右要留得出縫
    private static let growMost: CGFloat = 1.2
    /// 跳過的虛線圈、今天的梅紫圈的直徑（畫板 32）
    private static let ring: CGFloat = Sp.s8
    /// 果凍的邊、跳過的虛線多粗（畫板 1.5）；今天那一圈多粗（畫板 2）
    private static let thin: CGFloat = Sz.hairline * 1.5
    private static let bold: CGFloat = Sz.hairline * 2
    private static let dash: [CGFloat] = [4, 3] // domy-ignore: 虛線一段多長、空多少
    /// 果凍外面那一圈邊：牠自己的墨色淡一半。每一隻都加：
    /// 白殼那隻（大理石）在淺色紙上、深殼那隻（黑曜石）在深色紙上，都要靠這一圈才看得出形狀
    private static let edgeFade: Double = 0.5

    /// 一格多高（不含上下的留白）、星期那一列多高（nil 是照字高）
    private var rowHeight: CGFloat { compact ? dayRow : Sz.touch }
    private var grow: CGFloat { compact ? min(MonthGrid.growMost, max(1, dayRow / RoomSize.dayRow)) : 1 }
    private var weekHeight: CGFloat? { compact ? RoomSize.weekRow : nil }

    var body: some View {
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(DayKey.weekNames[i])
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                    .frame(height: weekHeight)
                    .accessibilityHidden(true)
            }
            ForEach(0..<month.lead, id: \.self) { i in
                Color.clear.frame(height: rowHeight).id("lead-\(i)")
            }
            ForEach(month.days, id: \.day) { d in cell(d) }
        }
        // 果凍和圈的大小是固定的，字再大也只到這裡（裡面的日期會自己縮）
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    /// 種下那天到今天可以點
    @ViewBuilder
    private func cell(_ d: MonthDay) -> some View {
        if d.kind != .before && d.kind != .future {
            Button { pick(d.day) } label: { face(d) }
                .buttonStyle(DomyPressStyle())
                .accessibilityLabel(d.spoken(today: today))
                .accessibilityAddTraits(d.day == picked ? [.isSelected] : [])
        } else {
            face(d)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(d.spoken(today: today))
        }
    }

    /// 一格的樣子。做過的日子位子是一滴果凍（34 × 30.6），其他是一個 32 的圈那麼大；外面補到整欄寬、高 52
    private func face(_ d: MonthDay) -> some View {
        let isToday: Bool = d.day == today
        let done: Bool = d.kind == .done || d.kind == .back
        let width: CGFloat = (done ? HomeSize.dropOnCalendar : MonthGrid.ring) * grow
        let height: CGFloat = done ? width * MonthGrid.squat : width
        return dayLabel(d, isToday: isToday)
            .frame(width: width, height: height)
            .background(done ? jelly : Color.clear, in: JellyDropShape())
            .overlay { outline(d.kind, isToday: isToday) }
            .frame(maxWidth: .infinity, minHeight: rowHeight)
            .padding(.vertical, compact ? 0 : Sp.s1)
            .contentShape(Rectangle())
    }

    /// 日期；放手的日子下面多一個沙漏（今天頁放手中同一個）
    @ViewBuilder
    private func dayLabel(_ d: MonthDay, isToday: Bool) -> some View {
        if d.kind == .letgo {
            VStack(spacing: Sp.s1 / 2) {
                number(d, isToday: isToday)
                Image(systemName: "hourglass")
                    .resizable()
                    .scaledToFit()
                    .frame(height: MonthGrid.letgoMark)
                    .foregroundStyle(Theme.sub)
            }
        } else {
            number(d, isToday: isToday)
        }
    }

    private func number(_ d: MonthDay, isToday: Bool) -> some View {
        let done: Bool = d.kind == .done || d.kind == .back
        let weight: Font.Weight = isToday ? .bold : (done ? .semibold : .regular)
        return Text("\(d.day.day)")
            .domyType(Ty.subheadline)
            .fontWeight(weight)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(numberColor(d.kind, isToday: isToday))
    }

    /// 日期的顏色。果凍上用牠的墨色；今天（還沒做）深梅紫；漏掉的照主字；還沒到的最淡
    private func numberColor(_ kind: MonthDay.Kind, isToday: Bool) -> Color {
        switch kind {
        case .done, .back: return jellyInk
        case .future: return Theme.faint
        case .before, .leave, .letgo: return isToday ? Theme.strong : Theme.sub
        case .missed, .pending: return isToday ? Theme.strong : Theme.ink
        }
    }

    /// 外面那一圈：果凍的細邊（今天做了換成梅紫粗邊）、跳過的虛線圈、今天的梅紫圈
    @ViewBuilder
    private func outline(_ kind: MonthDay.Kind, isToday: Bool) -> some View {
        switch kind {
        case .done, .back:
            JellyDropShape()
                .stroke(isToday ? Theme.accent : jellyInk.opacity(MonthGrid.edgeFade),
                        lineWidth: isToday ? MonthGrid.bold : MonthGrid.thin)
        case .leave:
            Circle()
                .strokeBorder(isToday ? Theme.accent : Theme.faint,
                              style: StrokeStyle(lineWidth: isToday ? MonthGrid.bold : MonthGrid.thin, dash: MonthGrid.dash))
        case .missed, .letgo, .pending, .before, .future:
            if isToday {
                Circle().strokeBorder(Theme.accent, lineWidth: MonthGrid.bold)
            }
        }
    }
}


/// 分析 B 最上面那張大圖：一週一條直條（滿格 7 天），柱頂寫天數，淡色帶是平常範圍；底下三個數字。
/// 過去的週淡一階，這週實色、字加粗；放手的週畫沙漏不畫柱
private struct WeekChartCard: View {
    var chart: RecordChart

    /// 7 天那條多高
    private static let full: CGFloat = 104 // domy-ignore: 圖表高度（畫布 Ana-B）
    /// 整個圖表區多高（含柱頂的天數）
    private static let plot: CGFloat = 130 // domy-ignore: 圖表高度（畫布 Ana-B）

    private func tall(_ days: Int) -> CGFloat { WeekChartCard.full * CGFloat(min(7, max(0, days))) / 7 }

    /// 不滿 4 週時左邊空幾格，柱子不會變胖
    private var pad: Int { max(0, RecordChart.weeks - chart.rows.count) }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s3) {
                Text("每週做了幾天")
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.fg)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: Sp.s2) {
                    plotArea
                    labels
                }
                Rectangle()
                    .fill(Theme.line)
                    .frame(height: Sz.hairline)
                    .accessibilityHidden(true)
                numbers
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s4)
        }
    }

    private var plotArea: some View {
        ZStack(alignment: .bottom) {
            if let lo = chart.usualLo, let hi = chart.usualHi {
                RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
                    .fill(Theme.sunk)
                    .frame(height: max(Sp.s1, tall(hi) - tall(lo)))
                    .padding(.bottom, tall(lo))
                    .accessibilityHidden(true)
            }
            HStack(alignment: .bottom, spacing: Sp.s4) {
                ForEach(0..<pad, id: \.self) { _ in
                    Spacer(minLength: 0).frame(maxWidth: .infinity)
                }
                ForEach(chart.rows, id: \.start) { r in bar(r) }
            }
            .padding(.horizontal, Sp.s2)
        }
        .frame(maxWidth: .infinity)
        .frame(height: WeekChartCard.plot, alignment: .bottom)
        .overlay(alignment: .top) { line }
        .overlay(alignment: .bottom) { line }
    }

    private var line: some View {
        Rectangle()
            .fill(Theme.line)
            .frame(height: Sz.hairline)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func bar(_ r: WeekBarData) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        VStack(spacing: Sp.s1) {
            if r.style == .letgo {
                Image(systemName: "hourglass")
                    .resizable()
                    .scaledToFit()
                    .frame(height: MonthGrid.letgoMark)
                    .foregroundStyle(Theme.fg2)
            } else {
                Text("\(r.done)")
                    .domyType(Ty.footnote)
                    .fontWeight(r.current ? .semibold : .regular)
                    .monospacedDigit()
                    .foregroundStyle(r.current ? Theme.fg : Theme.fg2)
                shape
                    .fill(r.current ? Theme.accent : Theme.accent.opacity(0.75))
                    .frame(height: r.done == 0 ? Sz.hairline : tall(r.done))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(r.spoken)
    }

    /// 柱子底下的日期：那週第一天，最後一條寫「這週」
    private var labels: some View {
        HStack(spacing: Sp.s4) {
            ForEach(0..<pad, id: \.self) { _ in
                Spacer(minLength: 0).frame(maxWidth: .infinity)
            }
            ForEach(chart.rows, id: \.start) { r in
                Text(r.current ? "這週" : r.start.short)
                    .domyType(Ty.footnote)
                    .fontWeight(r.current ? .semibold : .regular)
                    .monospacedDigit()
                    .foregroundStyle(r.current ? Theme.fg : Theme.fg2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, Sp.s2)
        .accessibilityHidden(true)
    }

    /// 平常一週（看不出來就不出）、這週、總共做了
    private var numbers: some View {
        HStack(alignment: .top, spacing: Sp.s3) {
            if let u = chart.usualText { stat(u, "平常一週") }
            stat("\(chart.thisWeek)", "這週")
            stat("\(chart.total)", "總共做了")
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1 / 2) {
            Text(value)
                .domyType(Ty.title2)
                .monospacedDigit()
                .foregroundStyle(Theme.fg)
                .contentTransition(.numericText())
            Text(label)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.fg2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// 小卡「星期幾」：一到日各一條，高度是那個星期幾做了的比例；明顯少的那幾天深色、字加粗
private struct WeekdayCard: View {
    var rates: [WeekdayRate]

    private static let plot: CGFloat = 72 // domy-ignore: 小圖高度（畫布 Ana-B）

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s2) {
                Text("星期幾")
                    .domyType(Ty.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.fg)
                HStack(alignment: .bottom, spacing: Sp.s1) {
                    ForEach(rates, id: \.weekday) { r in
                        RoundedRectangle(cornerRadius: Sp.s1, style: .continuous)
                            .fill(r.low ? Theme.strong : Theme.accent.opacity(0.75))
                            .frame(maxWidth: .infinity)
                            .frame(height: max(Sz.hairline, WeekdayCard.plot * CGFloat(r.rate)))
                    }
                }
                .frame(height: WeekdayCard.plot, alignment: .bottom)
                HStack(spacing: Sp.s1) {
                    ForEach(rates, id: \.weekday) { r in
                        Text(r.name)
                            .domyType(Ty.caption)
                            .fontWeight(r.low ? .semibold : .regular)
                            .foregroundStyle(r.low ? Theme.fg : Theme.fg2)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(Sp.s4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var spoken: String {
        let low = rates.filter(\.low).map { "星期" + $0.name }
        return low.isEmpty ? "星期幾，每天差不多" : "星期幾，\(low.joined(separator: "、"))做得比較少"
    }
}

/// 小卡「幾點做」：一圈是一天 24 小時（頂端是半夜 12 點），亮的那段是多半在做的兩小時，中間寫幾點
private struct ClockCard: View {
    var time: UsualTime

    private static let dial: CGFloat = 94 // domy-ignore: 圓圈直徑（畫布 Ana-B）
    private static let ring: CGFloat = 10 // domy-ignore: 圓圈粗細（畫布 Ana-B）

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s2) {
                Text("幾點做")
                    .domyType(Ty.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.fg)
                ZStack {
                    Circle()
                        .stroke(Theme.sunk, lineWidth: ClockCard.ring)
                    arc
                    VStack(spacing: 0) {
                        Text(time.hourLabel)
                            .domyType(Ty.title3)
                            .fontWeight(.bold)
                            .monospacedDigit()
                            .foregroundStyle(Theme.fg)
                        Text(time.dayPart)
                            .domyType(Ty.caption)
                            .foregroundStyle(Theme.fg2)
                    }
                }
                .padding(ClockCard.ring / 2)
                .frame(width: ClockCard.dial, height: ClockCard.dial)
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(Sp.s4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Copy.t(.f5a, ["time": time.text]))
    }

    /// 跨過半夜 12 點的那段拆兩截畫
    private var arc: some View {
        let a = time.clockStart
        let end = a + time.clockLength
        let style = StrokeStyle(lineWidth: ClockCard.ring, lineCap: .round)
        return ZStack {
            Circle()
                .trim(from: CGFloat(a), to: CGFloat(min(1, end)))
                .stroke(Theme.accent, style: style)
            if end > 1 {
                Circle()
                    .trim(from: 0, to: CGFloat(end - 1))
                    .stroke(Theme.accent, style: style)
            }
        }
        .rotationEffect(.degrees(-90))
    }
}

/// 凹色底一條，左邊填色（放在紙卡上用；週報的預估條在用）
struct FillBar: View {
    /// 0 到 1
    var value: Double
    var color: Color
    var height: CGFloat

    var body: some View {
        Capsule()
            .fill(Theme.sunk)
            .frame(height: height)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * CGFloat(min(1, max(0, value))))
                }
            }
    }
}
