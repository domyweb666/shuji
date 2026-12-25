import Accessibility
import SwiftUI

// 週報：一排七滴果凍（介面重新規劃 2026-12-23，docs/介面重新規劃-規格.md 第三節 6）。
// 原本是七個小盤子（2026-12-22），再之前是 WeekVineView 的那條藤；資料、預估都跟原本一樣。
// 2026-12-25 拿掉 AI：那一句改成手機自己算（Core/WeekRecap.swift），AI 給的改法卡跟著拿掉。
// 只換上面那排圖和底色（整頁牆色，卡是紙）。
// 檔名與型別名（WeekPotatoes、WeekPlate…）先留著沒改。舊的那條藤（WeekVineView.swift）收尾時刪掉了。

/// 一整排果凍念給讀屏聽的那一句
enum WeekPlates {
    /// 例：「這週做了 4 天，跳過 1 天。」數字從那一週的七天來
    static func spoken(_ leaves: [WeekLeaf]) -> String {
        let done: Int = leaves.filter { $0.grown }.count
        let back: Int = leaves.filter { $0.kind == WeekLeaf.Kind.back }.count
        let skipped: Int = leaves.filter { $0.kind == WeekLeaf.Kind.skip }.count
        let missed: Int = leaves.filter { $0.kind == WeekLeaf.Kind.missed }.count
        var parts: [String] = []
        if done > 0 { parts.append("做了 \(done) 天") }
        if back > 0 { parts.append("其中 \(back) 天是回來的") }
        if skipped > 0 { parts.append("跳過 \(skipped) 天") }
        if missed > 0 { parts.append("沒做 \(missed) 天") }
        if parts.isEmpty { return "這週還沒有紀錄。" }
        return "這週" + parts.joined(separator: "，") + "。"
    }
}

/// 週報整頁（2026-12-25 重排）：標題 → 置中的牠和牠說的那一句 → 一排七滴果凍 → 預估 → 最底下「好」。
/// 底是牆色；一塊一塊至少隔 20，卡比內容高時多的高度平均分給間隔，不留半張空白。
/// 整頁打開由外面加 `.fullSheet()`（四問與週報同一張卡；紀錄頁的週報列也是）。
struct WeekPotatoesView: View {
    var report: WeekReport
    var close: () -> Void
    /// 從紀錄頁的週報列打開：只能看。2026-12-25 拿掉 AI 之後兩邊看到的一樣（那一句都是手機自己算的），參數留著
    var readOnly = false

    @Environment(Store.self) private var store
    /// 牠說的那一句；nil 是還沒算
    @State private var finding: String? = nil

    /// 說話的那一隻最寬、最高多少（2026-12-25 放大成這一頁的主角，置中）
    private static let slimeWidth: CGFloat = 200 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 170 // domy-ignore: 插畫尺寸

