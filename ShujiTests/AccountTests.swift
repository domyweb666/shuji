import XCTest
@testable import Shuji

/// 匿名帳號、付費頁的承諾句、AI 信封裡的購買紀錄（docs/完整版買斷-規格.md）
@MainActor
final class AccountTests: XCTestCase {
    /// 伺服器只收這個樣子的帳號
    func testAccountLooksLikeWhatServerAccepts() {
        let id = CreditAccount.id
        XCTAssertNotNil(id.range(of: "^[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}$", options: .regularExpression))
        XCTAssertEqual(CreditAccount.id, id, "同一次執行要拿到同一個帳號")
    }

    private struct Input: Encodable { var goal: String }

    private func keys(account: String?, id: String?, jws: String?) throws -> Set<String> {
        let envelope = AIEnvelope(ts: 1, habit_id: nil, account: account, request_id: id, full_jws: jws, input: Input(goal: "寫作"))
        let data: Data = try JSONEncoder().encode(envelope)
        let raw: Any = try JSONSerialization.jsonObject(with: data)
        let json: [String: Any] = try XCTUnwrap(raw as? [String: Any])
        return Set(json.keys)
    }

    func testEnvelopeSendsReceiptOnlyWhenBought() throws {
        XCTAssertEqual(try keys(account: "a", id: "b", jws: "x.y.z"), ["ts", "account", "request_id", "full_jws", "input"])
        XCTAssertEqual(try keys(account: "a", id: "b", jws: nil), ["ts", "account", "request_id", "input"], "沒買就整個鍵不送")
        XCTAssertEqual(try keys(account: nil, id: nil, jws: nil), ["ts", "input"], "走電腦那條")
    }

    func testServerFailureKnowsNeedsFull() {
        let need = AIClient.serverFailure(Data(#"{"error":"needs_full","message":"送的 2 次用完了"}"#.utf8), status: 402)
        XCTAssertTrue(need.needsFull)
        XCTAssertEqual(need.message, "送的 2 次用完了")

        let bare = AIClient.serverFailure(Data(), status: 402)
        XCTAssertTrue(bare.needsFull)
        XCTAssertEqual(bare.message, AIClient.needsFullMessage)

        let limited = AIClient.serverFailure(Data(#"{"error":"rate_limited"}"#.utf8), status: 429)
        XCTAssertFalse(limited.needsFull)
        XCTAssertTrue(limited.rateLimited)
        XCTAssertEqual(limited.message, AIClient.fallbackMessage)
    }

    /// 付費頁（主打三樣＋還有）：每一項不是在某張大卡裡、就是「還有」的一行，不重複也不漏；AI 不提
    func testPaywallCoversEveryFeature() {
        let inHeroes: [FullFeature] = FullPromise.Hero.allCases.flatMap(\.features)
        let inMore: [FullFeature] = FullPromise.moreLines.map(\.feature)
        let all: [FullFeature] = inHeroes + inMore
        XCTAssertEqual(Set(all), Set(FullFeature.allCases))
        XCTAssertEqual(all.count, FullFeature.allCases.count, "有一項出現兩次")
        XCTAssertEqual(FullPromise.heroes().count, 3)
        XCTAssertEqual(FullPromise.moreList().map(\.feature), inMore)

        // 畫面上新寫的每一句：不是空的，不提 AI，沒有專案禁用的「才」和驚嘆號
        var words: [String] = [FullPromise.moreTitle] + FullPromise.moreLines.map(\.text)
        for hero in FullPromise.Hero.allCases { words += [hero.title, hero.detail] }
        for text in words {
            XCTAssertFalse(text.isEmpty)
            for bad in ["AI", "才", "！", "!", "解鎖", "體驗", "專屬"] {
                XCTAssertFalse(text.contains(bad), "「\(text)」有「\(bad)」")
            }
        }
        // 承諾句每一項都還在
        for feature in FullFeature.allCases {
            XCTAssertFalse(FullPromise.text(feature).isEmpty)
            XCTAssertFalse(FullPromise.text(feature).contains("AI"), "AI 拿掉了，付費頁不提")
        }
        // 數字要跟程式一樣：承諾句寫死的那一句，和「還有」裡算出來的那幾行
        XCTAssertEqual(FullPromise.habits, "同時養到 \(Store.fullHabits) 隻（免費 \(Store.freeHabits) 隻）。")
        let lines: [FullFeature: String] = Dictionary(uniqueKeysWithValues: FullPromise.moreLines.map { ($0.feature, $0.text) })
        XCTAssertTrue(lines[.fiveHabits]?.contains("\(Store.fullHabits) 隻") ?? false)
        XCTAssertTrue(lines[.templates]?.hasPrefix("\(HabitTemplates.all.count) 個") ?? false)
        // 名字跟 app 裡叫的一樣
        XCTAssertTrue(lines[.audit]?.hasPrefix(SeasonWords.entry) ?? false)
        XCTAssertTrue(lines[.yearReview]?.hasPrefix(YearReviewWords.cardSub) ?? false)
    }

    /// 從哪一項進來：是主打三樣之一，那張卡排第一；是「還有」裡的一項，那一行排第一。其餘順序不變
    func testPaywallPutsTheEntryFeatureFirst() {
        let cards: [FullPromise.Hero] = FullPromise.Hero.allCases
        let lines: [FullFeature] = FullPromise.moreLines.map(\.feature)
        for from in FullFeature.allCases {
            let heroes: [FullPromise.Hero] = FullPromise.heroes(from: from)
            let more: [FullFeature] = FullPromise.moreList(from: from).map(\.feature)
            if let hero = FullPromise.Hero.of(from) {
                XCTAssertEqual(heroes.first, hero, from.rawValue)
                XCTAssertEqual(Array(heroes.dropFirst()), cards.filter { $0 != hero }, from.rawValue)
                XCTAssertEqual(more, lines, from.rawValue)
            } else {
                XCTAssertEqual(heroes, cards, from.rawValue)
                XCTAssertEqual(more.first, from, from.rawValue)
                XCTAssertEqual(Array(more.dropFirst()), lines.filter { $0 != from }, from.rawValue)
            }
        }
        XCTAssertEqual(FullPromise.heroes(from: nil), cards)
        XCTAssertNil(FullPromise.Hero.of(nil))
    }

    /// 每一項現在都跟著完整版
    func testEveryFeatureFollowsFullVersion() {
        #if DEBUG
        let old: Bool = Purchases.shared.debugFull
        defer { Purchases.shared.debugFull = old }
        Purchases.shared.debugFull = true
        for f in FullFeature.allCases { XCTAssertTrue(Purchases.shared.can(f), f.rawValue) }
        #endif
        for f in FullFeature.allCases { XCTAssertEqual(Purchases.shared.can(f), Purchases.shared.isFull, f.rawValue) }
    }
}
