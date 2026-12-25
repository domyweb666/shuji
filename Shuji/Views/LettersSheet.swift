import SwiftUI

// 月曆牆那一疊信點開的清單（房間三面牆 2026-12-25，docs/房間三面牆-規格.md 第二節「月曆牆」、第三節「一疊信」）。
// 信的順序照 AppState.letters(today:)（Core/RoomRule.swift）：年度回顧、看過的週報（新到舊）、看這一季、以前的年度回顧。
// 這裡只列出來，點了開原本的畫面：
// - 週報：WeekPotatoesView(readOnly: true)，整頁
// - 年度回顧、以前的回顧：YearReviewView
// - 看這一季：SeasonAuditSheet
// 年度回顧與看這一季是完整版的：沒買的人右邊寫「完整版」，點了開付費頁（跟原本設定裡那三列一樣）。

/// 信的清單點了哪一封，要開哪個畫面
enum LetterOpen: Identifiable {
    case week(ReviewedWeek)
    case year(YearReview)
    case season(String)
    case paywall(FullFeature)

    var id: String {
        switch self {
        case .week(let w): return "week-" + w.id
        case .year(let r): return "year-\(r.year)"
        case .season(let habit): return "season-" + habit
        case .paywall(let feature): return "paywall-" + feature.rawValue
        }
    }
}

/// 牠寫的信：一封一列，新的在上面
struct LettersSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var open: LetterOpen? = nil
    private let purchases = Purchases.shared

    /// 超過這麼多封就整頁打開（照內容高會頂到螢幕外）
    private static let tall: Int = 6

    var body: some View {
        let all: [RoomLetter] = store.state.letters(today: store.today)
        SheetFrame(full: all.count > LettersSheet.tall, close: true) {
            VStack(alignment: .leading, spacing: Sp.s5) {
                SheetTitle("牠寫的信")
                if all.isEmpty {
                    SheetNote("還沒有信")
                } else {
                    list(all)
                }
            }
        }
        .sheet(item: $open) { which in
            page(which)
        }
    }

    private func list(_ all: [RoomLetter]) -> some View {
        Card {
            ForEach(Array(all.enumerated()), id: \.element.id) { i, letter in
                if i > 0 { RowSep() }
                row(letter)
            }
        }
    }

    @ViewBuilder
    private func row(_ letter: RoomLetter) -> some View {
        switch letter {
        case .week(let w):
            RowButton(text: letter.title, value: "\(w.done) 天") { open = LetterOpen.week(w) }
                .accessibilityLabel("第 \(w.number) 週，做了 \(w.done) 天")
        case .year(let r):
            lockedRow(letter.title, feature: FullFeature.yearReview, locked: YearReviewWords.locked) {
                open = LetterOpen.year(r)
            }
        case .season(let habit):
            lockedRow(SeasonWords.entry, feature: FullFeature.audit, locked: SeasonWords.locked) {
                open = LetterOpen.season(habit)
            }
        case .pastYear(let y):
            lockedRow(letter.title, feature: FullFeature.yearReview, locked: YearReviewWords.locked) {
                if let r: YearReview = store.state.yearReview(year: y, today: store.today) {
                    open = LetterOpen.year(r)
                }
            }
        }
    }

    /// 完整版才看得到的那幾封：沒買的右邊寫「完整版」，點了開付費頁
    private func lockedRow(_ title: String, feature: FullFeature, locked: String,
                           go: @escaping () -> Void) -> some View {
        let full: Bool = purchases.can(feature)
        let value: String? = full ? nil : locked
        return RowButton(text: title, value: value) {
            if full {
                go()
            } else {
                open = LetterOpen.paywall(feature)
            }
        }
    }

    @ViewBuilder
    private func page(_ which: LetterOpen) -> some View {
        switch which {
        case .week(let w):
            WeekPotatoesView(report: store.state.pastWeekReport(end: w.end, today: store.today),
                             close: { open = nil }, readOnly: true)
                .fullSheet()
        case .year(let r):
            YearReviewView(review: r)
        case .season(let habit):
            // 按了會離開的按鈕（去改習慣、放手、不養了）：連這張清單一起收
            SeasonAuditSheet(habitID: habit, leave: { dismiss() })
        case .paywall(let feature):
            PaywallSheet(from: feature)
        }
    }
}