    var body: some View {
        let ledger: Ledger = store.state.ledger(today: store.today)
        let leaves: [WeekLeaf] = ledger.weekLeaves(end: report.end)
        let week: Int = ledger.weekNumber(end: report.end)
        let shape: SlimeShape? = speakerLook.map { SlimeShape.of($0.kind) }
        // 對不到是哪一隻：梅紫淡底配深字（籤的那一組）
        let jelly: Color = shape?.shell ?? Theme.soft
        let jellyInk: Color = shape?.ink ?? Theme.strong
        GeometryReader { geo in
            ScrollView {
                // 一塊一塊之間至少隔 20；卡比內容高的時候，多出來的高度平均分給每個間隔，「好」落在最底下
                VStack(alignment: .leading, spacing: 0) {
                    top(leaves, week: week)
                    Spacer(minLength: Sp.s5)
                    speaker
                    bubble
                    Spacer(minLength: Sp.s5)
                    WeekPotatoRow(leaves: leaves, jelly: jelly, ink: jellyInk)
                    if case .trialResult(let r)? = report.observation {
                        Spacer(minLength: Sp.s5)
                        TrialResultCard(result: r)
                    }
                    estimate
                    answer
                }
                .padding(.horizontal, Sz.screenMargin)
                .padding(.top, Sp.s4)
                .padding(.bottom, Sp.s5)
                .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                // 內容比卡高就照內容高，可以捲
                .frame(minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        // 整頁牆色（原本上半是天、下半是土色漸層）
        .wallPage()
        .tint(Theme.accent)
        .task { load() }
    }

    // MARK: 最上面：幾天、第幾週、關掉

    private func top(_ leaves: [WeekLeaf], week: Int) -> some View {
        let done: Int = leaves.filter { $0.grown }.count
        // 整頁的卡右上一顆 xmark
        return HStack(alignment: .top, spacing: Sp.s3) {
            header(done, week: week)
            Spacer(minLength: 0)
            RoundIconButton("xmark", label: "關掉") { close() }
        }
    }

    private func header(_ n: Int, week: Int) -> some View {
        let big = Text("\(n) 天")
            .domyType(Ty.largeTitle)
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
        // 壓在牆上，用 sub
        let small = Text("第 \(week) 週")
            .domyType(Ty.body)
            .foregroundStyle(Theme.sub)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Sp.s3) {
                big
                small
            }
            VStack(alignment: .leading, spacing: Sp.s1) {
                big
                small
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        // 名字沿用藤那一版的，拍圖和測試腳本找得到
        .accessibilityIdentifier("week-vine")
    }

    // MARK: 那一句、牠、預估

    /// 現在看的這個習慣的那一隻（還沒做過就是蛋）。對不到就不畫
    private var speakerLook: SlimeLook? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)?.look
    }

    @ViewBuilder
    private var speaker: some View {
        if let look = speakerLook {
            let width: CGFloat = SlimeView.fitted(look.kind, width: WeekPotatoesView.slimeWidth,
                                                  height: WeekPotatoesView.slimeHeight)
            SlimeView(look: look, width: width)
                // 頭上的配件高出位子，不要頂到上面的標題
                .padding(.top, width * SlimeView.headroom)
                // 置中當這一頁的主角；下面隔 12 接牠說的那一句
                .frame(maxWidth: .infinity)
                .padding(.bottom, Sp.s3)
                .accessibilityHidden(true)
        }
    }

    private var bubble: some View {
        Group {
            if let finding {
                Text(finding)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            } else {
                PlateThinkingDots()
            }
        }
        .paperCard()
        .accessibilityIdentifier("week-finding")
    }

    /// 有句子才有按鈕。前面那個間隔一定在：按鈕還沒出來的時候，上面的東西也不會掉到卡的最底下
    @ViewBuilder
    private var answer: some View {
        Spacer(minLength: Sp.s5)
        if finding != nil {
            DomyButton("好", variant: .secondary) { close() }
        }
    }

    /// 做了幾天、大概哪天養成，加一條進度。一張紙卡（原本是白字壓在土上）
    @ViewBuilder
    private var estimate: some View {
        if let p = store.state.estimateProgress(today: store.today), p.total > 0 {
            let date = store.state.estimateDate(today: store.today)
            let walked = Text("做了 \(p.done) 天")
            let grown = Text(verbatim: date.map { "大概 \($0.month)月\($0.day)日養成" } ?? "快養成了")
            Spacer(minLength: Sp.s5)
            VStack(alignment: .leading, spacing: Sp.s3) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Sp.s3) {
                        walked
                        Spacer(minLength: Sp.s3)
                        grown
                    }
                    VStack(alignment: .leading, spacing: Sp.s1) {
                        walked
                        grown
                    }
                }
                .domyType(Ty.headline)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                FillBar(value: Double(p.done) / Double(p.total), color: Theme.accent, height: Sp.s2)
                    .accessibilityHidden(true)
            }
            .paperCard()
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: 動作

