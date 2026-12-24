import SwiftUI

/// 紀錄頁大標題下面那一行：直接講答案（預估什麼時候養成）。純文字，測試在 RecordPageTests
enum RecordWords {
    /// 例：「照這樣做下去，2 月中會養成。」隔年寫「明年 2 月中」。
    /// 資料不夠就不寫（nil）：種下第一天還沒有步調可以算、推不出日期。
    /// 預計的天數做滿了寫「走完了」；天數是猜的（舊習慣沒有預估）就不寫
    static func answer(_ e: FieldEstimate, today t: DayKey) -> String? {
        if e.done >= e.total { return e.guessed ? nil : "預計的 \(e.total) 天走完了。" }
        guard e.recentDays > 0, let f = e.finish else { return nil }
        let year: String = f.year > t.year ? "明年 " : ""
        return "照這樣做下去，\(year)\(f.month) 月\(part(f.day))會養成。"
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

/// 紀錄（原本叫「田」，2026-12-13 多米改名）：大標「紀錄」、右邊獎盃和進設定的齒輪（2026-12-22 三頁重排，這頁排第 2 頁）；下面一條系統分段控制「月曆｜分析」。
/// 2026-12-23 介面重新規劃：大標下面第一行直接講答案（預估什麼時候養成）；月曆一張紙卡，做過的日子是一滴果凍；
/// 三個數字（做了、跳過、漏掉）另一張紙卡。點日子跳小卡（補記昨天、復原都在小卡裡）。
/// 分析照方向 B 一張大圖：每週做了幾天的直條和三個數字，再兩張小圖（星期幾、幾點做）。
/// 三頁左右滑換頁，這頁裡面不能再有橫滑的東西（會搶手勢）：看過的週報改成直排的列，放在分析下面。
/// 開始四問、長好了嗎不在這裡：時間到了打開 app 自動問（AutoAsk）。
struct FieldView: View {
    enum Side: String, CaseIterable { case month = "月曆", charts = "分析" }

    @Environment(Store.self) private var store
    @State private var side = Side.month
    /// 往前幾個月
    @State private var back = 0
    @State private var showAudit = false
    @State private var showPaywall = false
    /// 點了月曆哪一天：跳那天的小卡
    @State private var dayPick: DayPick? = nil
    /// 點了週報那一列：整頁打開那一週（只能看）
    @State private var openWeek: ReviewedWeek? = nil

    struct DayPick: Identifiable {
        let day: DayKey
        var id: String { day.string }
    }

    private let purchases = Purchases.shared

    private var t: DayKey { store.today }

    var body: some View {
        DomyScreen {
            header
            // 沒有在種的：只留大標和右上兩顆
            if store.state.habit != nil {
                Picker("紀錄", selection: $side) {
                    ForEach(Side.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                VStack(spacing: Sp.s3) {
                    switch side {
                    case .month: monthSide
                    case .charts: chartSide
                    }
                }
            }
        }
        .onChange(of: store.state.habit?.id) {
            dayPick = nil
            back = 0
        }
        .sheet(item: $dayPick) { pick in RecordDayCard(day: pick.day) }
        .sheet(item: $openWeek) { w in
            WeekPotatoesView(report: store.state.pastWeekReport(end: w.end, today: t),
                             close: { openWeek = nil }, readOnly: true)
                .fullSheet()
        }
        .sheet(isPresented: $showAudit) { AuditSheet() }
        .sheet(isPresented: $showPaywall) { PaywallSheet() }
    }

    // MARK: 頂端

    private var header: some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            HStack(spacing: Sp.s3) {
                Text("紀錄")
                    .domyType(Ty.largeTitle)
                    .foregroundStyle(Theme.fg)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                achievementButton
                // 原本這裡是「農場 N」膠囊；農場變成第 0 頁了（2026-12-22 三頁重排），換成進設定的齒輪
                SettingsGearButton()
            }
            // 第一行直接講答案；資料不夠就不寫
            if let line = answerLine { headerLine(line) }
            // 兩個以上習慣才寫是哪一個
            if let name = store.state.fieldHabitName { headerLine(name) }
        }
        // DomyScreen 沒有標題時頂端只留 8，這裡補到 pageTop
        .padding(.top, Theme.pageTop - Sp.s2)
    }

    /// 大標下面的一行字。壓在牆上，用 sub（faint 在牆上不夠深）
    private func headerLine(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.subheadline)
            .foregroundStyle(Theme.sub)
            .fixedSize(horizontal: false, vertical: true)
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

    /// 成就：圓的小鈕，在齒輪左邊
    private var achievementButton: some View {
        Button { store.route = [.achievements] } label: {
            Image(systemName: "trophy")
                .font(Ty.callout.font)
                .foregroundStyle(Theme.fg)
                .frame(width: Sz.touch, height: Sz.touch)
                .background(Theme.surface, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("成就，解鎖了 \(store.achievements.count) 個")
    }

    // MARK: 月曆（畫板 Record：月曆一張紙卡、三個數字一張紙卡，兩張隔 12）

    @ViewBuilder
    private var monthSide: some View {
        if let m = store.state.monthReport(today: t, back: back) {
            monthCard(m)
            DomyStatGrid(items: [
                DomyStat(value: "\(m.done)", unit: "天", label: "做了"),
                DomyStat(value: "\(m.leave)", unit: "天", label: "跳過"),
                DomyStat(value: "\(RecordWords.missed(m))", unit: "天", label: "漏掉"),
            ], columns: 3)
        }
    }

    /// 月曆那張紙卡：上面一列月份與左右箭頭（高 44），下面月格。卡內距 左右 16、上 8、下 16
    private func monthCard(_ m: MonthReport) -> some View {
        let shape: SlimeShape? = slimeShape
        // 對不到是哪一隻：梅紫淡底配深字（籤的那一組，淺深都讀得清楚）
        let jelly: Color = shape?.shell ?? Theme.soft
        let jellyInk: Color = shape?.ink ?? Theme.strong
        return Card {
            VStack(spacing: Sp.s2) {
                monthHeader(m)
                MonthGrid(month: m, today: t, picked: dayPick?.day, jelly: jelly, jellyInk: jellyInk) { d in
                    Haptic.select()
                    dayPick = DayPick(day: d)
                }
            }
            .padding(.horizontal, Sp.s4)
            .padding(.top, Sp.s2)
            .padding(.bottom, Sp.s4)
        }
    }

    /// 月份靠左，兩個箭頭靠右（畫板 Record）。右箭頭的圖示貼齊月格右緣
    private func monthHeader(_ m: MonthReport) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: Sp.s2) {
                Text(verbatim: "\(m.year)年\(m.month)月")
                    .domyType(Ty.headline)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                // 翻到別的月才出，點了回這個月
                if back > 0 {
                    DomyButton("今天", variant: .secondary, size: .compact) {
                        withAnimation(Feel.change) { back = 0 }
                    }
                }
            }
            Spacer(minLength: Sp.s2)
            monthArrow("chevron.left", "上個月", enabled: store.state.monthReport(today: t, back: back + 1) != nil,
                       align: .center) { back += 1 }
            monthArrow("chevron.right", "下個月", enabled: back > 0, align: .trailing) { back -= 1 }
        }
    }

    private func monthArrow(_ icon: String, _ label: String, enabled: Bool, align: Alignment,
                            _ action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(Feel.change) { action() }
        } label: {
            Image(systemName: icon)
                .font(Ty.headline.font)
                .foregroundStyle(enabled ? Theme.strong : Theme.disabled)
                .frame(width: Sz.touch, height: Sz.touch, alignment: align)
                .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: 分析（方向 B 一張大圖）

    @ViewBuilder
    private var chartSide: some View {
        if let c = store.state.recordChart(today: t) { WeekChartCard(chart: c) }
        smallCharts
        if let line = store.state.skipLine(today: t) {
            Card { RowLabel(text: "跳過原因", value: line) }
                .accessibilityElement(children: .combine)
        }
        weekList
        // 季稽核照舊放最底下
        if AIClient.shared.isAvailable && store.state.auditReady(today: t) {
            DomySection {
                RowButton(text: "三個月看一次", value: purchases.isFull ? nil : "完整版", tone: .action) {
                    if purchases.isFull { showAudit = true } else { showPaywall = true }
                }
            }
        }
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

    /// 看過的週報：原本是橫滑的一列週卡，改成直排的列（換頁是左右滑，頁裡不能再橫滑）
    @ViewBuilder
    private var weekList: some View {
        let weeks = store.state.reviewedWeeks(today: t)
        if !weeks.isEmpty {
            DomySection(title: "看過的週報") {
                ForEach(Array(weeks.enumerated()), id: \.element.id) { i, w in
                    if i > 0 { RowSep() }
                    RowButton(text: "第 \(w.number) 週", value: "\(w.done) 天") { openWeek = w }
                        // 讀屏的字自己寫（ReviewedWeek.spoken 在 AI/WeekReview.swift，那邊的字不歸這一頁管）
                        .accessibilityLabel("第 \(w.number) 週，做了 \(w.done) 天")
                }
            }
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
            DomyButton("回今天頁按住", variant: .secondary) {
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
    var pick: (DayKey) -> Void
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    /// 放手的沙漏（第 8 項改法 2）
    static let letgoMark: CGFloat = 10 // domy-ignore: 沙漏 10pt，規格值
    /// 果凍的高是寬的幾成（跟 HomeKit 的 JellyDrop 一樣）
    private static let squat: CGFloat = 0.9
    /// 跳過的虛線圈、今天的梅紫圈的直徑（畫板 32）
    private static let ring: CGFloat = Sp.s8
    /// 果凍的邊、跳過的虛線多粗（畫板 1.5）；今天那一圈多粗（畫板 2）
    private static let thin: CGFloat = Sz.hairline * 1.5
    private static let bold: CGFloat = Sz.hairline * 2
    private static let dash: [CGFloat] = [4, 3] // domy-ignore: 虛線一段多長、空多少
    /// 果凍外面那一圈邊：牠自己的墨色淡一半。每一隻都加：
    /// 白殼那隻（湯圓）在淺色紙上、深殼那隻（仙草）在深色紙上，都要靠這一圈才看得出形狀
    private static let edgeFade: Double = 0.5

    var body: some View {
        LazyVGrid(columns: columns, spacing: 0) {
            ForEach(0..<7, id: \.self) { i in
                Text(DayKey.weekNames[i])
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                    .accessibilityHidden(true)
            }
            ForEach(0..<month.lead, id: \.self) { i in
                Color.clear.frame(height: Sz.touch).id("lead-\(i)")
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
        let width: CGFloat = done ? HomeSize.dropOnCalendar : MonthGrid.ring
        let height: CGFloat = done ? HomeSize.dropOnCalendar * MonthGrid.squat : MonthGrid.ring
        return dayLabel(d, isToday: isToday)
            .frame(width: width, height: height)
            .background(done ? jelly : Color.clear, in: JellyDropShape())
            .overlay { outline(d.kind, isToday: isToday) }
            .frame(maxWidth: .infinity, minHeight: Sz.touch)
            .padding(.vertical, Sp.s1)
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
