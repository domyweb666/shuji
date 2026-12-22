import SwiftUI

/// 紀錄（原本叫「田」，2026-12-13 多米改名）：大標「紀錄」、右邊獎盃和「全部習慣」膠囊；下面一條系統分段控制「月曆｜分析」。
/// 月曆照方向 A 整理版：預計縮成一條，月格和三個數字放同一張卡，點日子跳小卡（補記昨天、復原都在小卡裡）。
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
                allHabitsButton
            }
            // 兩個以上習慣才寫是哪一個
            if let name = store.state.fieldHabitName {
                Text(name)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.fg2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        // DomyScreen 沒有標題時頂端只留 8，這裡補到 pageTop
        .padding(.top, Theme.pageTop - Sp.s2)
    }

    /// 成就：圓的小鈕，在「農場」左邊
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

    /// 進農場（原本的「全部習慣」收進去了，2026-12-22）：在養的、畢業的、收起來的、排隊的都在裡面。
    /// 數字照舊是畢業的、收起來的、排隊的三種加起來，0 就不寫
    private var allHabitsButton: some View {
        let n = store.state.allHabitsCount
        let title: String = n > 0 ? "農場 \(n)" : "農場"
        let spoken: String = n > 0 ? "農場，\(n) 個" : "農場"
        return Button { store.route = [.farm] } label: {
            Text(title)
                .domyType(Ty.callout)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.strong)
                .padding(.horizontal, Sp.s4)
                .frame(minHeight: Sz.touch)
                .background(Theme.surface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(spoken)
    }

    // MARK: 月曆（方向 A 整理版）

    @ViewBuilder
    private var monthSide: some View {
        if let e = store.state.fieldEstimate(today: t) { estimateStrip(e) }
        if let m = store.state.monthReport(today: t, back: back) { monthCard(m) }
    }

    /// 預計縮成一條：「第 24 天／預計 66 天　約 2/1 走完」加一條進度
    private func estimateStrip(_ e: FieldEstimate) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s2) {
                // 字放大放不下時，「約幾號走完」換到下一行
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
                        estimateDays(e)
                        Spacer(minLength: Sp.s2)
                        estimateFinish(e)
                    }
                    VStack(alignment: .leading, spacing: Sp.s1) {
                        estimateDays(e)
                        estimateFinish(e)
                    }
                }
                FillBar(value: max(e.progress, 0.02), color: Theme.accent, height: Sp.s2)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s4)
        }
        .accessibilityElement(children: .combine)
    }

    private func estimateDays(_ e: FieldEstimate) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Sp.s1) {
            Text("第 \(e.dayNumber) 天")
                .domyType(Ty.title2)
                .monospacedDigit()
                .foregroundStyle(Theme.fg)
                .contentTransition(.numericText())
            Text(e.guessed ? "／預計約 \(e.total) 天" : "／預計 \(e.total) 天")
                .domyType(Ty.subheadline)
                .monospacedDigit()
                .foregroundStyle(Theme.fg2)
        }
    }

    @ViewBuilder
    private func estimateFinish(_ e: FieldEstimate) -> some View {
        if let f = e.finish {
            Text("約 \(f.short) 走完")
                .domyType(Ty.subheadline)
                .monospacedDigit()
                .foregroundStyle(Theme.fg2)
        } else if e.done >= e.total {
            Text("走完了")
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg2)
        }
    }

    /// 月格和三個數字同一張卡
    private func monthCard(_ m: MonthReport) -> some View {
        Card {
            VStack(spacing: Sp.s3) {
                monthHeader(m)
                    // 左右箭頭往外推 8，跟月格的邊對齊（畫布 Cal-A）
                    .padding(.horizontal, -Sp.s2)
                MonthGrid(month: m, today: t, picked: dayPick?.day) { d in
                    Haptic.select()
                    dayPick = DayPick(day: d)
                }
                Rectangle()
                    .fill(Theme.separator)
                    .frame(height: Sz.hairline)
                    .accessibilityHidden(true)
                HStack(alignment: .top, spacing: Sp.s3) {
                    monthNumber(m.done, "做了幾天")
                    monthNumber(m.back, "斷了又回來")
                    monthNumber(m.leave, "跳過幾天")
                }
            }
            .padding(Sp.s4)
        }
    }

    private func monthHeader(_ m: MonthReport) -> some View {
        HStack(spacing: 0) {
            monthArrow("chevron.left", "上個月", enabled: store.state.monthReport(today: t, back: back + 1) != nil) { back += 1 }
            Spacer(minLength: 0)
            HStack(spacing: Sp.s2) {
                Text(verbatim: "\(m.year)年\(m.month)月")
                    .domyType(Ty.headline)
                    .monospacedDigit()
                    .foregroundStyle(Theme.fg)
                    .accessibilityAddTraits(.isHeader)
                // 翻到別的月才出，點了回這個月
                if back > 0 {
                    DomyButton("今天", variant: .secondary, size: .compact) {
                        withAnimation(Feel.change) { back = 0 }
                    }
                }
            }
            Spacer(minLength: 0)
            monthArrow("chevron.right", "下個月", enabled: back > 0) { back -= 1 }
        }
    }

    private func monthArrow(_ icon: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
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

    private func monthNumber(_ n: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: Sp.s1 / 2) {
            Text("\(n)")
                .domyType(Ty.title1)
                .monospacedDigit()
                .foregroundStyle(Theme.fg)
                .contentTransition(.numericText())
            Text(label)
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.fg2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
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
                RowButton(text: "做這一季的稽核", value: purchases.isFull ? nil : "完整版", tone: .action) {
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
                        .accessibilityLabel(w.spoken)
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
        return VStack(alignment: .leading, spacing: Sp.s5) {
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

/// 月曆：葉子是記了，帶花是回來，空圈是跳過，沙漏是放手；漏掉的留白，種下之前和還沒到的數字淺一階
struct MonthGrid: View {
    var month: MonthReport
    var today: DayKey
    /// 點開小卡的那一天；沒點是 nil
    var picked: DayKey?
    var pick: (DayKey) -> Void
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    /// 放手的沙漏（第 8 項改法 2）
    static let letgoMark: CGFloat = 10 // domy-ignore: 沙漏 10pt，規格值

    var body: some View {
        LazyVGrid(columns: columns, spacing: Sp.s2) {
            ForEach(0..<7, id: \.self) { i in
                Text(DayKey.weekNames[i])
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                    .accessibilityHidden(true)
            }
            ForEach(0..<month.lead, id: \.self) { i in
                Color.clear.frame(height: Sz.touch).id("lead-\(i)")
            }
            ForEach(month.days, id: \.day) { d in cell(d) }
        }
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

    private func face(_ d: MonthDay) -> some View {
        let isToday = d.day == today
        return VStack(spacing: Sp.s1 / 2) {
            Text("\(d.day.day)")
                .domyType(Ty.footnote)
                .monospacedDigit()
                .foregroundStyle(d.kind.faint ? Theme.fg2 : Theme.fg)
            DayMark(kind: d.kind)
                .frame(width: Sp.s6, height: Sp.s6)
        }
        .frame(maxWidth: .infinity, minHeight: Sz.touch)
        .padding(.vertical, Sp.s1)
        // 今天格只有淡底，不另加小點
        .background(isToday ? Theme.soft : Color.clear, in: RoundedRectangle(cornerRadius: Rd.md, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// 月曆格裡的小插畫（座標照藤上的葉子縮小）。跟今天頁、週報同一套畫法
private struct DayMark: View {
    var kind: MonthDay.Kind
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch kind {
        case .letgo:
            // 今天頁放手中同一個沙漏
            Image(systemName: "hourglass")
                .resizable()
                .scaledToFit()
                .frame(height: MonthGrid.letgoMark)
                .foregroundStyle(Theme.fg2)
                .accessibilityHidden(true)
        case .done, .back, .leave:
            drawing
        case .missed, .pending, .before, .future:
            Color.clear.accessibilityHidden(true)
        }
    }

    private var drawing: some View {
        let garden = Theme.garden(scheme)
        return Canvas { ctx, size in
            var g = ctx
            g.translateBy(x: size.width / 2, y: size.height / 2)
            g.scaleBy(x: size.width / 28, y: size.height / 28)
            if kind == .done || kind == .back {
                var leaf = Path()
                leaf.move(to: CGPoint(x: 0, y: 12))
                leaf.addCurve(to: CGPoint(x: -7, y: -10), control1: CGPoint(x: -12, y: 8), control2: CGPoint(x: -15, y: -7))
                leaf.addCurve(to: CGPoint(x: 0, y: -6), control1: CGPoint(x: -3, y: -11), control2: CGPoint(x: -1, y: -8))
                leaf.addCurve(to: CGPoint(x: 7, y: -10), control1: CGPoint(x: 1, y: -8), control2: CGPoint(x: 3, y: -11))
                leaf.addCurve(to: CGPoint(x: 0, y: 12), control1: CGPoint(x: 15, y: -7), control2: CGPoint(x: 12, y: 8))
                g.fill(leaf, with: .color(garden.leaf))
                var rib = Path()
                rib.move(to: CGPoint(x: 0, y: 11))
                rib.addLine(to: CGPoint(x: 0, y: -4))
                g.stroke(rib, with: .color(garden.leafDark), lineWidth: 1)
            }
            if kind == .back {
                // 16pt 以下的小花用深一階的花瓣
                for k in 0..<5 {
                    let a = Double(k) / 5 * 2 * Double.pi - Double.pi / 2
                    let x = 8 + cos(a) * 4, y = 6 + sin(a) * 4
                    g.fill(Path(ellipseIn: CGRect(x: x - 3.4, y: y - 3.4, width: 6.8, height: 6.8)), with: .color(garden.flowerPetalSmall))
                }
                g.fill(Path(ellipseIn: CGRect(x: 5.6, y: 3.6, width: 4.8, height: 4.8)), with: .color(garden.flowerCore))
            }
            if kind == .leave {
                // 空心圈直徑 12、2pt，深土色（梅紫留給能按的）
                g.stroke(Path(ellipseIn: CGRect(x: -7, y: -7, width: 14, height: 14)), with: .color(garden.skipMark), lineWidth: 2.3)
            }
        }
        .accessibilityHidden(true)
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
                    .fill(Theme.separator)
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
                    .fill(Theme.soft)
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
            .fill(Theme.separator)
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
                        .stroke(Theme.soft, lineWidth: ClockCard.ring)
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

/// 淡底一條，左邊填色
struct FillBar: View {
    /// 0 到 1
    var value: Double
    var color: Color
    var height: CGFloat

    var body: some View {
        Capsule()
            .fill(Theme.soft)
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