    /// 那一句手機自己算（WeekRecap）：這週做了幾天、沒做的日子集中在星期幾、跟上週比。不連網
    private func load() {
        guard let input = store.state.weekRecapInput(end: report.end, today: store.today) else {
            close()
            return
        }
        guard finding == nil else { return }
        let text: String = WeekRecap.text(input)
        withAnimation(Feel.transition) { finding = text }
        AccessibilityNotification.Announcement(text).post()
    }
}

// MARK: - 一排七滴果凍

/// 週一到週日（照那一週的七天）一天一滴，下面標星期。讀屏整排念成一句。
/// jelly、ink 是這隻史萊姆的殼色與墨色（`SlimeShape.of(kind).shell`／`.ink`）。
/// 寬 375 的手機：內容寬 335，六個間距各 4，一欄 44.4，果凍 34 放得下；
/// 開了放大顯示（寬 320）一欄 36.5，也放得下
struct WeekPotatoRow: View {
    var leaves: [WeekLeaf]
    var jelly: Color
    var ink: Color

    var body: some View {
        HStack(alignment: .top, spacing: Sp.s1) {
            ForEach(leaves, id: \.day) { leaf in
                VStack(spacing: Sp.s2) {
                    WeekPlate(kind: leaf.kind, jelly: jelly, ink: ink)
                    // 壓在牆上，用 sub
                    Text(leaf.day.weekName)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.sub)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WeekPlates.spoken(leaves))
        .accessibilityAddTraits(.isImage)
    }
}

/// 一天的那一滴。跟原本七片葉、七個盤子的狀態一對一：
/// 做了、回來那天＝實心的果凍（牠的亮色，外面一圈牠的墨色細邊）；跳過＝虛線的空圈（跟月曆的跳過同一個意思）；
/// 沒做、已經過去＝空圈；還沒到（或不用記的日子）＝淡淡的空圈。
/// 沒做的那天不加表情、不用紅色，星期的字也不加粗
struct WeekPlate: View {
    var kind: WeekLeaf.Kind
    var jelly: Color
    var ink: Color

    /// 一滴多寬（跟月曆格裡的一樣大）；高是寬的 0.9
    static let size: CGFloat = HomeSize.dropOnCalendar
    private static let squat: CGFloat = 0.9
    /// 還沒到的那幾天整個淡多少
    private static let faint: Double = 0.4
    /// 果凍的邊、跳過的虛線多粗
    private static let thin: CGFloat = Sz.hairline * 1.5
    private static let dash: [CGFloat] = [4, 3] // domy-ignore: 虛線一段多長、空多少
    /// 果凍外面那一圈邊：牠的墨色淡一半（白殼那隻在淺色牆上、深殼那隻在深色牆上，靠這一圈才看得出形狀）
    private static let edgeFade: Double = 0.5

    private var fade: Double {
        kind == WeekLeaf.Kind.none ? WeekPlate.faint : 1
    }

    var body: some View {
        mark
            .frame(width: WeekPlate.size, height: WeekPlate.size * WeekPlate.squat)
            .opacity(fade)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var mark: some View {
        switch kind {
        case .done, .back:
            JellyDrop(color: jelly, size: WeekPlate.size, filled: true)
                .overlay {
                    JellyDropShape().stroke(ink.opacity(WeekPlate.edgeFade), lineWidth: WeekPlate.thin)
                }
        case .skip:
            JellyDropShape()
                .stroke(Theme.faint, style: StrokeStyle(lineWidth: WeekPlate.thin, dash: WeekPlate.dash))
                .padding(WeekPlate.thin / 2)
        case .missed, .none:
            JellyDrop(color: Theme.faint, size: WeekPlate.size, filled: false)
        }
    }
}

// MARK: - 小零件

/// 還在想：三個點
private struct PlateThinkingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 0.4)) { timeline in
            let on = Int(timeline.date.timeIntervalSinceReferenceDate / 0.4) % 3
            HStack(spacing: Sp.s2) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(Theme.sub)
                        .opacity(reduceMotion || i == on ? 1 : 0.3)
                        .frame(width: Sp.s2, height: Sp.s2)
                }
            }
        }
        .frame(minHeight: Sp.s6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("在想")
    }
}
