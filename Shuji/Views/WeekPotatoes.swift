import Accessibility
import SwiftUI

// 週報：一排七滴果凍（介面重新規劃 2026-12-23，docs/介面重新規劃-規格.md 第三節 6）。
// 原本是七個小盤子（2026-12-22），再之前是 WeekVineView 的那條藤；資料、那一句話、改法卡、預估都跟原本一樣，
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

/// 週報整頁：上面一排七滴果凍，下面是那一句、說話的牠、改法、預估。底是牆色，一塊一塊隔 24。
/// 整頁打開由外面加 `.fullSheet()`（四問與週報同一張卡；紀錄頁的週報列也是）。
struct WeekPotatoesView: View {
    var report: WeekReport
    var close: () -> Void
    /// 測試用的假回覆；正式版永遠是 nil
    var fake: WeekReviewOutput? = nil
    /// 從紀錄頁的週報列打開：只能看。AI 那句沒存，只放程式寫的那一句，不出改法
    var readOnly = false

    @Environment(Store.self) private var store
    /// 牠說的那一句；nil 是還沒算
    @State private var finding: String? = nil
    @State private var change: WeekChange? = nil
    @State private var changed = false
    @State private var needsConsent = false
    /// 同意送出去之後加一，再問一次
    @State private var round = 0
    /// AI 那句已經換上了
    @State private var replaced = false

    /// 說話的那一隻最寬、最高多少
    private static let slimeWidth: CGFloat = 96 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 84 // domy-ignore: 插畫尺寸

    var body: some View {
        let ledger: Ledger = store.state.ledger(today: store.today)
        let leaves: [WeekLeaf] = ledger.weekLeaves(end: report.end)
        let week: Int = ledger.weekNumber(end: report.end)
        let shape: SlimeShape? = speakerLook.map { SlimeShape.of($0.kind) }
        // 對不到是哪一隻：梅紫淡底配深字（籤的那一組）
        let jelly: Color = shape?.shell ?? Theme.soft
        let jellyInk: Color = shape?.ink ?? Theme.strong
        ScrollView {
            VStack(alignment: .leading, spacing: Sp.s6) {
                top(leaves, week: week)
                WeekPotatoRow(leaves: leaves, jelly: jelly, ink: jellyInk)
                talk
                answer
                if case .trialResult(let r)? = report.observation {
                    TrialResultCard(result: r)
                }
                estimate
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, Sp.s4)
            .padding(.bottom, Sp.s6)
            .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        // 整頁牆色（原本上半是天、下半是土色漸層）
        .wallPage()
        .tint(Theme.accent)
        .task(id: round) { await load() }
        .sheet(isPresented: $needsConsent) {
            AIConsentSheet(agree: agree, decline: { needsConsent = false })
        }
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

    // MARK: 那一句、牠、改法、預估

    /// 那一句全寬，說話的牠小小一隻站在下面
    private var talk: some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            bubble
            speaker
        }
    }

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
                // 頭上的配件高出位子，不要頂到上面那一句
                .padding(.top, width * SlimeView.headroom)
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

    /// 有句子才有按鈕；只能看的週不出改法
    @ViewBuilder
    private var answer: some View {
        if finding != nil {
            if let change, !readOnly {
                changeCard(change)
            } else {
                DomyButton("好", variant: .secondary) { close() }
            }
        }
    }

    private func changeCard(_ c: WeekChange) -> some View {
        VStack(alignment: .leading, spacing: Sp.s3) {
            VStack(alignment: .leading, spacing: Sp.s2) {
                Text(changed ? "改好了" : c.label)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                Text(c.text)
                    .domyType(Ty.title1)
                    .foregroundStyle(Theme.ink)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            if changed {
                DomyButton("好", variant: .secondary) { close() }
            } else {
                VStack(spacing: Sp.s2) {
                    DomyButton("就這樣改") { apply(c) }
                    DomyButton("先不改", variant: .plain, fullWidth: true) { keep() }
                }
            }
        }
        .paperCard()
    }

    /// 做了幾天、大概哪天養成，加一條進度。一張紙卡（原本是白字壓在土上）
    @ViewBuilder
    private var estimate: some View {
        if let p = store.state.estimateProgress(today: store.today), p.total > 0 {
            let date = store.state.estimateDate(today: store.today)
            let walked = Text("做了 \(p.done) 天")
            let grown = Text(verbatim: date.map { "大概 \($0.month)月\($0.day)日養成" } ?? "快養成了")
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

    /// 先放程式寫的那一句，AI 回來再換；卡關掉了（task 取消）就不換
    private func load() async {
        guard let input = store.state.weekReviewInput(end: report.end, today: store.today) else {
            close()
            return
        }
        if finding == nil { settle(WeekWords.fallback(input)) }
        guard !readOnly, !replaced else { return }
        if let fake {
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { replace(fake) }
            return
        }
        guard AIClient.shared.isAvailable else { return }
        guard AIClient.shared.hasConsented else {
            needsConsent = true
            return
        }
        let out = await WeekReviewAI.ask(input, habitId: store.state.habit?.id)
        if !Task.isCancelled, let out { replace(out) }
    }

    /// 程式寫的那一句（沒有改法）
    private func settle(_ text: String) {
        withAnimation(Feel.transition) {
            change = nil
            finding = text
        }
        AccessibilityNotification.Announcement(text).post()
    }

    /// AI 回來了：換句子，有改法就出改法卡
    private func replace(_ out: WeekReviewOutput) {
        let text = WeekWords.sentence(out.finding)
        let same = text == finding
        replaced = true
        withAnimation(Feel.transition) {
            change = store.state.habit.flatMap { WeekChange(out.change, habit: $0) }
            finding = text
        }
        if !same { AccessibilityNotification.Announcement(text).post() }
    }

    private func agree() {
        AIClient.shared.hasConsented = true
        needsConsent = false
        round += 1
    }

    private func apply(_ c: WeekChange) {
        Haptic.select()
        store.updateHabit(via: .week) { c.field.apply(c.text, to: &$0) }
        withAnimation(Feel.change) { changed = true }
    }

    /// 沒別的要看就關掉；試兩週的結果還在下面就留著
    private func keep() {
        if case .trialResult? = report.observation {
            withAnimation(Feel.change) { change = nil }
        } else {
            close()
        }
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
