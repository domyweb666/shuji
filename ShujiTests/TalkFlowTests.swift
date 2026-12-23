import XCTest
@testable import Shuji

/// 改版 1209 第 2、6 項：對答流程不靠畫面就能驗的部分。
/// 測試機沒有連 AI（沒有同意過），submitGoal／choose 只會停在「要問同意」，AI 的回覆用 arrived 直接餵。
@MainActor
final class TalkFlowTests: XCTestCase {
    /// 走到第 4 步（對手）：目標、最小一步、時機都答好
    private func atRival() -> TalkModel {
        let m = TalkModel()
        m.submitGoal("每天寫作")
        m.arrived(PlanOutput(type: "options", options: ["打開檔案", "寫一句", "拿起筆"]), at: .floor)
        m.choose("打開檔案", at: .floor)
        m.arrived(PlanOutput(type: "options", options: ["倒好咖啡", "坐上捷運", "洗完澡"]), at: .trigger)
        m.choose("倒好咖啡", at: .trigger)
        m.arrived(PlanOutput(type: "options", options: ["滑手機", "回訊息", "看新聞"]), at: .rival)
        return m
    }

    // MARK: 偏題只退回那一步

    func testOffTopicGoesBackOnlyOneStep() {
        let m = atRival()
        m.choose("幫我寫一封情書", at: .rival)
        m.arrived(PlanOutput(type: "off_topic", lead: "模型的字", options: ["不要顯示"]), at: .block)
        XCTAssertEqual(m.step, .rival, "退回打那句的那一步，不是第 1 步")
        XCTAssertEqual(m.phase, .ready)
        XCTAssertEqual(m.goal, "每天寫作", "前面答的都留著")
        XCTAssertEqual(m.floor, "打開檔案")
        XCTAssertEqual(m.trigger, "倒好咖啡")
        XCTAssertEqual(m.rival, "", "偏題那句不算答案")
        XCTAssertEqual(m.offer.options, ["滑手機", "回訊息", "看新聞"], "這一步原本的選項還在")
        XCTAssertEqual(m.offTopic, "幫我寫一封情書")
        XCTAssertEqual(m.bubble, "幫我寫一封情書")
        XCTAssertFalse(m.showsInput, "選項照樣給")
        // 再挑一個就照常往下
        m.choose("滑手機", at: .rival)
        m.arrived(PlanOutput(type: "options", options: ["手機放客廳", "關通知", "登出"]), at: .block)
        XCTAssertEqual(m.step, .block)
        XCTAssertNil(m.offTopic)
        XCTAssertEqual(m.offTopicCount, 0)
    }

    func testOffTopicOnGoalStillClearsTheGoal() {
        let m = TalkModel()
        m.submitGoal("幫我寫一封信")
        m.arrived(PlanOutput(type: "off_topic"), at: .floor)
        XCTAssertEqual(m.step, .goal)
        XCTAssertEqual(m.goal, "")
        XCTAssertEqual(m.offTopic, "幫我寫一封信")
    }

    func testOffTopicAfterSkippedRivalGoesBackToRival() {
        let m = atRival()
        m.skip()
        m.arrived(PlanOutput(type: "off_topic"), at: .reward)
        XCTAssertEqual(m.step, .rival)
        XCTAssertEqual(m.trigger, "倒好咖啡")
        XCTAssertEqual(TalkModel.source(of: .plan, rivalSkipped: false), .reward)
        XCTAssertEqual(TalkModel.source(of: .reward, rivalSkipped: false), .block)
        XCTAssertEqual(TalkModel.source(of: .floor, rivalSkipped: false), .goal)
    }

    // MARK: 進度照實際會問的步數

