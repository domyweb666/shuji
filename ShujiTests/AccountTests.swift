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

    /// 付費頁的格子：每一項都有一格，不重複，照規格的順序；AI 規劃那一句拿掉了，季稽核留著
    func testPaywallTilesCoverEveryFeature() {
        let all: [FullPromise.Tile] = FullPromise.tiles()
        XCTAssertEqual(all.map(\.feature), FullPromise.order)
        XCTAssertEqual(Set(all.map(\.feature)), Set(FullFeature.allCases))
        XCTAssertEqual(all.count, FullFeature.allCases.count)
        for tile in all {
            XCTAssertFalse(tile.icon.isEmpty)
            XCTAssertFalse(tile.label.isEmpty)
            XCTAssertFalse(tile.text.isEmpty)
            XCTAssertFalse(tile.text.contains("AI"), "AI 拿掉了，付費頁不提")
        }
        XCTAssertEqual(all.last?.text, FullPromise.audit)
        // 承諾句寫死，數字要跟程式一樣
        XCTAssertEqual(FullPromise.habits, "同時養到 \(Store.fullHabits) 隻（免費 \(Store.freeHabits) 隻）。")
    }

    /// 從哪一項進來，那一格排第一，其餘順序不變
    func testPaywallPutsTheEntryFeatureFirst() {
        for from in FullFeature.allCases {
            let tiles: [FullFeature] = FullPromise.tiles(from: from).map(\.feature)
            XCTAssertEqual(tiles.first, from)
            XCTAssertEqual(Array(tiles.dropFirst()), FullPromise.order.filter { $0 != from })
        }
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
