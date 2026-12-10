import SwiftUI

/// 田：大標「田」、右邊竹籃膠囊；下面一條系統分段控制「月曆｜分析」（2026-12-09 改版第 8 項）。
/// 分析是問句卡（2026-11-25 多米選田 B）：問題、答案、一張圖，資料不夠就不出那張；最上面一列是看過的週報。
/// 開始四問、長好了嗎不在這裡：時間到了打開 app 自動問（AutoAsk）。這裡只放看、不放做。
struct FieldView: View {
    enum Side: String, CaseIterable { case month = "月曆", charts = "分析" }

    @Environment(Store.self) private var store
    @State private var side = Side.month
    /// 往前幾個月
    @State private var back = 0
    @State private var showAudit = false
    @State private var showPaywall = false
    /// 月曆點的那一天；nil 是今天
    @State private var picked: DayKey? = nil
    /// 昨天按「跳過」：開跳過單
    @State private var skipping: DayPick? = nil
    /// 點了週卡：整頁打開那一週（只能看）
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
            // 沒有在種的：只留大標和竹籃
            if store.state.habit != nil {
                Picker("田", selection: $side) {
                    ForEach(Side.allCases, id: \.self) { s in
                        Text(s.rawValue).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                if let e = store.state.fieldEstimate(today: t) { estimateCard(e) }
                switch side {
                case .month: monthSide
                case .charts: chartSide
                }
            }
        }
        .onChange(of: store.state.habit?.id) {
            picked = nil
            back = 0
        }
        .sheet(item: $skipping) { pick in DaySkipSheet(day: pick.day) }
        .sheet(item: $openWeek) { w in
            WeekVineView(report: store.state.pastWeekReport(end: w.end, today: t),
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
                Text("田")
                    .domyType(Ty.largeTitle)
                    .foregroundStyle(Theme.fg)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                achievementButton
                basketButton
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

    /// 成就：圓的小鈕，在竹籃左邊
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

    /// 竹籃、排隊、種到一半的都在裡面。膠囊先不放數字（多米定）
    private var basketButton: some View {
        Button { store.route = [.basket] } label: {
            Text("竹籃")
                .domyType(Ty.callout)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.fg)
                .padding(.horizontal, Sp.s4)
                .frame(minHeight: Sz.touch)
                .background(Theme.surface, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel("竹籃與排隊")
    }

    // MARK: 預計

    /// 預計幾天、現在第幾天、記了幾節、大概哪天走完，加兩句現在這段的分析（多米 2026-12-10）
    private func estimateCard(_ e: FieldEstimate) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s3) {
                HStack(alignment: .firstTextBaseline, spacing: Sp.s2) {
                    Text("第 \(e.dayNumber) 天")
                        .domyType(Ty.title2)
                        .monospacedDigit()
                        .foregroundStyle(Theme.fg)
                        .contentTransition(.numericText())
                    Text(e.stageName)
                        .domyType(Ty.footnote)
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.strong)
                        .padding(.horizontal, Sp.s2)
                        .padding(.vertical, Sp.s1 / 2)
                        .background(Theme.soft, in: Capsule())
                    Spacer(minLength: 0)
                    Text(e.guessed ? "預計約 \(e.total) 天" : "預計 \(e.total) 天")
                        .domyType(Ty.subheadline)
                        .monospacedDigit()
                        .foregroundStyle(Theme.fg2)
                }
                VStack(alignment: .leading, spacing: Sp.s2) {
                    FillBar(value: max(e.progress, 0.02), color: Theme.accent, height: Sp.s2)
                    HStack {
                        Text("記了 \(e.done) 節")
                        Spacer(minLength: 0)
                        if let f = e.finish {
                            Text("照最近的速度，大概 \(f.short) 走完")
                        } else if e.done >= e.total {
                            Text("走完了")
                        }
                    }
                    .domyType(Ty.footnote)
                    .monospacedDigit()
                    .foregroundStyle(Theme.fg2)
                }
                VStack(alignment: .leading, spacing: Sp.s1) {
                    Text(e.stageNote)
                    Text(e.paceNote)
                }
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.fg)
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s4)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 月曆

    @ViewBuilder
    private var monthSide: some View {
        if let m = store.state.monthReport(today: t, back: back) {
            VStack(spacing: Sp.s3) {
                Card {
                    VStack(spacing: Sp.s3) {
                        monthHeader(m)
                        MonthGrid(month: m, today: t, picked: picked ?? t) { d in
                            Haptic.select()
                            withAnimation(Feel.change) { picked = d }
                        }
                    }
                    .padding(Sp.s4)
                }
                dayCard
                HStack(spacing: Sp.s3) {
                    number(m.done, "記了幾天")
                    number(m.back, "回來幾次")
                    number(m.leave, "跳過幾天")
                }
            }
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

    /// 月格正下方那張矮卡：預設今天，點了哪天就換成哪天
    @ViewBuilder
    private var dayCard: some View {
        let d = picked ?? t
        let c = store.state.dayCard(d, today: t, editable: store.canEdit(day: d))
        Card {
            VStack(alignment: .leading, spacing: Sp.s3) {
                HStack(spacing: Sp.s3) {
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
                    Spacer(minLength: 0)
                    switch c.action {
                    case .goToday:
                        DomyButton("回今天頁按住", variant: .plain) {
                            withAnimation(Feel.transition) { store.page = 1 }
                        }
                    case .undo:
                        DomyButton("復原", variant: .plain) {
                            Haptic.remove()
                            store.undo(day: d)
                        }
                    case .none, .answer:
                        EmptyView()
                    }
                }
                // 「有做」固定在右、primary
                if c.action == .answer {
                    HStack(spacing: Sp.s3) {
                        DomyButton("跳過", variant: .secondary) { skipping = DayPick(day: d) }
                        DomyButton("有做") { store.backfill(day: d) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s4)
        }
    }

    private func number(_ n: Int, _ label: String) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                Text("\(n)")
                    .domyType(Ty.title1)
                    .monospacedDigit()
                    .foregroundStyle(Theme.fg)
                    .contentTransition(.numericText())
                Text(label)
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s4)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 分析

    @ViewBuilder
    private var chartSide: some View {
        let weeks = store.state.reviewedWeeks(today: t)
        // 沒有週報整列不出，不放空卡
        if !weeks.isEmpty {
            WeekShelf(weeks: weeks) { openWeek = $0 }
        }
        let cards = store.state.fieldCards(today: t)
        if let few = cards.few { fewCard(few) }
        if let w = cards.week {
            questionCard(Copy.t(.f1q), w.answer) { WeekBarsView(card: w) }
        }
        if let g = cards.gap {
            questionCard(Copy.t(.f2q), g.answer) {
                VStack(spacing: Sp.s3) {
                    RatioBar(name: Copy.groupName("weekday"), count: g.weekday)
                    RatioBar(name: Copy.groupName("weekend"), count: g.weekend)
                }
            }
        }
        if let e = cards.ease {
            questionCard(Copy.t(.f3q), e.answer) { ChartView(weekly: e.weekly) }
        }
        if let c = cards.time {
            questionCard(Copy.t(.f5q), c.answer) { TimeDots(time: c.time) }
        }
        if let s = cards.skips {
            questionCard(Copy.t(.f4q), s.answer) {
                Text(s.list)
                    .domyType(Ty.body)
                    .foregroundStyle(Theme.fg)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        if AIClient.shared.isAvailable && store.state.auditReady(today: t) {
            DomySection {
                RowButton(text: "做這一季的稽核", value: purchases.isFull ? nil : "完整版", tone: .action) {
                    if purchases.isFull { showAudit = true } else { showPaywall = true }
                }
            }
        }
    }

    /// 第一行問題，第二行答案，下面一張圖或原始天數
    private func questionCard<Content: View>(_ question: String, _ answer: String, @ViewBuilder content: () -> Content) -> some View {
        Card {
            VStack(alignment: .leading, spacing: Sp.s4) {
                VStack(alignment: .leading, spacing: Sp.s1) {
                    Text(question)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.fg2)
                    Text(answer)
                        .domyType(Ty.title2)
                        .foregroundStyle(Theme.fg)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Sp.s5)
        }
    }

    private func fewCard(_ few: FewCard) -> some View {
        Card {
            VStack(spacing: Sp.s5) {
                TalkPotato(width: FieldView.fewPotato)
                Text(few.title)
                    .domyType(Ty.title3)
                    .foregroundStyle(Theme.fg)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let p = few.progress {
                    FillBar(value: max(p, 0.03), color: Theme.leafDynamic, height: Sp.s2)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, Sp.s5)
            .padding(.vertical, Sp.s8)
        }
    }

    private static let fewPotato: CGFloat = 120 // domy-ignore: 插畫尺寸
}

/// 月曆點昨天按「跳過」：選一個理由或不說理由，那天改成跳過
private struct DaySkipSheet: View {
    var day: DayKey
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetFrame(fit: true) {
            SkipPicker(title: "昨天跳過，因為") { reason in
                Haptic.select()
                store.skip(day: day, reason: reason)
                dismiss()
            }
        }
    }
}

/// 月曆：葉子是記了，帶花是回來，空圈是跳過，沙漏是放手；漏掉的留白，種下之前和還沒到的數字淺一階
struct MonthGrid: View {
    var month: MonthReport
    var today: DayKey
    /// 月格下那張卡現在看的那一天
    var picked: DayKey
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

/// 每週一條直條，滿格是 7 天，後面淡色帶是平常的範圍。
/// 過去的週實心（75%）；這週還沒過完畫虛框；放手的週畫沙漏不畫柱
struct WeekBarsView: View {
    var card: WeekCard
    private static let full: CGFloat = 120 // domy-ignore: 圖表高度

    private func tall(_ days: Int) -> CGFloat { WeekBarsView.full * CGFloat(min(7, max(0, days))) / 7 }

    var body: some View {
        VStack(spacing: Sp.s2) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
                    .fill(Theme.soft)
                    .frame(height: max(Sp.s1, tall(card.hi) - tall(card.lo)))
                    .padding(.bottom, tall(card.lo))
                    .accessibilityHidden(true)
                HStack(alignment: .bottom, spacing: Sp.s2) {
                    ForEach(card.rows, id: \.start) { r in bar(r) }
                }
            }
            .frame(height: WeekBarsView.full, alignment: .bottom)
            HStack {
                Text(card.from)
                Spacer(minLength: 0)
                Text(Copy.t(.f1now))
            }
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.fg2)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func bar(_ r: WeekBarData) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.sm, style: .continuous)
        Group {
            switch r.style {
            case .letgo:
                Image(systemName: "hourglass")
                    .resizable()
                    .scaledToFit()
                    .frame(height: MonthGrid.letgoMark)
                    .foregroundStyle(Theme.fg2)
                    .frame(maxWidth: .infinity)
            case .ongoing:
                shape
                    .strokeBorder(Theme.accent, style: StrokeStyle(lineWidth: Sz.hairline * 2, dash: [4, 3]))
                    .frame(maxWidth: .infinity)
                    .frame(height: max(Sp.s2, tall(r.done)))
            case .past:
                shape
                    .fill(Theme.accent.opacity(0.75))
                    .frame(maxWidth: .infinity)
                    .frame(height: r.done == 0 ? Sz.hairline : tall(r.done))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(r.spoken)
    }
}

/// 田・分析最上面一列：看過的週報一週一張，最新的在最左，右邊露出下一張的邊，可以橫滑。
/// 卡上只有那週的藤（週報的藤縮一半）、底下一條土、左上「第 N 週」。點了整頁打開那一週
struct WeekShelf: View {
    var weeks: [ReviewedWeek]
    var open: (ReviewedWeek) -> Void
    @Environment(\.colorScheme) private var scheme

    private static let cardHeight: CGFloat = 132 // domy-ignore: 週卡高度（原型 Field-Analysis）
    /// 卡底那條土
    private static let soil: CGFloat = Sp.s8 + Sp.s2
    private static let vineScale: CGFloat = 0.5

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: Sp.s3) {
                ForEach(weeks) { w in card(w) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
    }

    private func card(_ w: ReviewedWeek) -> some View {
        let garden = Theme.garden(scheme)
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        // 藤的土面對齊卡底那條土的上緣
        let vineTop = WeekShelf.cardHeight - WeekShelf.soil - WeekVine.soilLine * WeekShelf.vineScale
        return Button { open(w) } label: {
            ZStack(alignment: .topLeading) {
                Theme.surface
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LinearGradient(colors: [garden.soil, garden.soilDeep], startPoint: .top, endPoint: .bottom)
                        .frame(height: WeekShelf.soil)
                }
                GeometryReader { geo in
                    WeekVine(leaves: w.leaves, look: .card)
                        .frame(width: geo.size.width / WeekShelf.vineScale, height: WeekVine.height)
                        .scaleEffect(WeekShelf.vineScale, anchor: .topLeading)
                        .offset(y: vineTop)
                }
                Text("第 \(w.number) 週")
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.fg2)
                    .padding(Sp.s4)
            }
            .frame(height: WeekShelf.cardHeight)
            .clipShape(shape)
            .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
        // 右邊露出下一張約 20
        .containerRelativeFrame(.horizontal) { length, _ in max(0, length - Sp.s3 - Sp.s5) }
        .accessibilityLabel(w.spoken)
    }
}

/// 一天一條線（清晨四點到隔天四點），每一次一個點，擠在一起的往上下疊，淡色帶是多半在做的那兩小時
struct TimeDots: View {
    var time: UsualTime
    private static let tall: CGFloat = 56 // domy-ignore: 圖表高度

    var body: some View {
        VStack(spacing: Sp.s2) {
            Canvas { ctx, size in
                let r = Sp.s1
                func X(_ minute: Int) -> CGFloat { r + (size.width - r * 2) * CGFloat(minute) / 1440 }
                let mid = size.height / 2
                let left = X(time.start) - r
                let right = X(min(1440, time.start + UsualTime.window)) + r
                let band = CGRect(x: left, y: 0, width: right - left, height: size.height)
                ctx.fill(Path(roundedRect: band, cornerRadius: Rd.sm, style: .continuous), with: .color(Theme.soft))
                var line = Path()
                line.move(to: CGPoint(x: 0, y: mid))
                line.addLine(to: CGPoint(x: size.width, y: mid))
                ctx.stroke(line, with: .color(Theme.separator), lineWidth: Sz.hairline)
                let columns = Dictionary(grouping: time.points) { Int(X($0) / (r * 2)) }
                for (key, column) in columns {
                    let x = min((CGFloat(key) + 0.5) * r * 2, size.width - r)
                    let n = CGFloat(column.count)
                    let step = n > 1 ? min(r * 2, (size.height - r * 2) / (n - 1)) : 0
                    for i in column.indices {
                        let y = mid + (CGFloat(i) - (n - 1) / 2) * step
                        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(Theme.accent.opacity(0.6)))
                    }
                }
            }
            .frame(height: TimeDots.tall)
            HStack {
                Text(Copy.t(.f5left))
                Spacer(minLength: 0)
                Text(Copy.t(.f5mid))
                Spacer(minLength: 0)
                Text(Copy.t(.f5right))
            }
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.fg2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("最近 \(time.points.count) 次")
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

/// 平日、週末各一條，底一樣長
struct RatioBar: View {
    var name: String
    var count: GroupCount

    private var words: String { Copy.t(.f2count, ["a": count.days, "b": count.done]) }

    var body: some View {
        VStack(spacing: Sp.s1) {
            HStack {
                Text(name)
                Spacer(minLength: Sp.s2)
                Text(words).monospacedDigit()
            }
            .domyType(Ty.subheadline)
            .foregroundStyle(Theme.fg)
            FillBar(value: count.rate, color: Theme.accent, height: Sp.s3)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name)，\(words)")
    }
}

/// 竹籃與排隊：從田右上角推進來
struct BasketView: View {
    @Environment(Store.self) private var store
    @State private var queueText = ""
    @FocusState private var queueFocused: Bool
    @State private var picked: PotatoPick? = nil
    @State private var pickedUnfinished: UnfinishedHabit? = nil

    struct PotatoPick: Identifiable {
        let index: Int
        var id: Int { index }
    }

    var body: some View {
        DomyScreen {
            basketSection
            if !store.state.unfinished.isEmpty { unfinishedSection }
            queueSection
        }
        .sheet(item: $pickedUnfinished) { UnfinishedSheet(item: $0) }
        .sheet(item: $picked) { pick in
            if store.state.basket.indices.contains(pick.index) {
                PotatoSheet(potato: store.state.basket[pick.index])
            }
        }
    }

    // MARK: 排隊

    private var queueSection: some View {
        DomySection(title: "排隊") {
            ForEach(queueRows) { row in
                let i = row.index
                let q = row.text
                HStack(spacing: Sp.s3) {
                    Text("\(i + 1)")
                        .domyType(Ty.footnote)
                        .monospacedDigit()
                        .foregroundStyle(Theme.fg2)
                        .frame(width: Sp.s5)
                        .contentTransition(.numericText(value: Double(i)))
                    Text(q).domyType(Ty.body).foregroundStyle(Theme.fg)
                    Spacer(minLength: 0)
                    DomyButton("移除", variant: .quiet, size: .compact) {
                        Haptic.remove()
                        withAnimation(Feel.change) { store.removeQueue(at: i) }
                    }
                    .accessibilityLabel("移除 \(q)")
                }
                .padding(.leading, Sp.s4)
                .padding(.trailing, Sp.s2)
                .frame(minHeight: Sz.row)
                RowSep()
            }
            HStack(spacing: Sp.s2) {
                TextField("之後想種的，寫一行", text: $queueText)
                    .focused($queueFocused)
                    .submitLabel(.done)
                    .onSubmit { addQueue() }
                    .onChange(of: queueText) { _, v in if v.count > 40 { queueText = String(v.prefix(40)) } }
                    .domyField(focused: queueFocused)
                DomyButton("加入", size: .compact, disabled: queueText.trimmingCharacters(in: .whitespaces).isEmpty) { addQueue() }
            }
            .padding(Sp.s4)
        }
    }

    private func addQueue() {
        withAnimation(Feel.change) { store.addQueue(queueText) }
        queueText = ""
    }

    struct QueueRow: Identifiable {
        let id: String
        let index: Int
        let text: String
    }

    /// 每一列要有自己的身分，移掉中間那一列時才是那一列淡出、下面的往上補。
    /// 同樣的字可以排兩次，所以身分是「字＋第幾次出現」。
    private var queueRows: [QueueRow] {
        var seen: [String: Int] = [:]
        return store.state.queue.enumerated().map { i, q in
            let n = seen[q, default: 0]
            seen[q] = n + 1
            return QueueRow(id: "\(q)#\(n)", index: i, text: q)
        }
    }

    // MARK: 竹籃（Q12）

    private var basketSection: some View {
        DomySection {
            if store.state.basket.isEmpty {
                DomyEmptyState(icon: "basket", title: "竹籃還是空的", detail: "長好的習慣會收在這裡。")
            } else {
                ForEach(Array(store.state.basket.enumerated()), id: \.offset) { i, p in
                    if i > 0 { RowSep() }
                    Button { picked = PotatoPick(index: i) } label: {
                        HStack(spacing: Sp.s3) {
                            PotatoBadge()
                            VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                                Text(p.floor).domyType(Ty.body).foregroundStyle(Theme.fg)
                                Text("\(p.nodes) 條根 · 回來 \(p.ret) 次 · \(p.days) 天")
                                    .domyType(Ty.footnote)
                                    .foregroundStyle(Theme.fg2)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(Ty.footnote.font.weight(.semibold))
                                .foregroundStyle(Theme.fg3)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, Sp.s4)
                        .padding(.vertical, Sp.s3)
                        .frame(minHeight: Sz.row)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(DomyRowPressStyle())
                }
            }
        }
    }

    // MARK: 種到一半的

    private var unfinishedSection: some View {
        DomySection(title: "種到一半的") {
            ForEach(Array(store.state.unfinished.enumerated()), id: \.element.id) { i, u in
                if i > 0 { RowSep() }
                Button { pickedUnfinished = u } label: {
                    HStack(spacing: Sp.s3) {
                        SproutBadge()
                        VStack(alignment: .leading, spacing: Sp.s1 / 2) {
                            Text(u.habit.floor).domyType(Ty.body).foregroundStyle(Theme.fg)
                            Text("做了 \(u.done) 天 · \(u.habit.planted.short) – \(u.end.short)")
                                .domyType(Ty.footnote)
                                .monospacedDigit()
                                .foregroundStyle(Theme.fg2)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(Ty.footnote.font.weight(.semibold))
                            .foregroundStyle(Theme.fg3)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Sp.s4)
                    .padding(.vertical, Sp.s3)
                    .frame(minHeight: Sz.row)
                    .contentShape(Rectangle())
                }
                .buttonStyle(DomyRowPressStyle())
            }
        }
    }
}

/// 開始四問的折線：y 是量表全幅 1 到 7（不寫數字），x 照日期（不是第幾次）；隔超過 10 天的兩點不連線（中間空了）
struct ChartView: View {
    var weekly: [WeeklyReview]

    var body: some View {
        VStack(alignment: .leading, spacing: Sp.s1) {
            axis(Copy.t(.f3top))
            line
            axis(Copy.t(.f3bottom))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("開始四問最近 \(weekly.count) 次，從 \(weekly.first?.date.short ?? "") 到 \(weekly.last?.date.short ?? "")")
    }

    private func axis(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.footnote)
            .foregroundStyle(Theme.fg2)
    }

    private var line: some View {
        Canvas { ctx, size in
            let w = weekly
            guard !w.isEmpty else { return }
            let wd = Double(size.width)
            // 兩頭留出最後一點的半徑
            let pad = Double(Sp.s2)
            let iw = wd - pad * 2
            let ih = Double(size.height) - pad * 2
            let first = w[0].date.dayNumber
            let span = Double(max(1, w[w.count - 1].date.dayNumber - first))
            func X(_ i: Int) -> Double {
                w.count == 1 ? wd / 2 : pad + Double(w[i].date.dayNumber - first) / span * iw
            }
            func Y(_ v: Double) -> Double { pad + ih - (v - 1) / 6 * ih }

            for v in [1.0, 7.0] {
                var grid = Path()
                grid.move(to: CGPoint(x: 0, y: Y(v)))
                grid.addLine(to: CGPoint(x: wd, y: Y(v)))
                ctx.stroke(grid, with: .color(Theme.separator), lineWidth: Sz.hairline)
            }

            let pts = w.enumerated().map { CGPoint(x: X($0.offset), y: Y($0.element.avg)) }
            var path = Path()
            for (i, p) in pts.enumerated() {
                let broken = i > 0 && w[i].date.dayNumber - w[i - 1].date.dayNumber > 10
                if i == 0 || broken { path.move(to: p) } else { path.addLine(to: p) }
            }
            ctx.stroke(path, with: .color(Theme.accent),
                       style: StrokeStyle(lineWidth: Sz.heroRingWidth, lineCap: .round, lineJoin: .round))
            for (i, p) in pts.enumerated() {
                let last = i == pts.count - 1
                let rr: CGFloat = last ? Sp.s1 + Sp.s1 / 2 : Sp.s1 / 2 + Sp.s1 / 4
                let dot = Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr, width: rr * 2, height: rr * 2))
                if last {
                    ctx.fill(dot, with: .color(Theme.surface))
                    ctx.stroke(dot, with: .color(Theme.accent), lineWidth: Sz.heroRingWidth)
                } else {
                    ctx.fill(dot, with: .color(Theme.accent))
                }
            }
        }
        .frame(height: 110) // domy-ignore: 圖表高度
    }
}