    func testProgressIsOneDotPerStep() {
        let m = TalkModel()
        XCTAssertEqual(m.position, 1, "第 1 題就亮 1 個")
        XCTAssertEqual(m.total, 7)
        let r = atRival()
        XCTAssertEqual(r.position, 4)
        XCTAssertEqual(r.total, 7)
        r.choose("滑手機", at: .rival)
        r.arrived(PlanOutput(type: "options", options: ["手機放客廳"]), at: .block)
        r.choose("手機放客廳", at: .block)
        r.arrived(PlanOutput(type: "options", options: ["泡茶"]), at: .reward)
        XCTAssertEqual(r.position, 6)
        r.skip() // 犒賞先不用：這一步問過了，照樣算
        r.arrived(PlanOutput(type: "estimate", difficulty: .medium), at: .plan)
        XCTAssertEqual(r.position, 7)
        XCTAssertEqual(r.total, 7, "種下去那頁全亮")
    }

    /// 對手按「先不用」，擋對手不問：總步數少一，往下只走一格（以前一次跳兩格）
    func testSkippingRivalDropsTheBlockStep() {
        let m = atRival()
        m.skip()
        m.arrived(PlanOutput(type: "options", options: ["泡茶", "聽歌"]), at: .reward)
        XCTAssertEqual(m.step, .reward)
        XCTAssertTrue(m.rivalSkipped)
        XCTAssertEqual(m.path, [.goal, .floor, .trigger, .rival, .reward, .plan])
        XCTAssertEqual(m.position, 5, "從第 4 步走到第 5 步")
        XCTAssertEqual(m.total, 6)
        m.arrived(PlanOutput(type: "estimate", difficulty: .easy), at: .plan)
        XCTAssertEqual(m.position, 6)
        XCTAssertEqual(m.total, 6)
        // 回到對手再選一個：擋對手又要問，回到七步
        XCTAssertTrue(m.back())
        XCTAssertTrue(m.back())
        XCTAssertEqual(m.step, .rival)
        XCTAssertEqual(m.total, 7)
    }

    // MARK: 自己填帶過去的字

    func testManualSeedCarriesWhatWasTyped() {
        let m = TalkModel()
        m.draft = "  每天寫一點東西 "
        XCTAssertEqual(m.manualSeed, TalkModel.ManualSeed(name: "每天寫一點東西"),
                       "第 1 步打的字存成習慣名稱，其他空著")
        XCTAssertNil(m.manualSeed.days, "沒估過天數，種下去用中等難度")
    }

    func testManualSeedCarriesEveryAnswer() {
        let m = atRival()
        m.choose("滑手機", at: .rival)
        m.arrived(PlanOutput(type: "options", options: ["手機放客廳"]), at: .block)
        let s = m.manualSeed
        XCTAssertEqual(s.name, "每天寫作")
        XCTAssertEqual(s.floor, "打開檔案")
        XCTAssertEqual(s.trigger, "倒好咖啡")
        XCTAssertEqual(s.rival, "滑手機")
        XCTAssertEqual(s.block, "")
    }

    func testManualSeedUsesTheEditedGoal() {
        let m = TalkModel()
        m.submitGoal("每天寫作")
        m.arrived(PlanOutput(type: "options", options: ["打開檔案"]), at: .floor)
        XCTAssertTrue(m.back())
        XCTAssertEqual(m.step, .goal)
        XCTAssertEqual(m.draft, "每天寫作", "回第 1 步字還在")
        m.draft = "每天寫三行"
        XCTAssertEqual(m.manualSeed.name, "每天寫三行")
    }

    func testManualSeedTakesHalfTypedFloor() {
        let m = TalkModel()
        m.submitGoal("每天寫作")
        m.arrived(PlanOutput(type: "options", options: ["打開檔案"]), at: .floor)
        m.typeOwn()
        m.draft = "寫一行"
        XCTAssertEqual(m.manualSeed.floor, "寫一行")
    }

    /// 排隊的自己填：第 1 步打的字放進最小一步的輸入框
    func testQueueOwnFloorKeepsTheDraft() {
        let m = TalkModel()
        m.draft = "坐上蒲團"
        m.ownFloor()
        XCTAssertEqual(m.step, .floor)
        XCTAssertTrue(m.typing)
        XCTAssertEqual(m.draft, "坐上蒲團")
    }

    // MARK: 同意頁、取消

    func testDecliningConsentKeepsTheStepAndBackClosesIt() {
        let m = TalkModel()
        m.draft = "每天寫作"
        m.submitGoal("每天寫作")
        XCTAssertTrue(m.needsConsent, "測試機沒同意過，先問同意")
        XCTAssertEqual(m.step, .goal)
        XCTAssertTrue(m.hasAnswers, "答過第 1 題，按取消要先問")
        XCTAssertTrue(m.back(), "同意頁按上一步：回到原本那一步")
        XCTAssertFalse(m.needsConsent)
        XCTAssertEqual(m.step, .goal)
        XCTAssertEqual(m.manualSeed.name, "每天寫作", "改成自己填時帶過去")
    }

    func testFreshTalkHasNoAnswers() {
        let m = TalkModel()
        m.draft = "還沒送出"
        XCTAssertFalse(m.hasAnswers, "只打了字沒送出，取消不用問")
    }

    func testRestartClearsEverything() {
        let m = atRival()
        m.restart()
        XCTAssertEqual(m.step, .goal)
        XCTAssertFalse(m.hasAnswers)
        XCTAssertFalse(m.needsConsent)
        XCTAssertEqual(m.position, 1)
    }

    // MARK: 錯誤分三句

    // MARK: 對答那顆蛋的顏色（2026-12-22）

    /// 蛋先用開始養之後會派到的那一隻：跟真的派的同一個挑法，而且只算不存
    func testEggKindPreviewMatchesTheSlimeYouGet() {
        let today = DayKey(year: 2026, month: 11, day: 28)
        var s = AppState()
        XCTAssertEqual(s.slimeKindPreview(name: "", floor: "", today: today), .honey, "還沒答：沒有類別的那一隻")
        let guess: SlimeKind = s.slimeKindPreview(name: "每天寫作", floor: "打開檔案寫一句", today: today)
        XCTAssertTrue(s.slimes.isEmpty, "只算不存")
        let fresh = Habit(floor: "打開檔案寫一句", trigger: "咖啡端上桌", planted: today, id: "hab-egg", name: "每天寫作")
        s.habit = fresh
        s.addSlime(for: fresh, inherit: nil)
        XCTAssertEqual(s.slimes.first?.kind, guess)
        // 那一隻用過了：下一個同類的會換一隻，預先看的也要跟著換
        let next: SlimeKind = s.slimeKindPreview(name: "每天寫作", floor: "寫三行日記", today: today)
        XCTAssertNotEqual(next, guess)
    }

    func testErrorsSayWhatHappened() {
        XCTAssertEqual(AIClient.failureMessage(for: URLError(.notConnectedToInternet)), AIClient.offlineMessage)
        XCTAssertEqual(AIClient.failureMessage(for: URLError(.networkConnectionLost)), AIClient.offlineMessage)
        XCTAssertEqual(AIClient.failureMessage(for: URLError(.badServerResponse)), AIClient.fallbackMessage)
        XCTAssertEqual(AIClient.failureMessage(for: CocoaError(.fileNoSuchFile)), AIClient.fallbackMessage)
        XCTAssertEqual(AIClient.failureMessage(for: AIClient.Failure(message: "次數用完了")), "次數用完了")
        XCTAssertNotEqual(AIClient.offlineMessage, AIClient.fallbackMessage)
        XCTAssertFalse(AIClient.rescanMessage.contains("設定"), "對答裡到不了設定，不叫人去設定")
    }

    func testWrongLinkSaysWhichKind() async {
        for (scanned, want) in [(true, AIClient.notBridgeMessage), (false, AIClient.notBridgeLinkMessage)] {
            do {
                _ = try await AIClient.shared.connect("https://example.com", scanned: scanned)
                XCTFail("不是習慣史萊姆的網址不能連")
            } catch let f as AIClient.Failure {
                XCTAssertEqual(f.message, want)
            } catch {
                XCTFail("\(error)")
            }
        }
        XCTAssertNotEqual(AIClient.notBridgeMessage, AIClient.notBridgeLinkMessage)
    }
}
