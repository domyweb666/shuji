import XCTest
@testable import Shuji

/// 對答寫死版（2026-12-25 拿掉 AI，docs/完整版-文字草稿.md 第四節）：不靠畫面就能驗的部分。
/// 五步：選類別 → 選範本 → 確認時間 → 確認備案 → 開始養。題目與選項都在 app 裡，不連網。
@MainActor
final class TalkFlowTests: XCTestCase {
    private var reading: HabitTemplate { HabitTemplates.list(.learn)[0] }

    /// 走到確認備案：類別、範本、時機都答好
    private func atBackup() -> TalkModel {
        let m = TalkModel()
        m.pickCategory(.learn)
        m.pickTemplate(reading)
        m.pickTrigger(reading.trigger)
        return m
    }

    // MARK: 照範本走完

    func testTemplateFillsEveryField() {
        let m = TalkModel()
        XCTAssertEqual(m.step, .kind)
        XCTAssertFalse(m.hasAnswers)
        m.pickCategory(.learn)
        XCTAssertEqual(m.step, .floor)
        XCTAssertEqual(Array(m.templateOptions.map(\.optionTitle).prefix(2)), ["看點書：讀一頁書", "背英文單字：背一個單字"])
        XCTAssertEqual(m.templateOptions.count, HabitTemplates.perCategory)
        XCTAssertEqual(m.bubble, "讀與學")
        m.pickTemplate(reading)
        XCTAssertEqual(m.step, .trigger)
        XCTAssertEqual(m.name, "看點書")
        XCTAssertEqual(m.floor, "讀一頁書")
        XCTAssertEqual(m.triggerOptions.first, "躺上床", "範本帶的時機排第一個")
        XCTAssertEqual(Array(m.triggerOptions.dropFirst()), Phrases.triggerExamples)
        m.pickTrigger("刷完牙")
        XCTAssertEqual(m.step, .backup)
        XCTAssertEqual(m.backupOptions, ["用手機讀一頁電子書", "只做最小一步的一半", "換個地方做一下就好", "睡前補上一下"])
        m.pickBackup(m.backupOptions[0])
        XCTAssertEqual(m.step, .plan)
        XCTAssertEqual(m.trigger, "刷完牙", "每一格都可以改")
        XCTAssertEqual(m.backup, "用手機讀一頁電子書")
        XCTAssertEqual(m.days, HabitDifficulty.medium.days)
        XCTAssertEqual(m.position, m.total, "開始養那頁全亮")
    }

    /// 範本帶的時機剛好也在常用的那幾個裡：不重複出現
    func testOptionsDoNotRepeat() {
        let m = TalkModel()
        m.pickCategory(.sleep)
        m.pickTemplate(HabitTemplates.list(.sleep)[0])
        XCTAssertEqual(m.triggerOptions.filter { $0 == "刷完牙" }.count, 1)
        XCTAssertEqual(m.triggerOptions.first, "刷完牙")
    }

    // MARK: 自己打

    func testOwnFloorIsNotATemplate() {
        let m = TalkModel()
        m.pickCategory(.exercise)
        m.typeOwn()
        XCTAssertTrue(m.showsInput)
        m.draft = "不滑手機"
        XCTAssertFalse(m.canSend, "最小一步不能是不做某件事")
        m.draft = "  拿起跳繩 "
        XCTAssertTrue(m.canSend)
        m.pick(m.draftValue)
        XCTAssertEqual(m.step, .trigger)
        XCTAssertEqual(m.floor, "拿起跳繩")
        XCTAssertEqual(m.name, "", "自己打的沒有習慣那一句")
        XCTAssertNil(m.template)
        XCTAssertEqual(m.triggerOptions, Phrases.triggerExamples)
        XCTAssertEqual(m.backupOptions, Array(HabitPresets.general.backup.prefix(3)))
    }

    func testBackupCanBeSkipped() {
        let m = atBackup()
        XCTAssertTrue(m.step.skippable)
        XCTAssertFalse(TalkModel.Step.trigger.skippable)
        m.skip()
        XCTAssertEqual(m.step, .plan)
        XCTAssertEqual(m.backup, "")
        XCTAssertEqual(m.bubble, "躺上床", "沒有備案，泡泡放時機")
    }

    // MARK: 上一步、換答案

    func testBackWalksTheSamePath() {
        let m = atBackup()
        m.typeOwn()
        XCTAssertTrue(m.back(), "先收起輸入框")
        XCTAssertEqual(m.step, .backup)
        XCTAssertFalse(m.typing)
        XCTAssertTrue(m.back())
        XCTAssertEqual(m.step, .trigger)
        XCTAssertTrue(m.back())
        XCTAssertEqual(m.step, .floor)
        XCTAssertFalse(m.showsInput, "挑的是範本，回來還是選項")
        XCTAssertTrue(m.back())
        XCTAssertEqual(m.step, .kind)
        XCTAssertFalse(m.back())
    }

    func testBackToOwnFloorKeepsWhatWasTyped() {
        let m = TalkModel()
        m.pickCategory(.tidy)
        m.pickFloor("擦一下桌面")
        XCTAssertTrue(m.back())
        XCTAssertEqual(m.step, .floor)
        XCTAssertTrue(m.typing)
        XCTAssertEqual(m.draft, "擦一下桌面")
    }

    func testChangingCategoryClearsLaterAnswers() {
        let m = atBackup()
        m.back()
        m.back()
        m.back()
        m.pickCategory(.learn)
        XCTAssertEqual(m.floor, "讀一頁書", "同一類再進來，答過的還在")
        m.back()
        m.pickCategory(.mood)
        XCTAssertEqual(m.floor, "")
        XCTAssertEqual(m.trigger, "")
        XCTAssertNil(m.template)
    }

    func testAnotherTemplateClearsTriggerAndBackup() {
        let m = atBackup()
        m.pickBackup("睡前補上一下")
        m.back()
        m.back()
        m.back()
        m.pickTemplate(HabitTemplates.list(.learn)[1])
        XCTAssertEqual(m.floor, "背一個單字")
        XCTAssertEqual(m.trigger, "")
        XCTAssertEqual(m.backup, "")
    }

    // MARK: 自己填帶過去的字、排隊

    func testManualSeedCarriesAnswers() {
        XCTAssertEqual(TalkModel().manualSeed, TalkModel.ManualSeed(), "什麼都沒答，從空白填")
        let s = atBackup().manualSeed
        XCTAssertEqual(s, TalkModel.ManualSeed(name: "看點書", floor: "讀一頁書", trigger: "躺上床", backup: ""))
        let m = TalkModel()
        m.pickCategory(.learn)
        m.typeOwn()
        m.draft = "寫一行"
        XCTAssertEqual(m.manualSeed.floor, "寫一行", "打到一半的字也帶過去")
    }

    func testQueuedSentenceStartsAtTrigger() {
        let m = TalkModel()
        m.start(floor: "坐上蒲團")
        XCTAssertEqual(m.step, .trigger)
        XCTAssertEqual(m.floor, "坐上蒲團")
        XCTAssertNil(m.category)
        XCTAssertTrue(m.hasAnswers)
        // 那一句剛好是範本：整份帶進來
        let t = TalkModel()
        t.start(floor: "讀一頁書")
        XCTAssertEqual(t.name, "看點書")
        XCTAssertEqual(t.triggerOptions.first, "躺上床")
    }

    func testQueueOwnFloorGoesStraightToTyping() {
        let m = TalkModel()
        m.ownFloor()
        XCTAssertEqual(m.step, .floor)
        XCTAssertTrue(m.typing)
        XCTAssertTrue(m.showsInput)
    }

    func testRestartClearsEverything() {
        let m = atBackup()
        m.restart()
        XCTAssertEqual(m.step, .kind)
        XCTAssertFalse(m.hasAnswers)
        XCTAssertEqual(m.position, 1)
        XCTAssertEqual(m.total, 5)
    }

    func testClipCountsUTF16() {
        XCTAssertEqual(TalkModel.clip("  讀書 ", 60), "讀書")
        XCTAssertLessThanOrEqual(TalkModel.clip(String(repeating: "🍠", count: 60), 60).utf16.count, 60)
    }

    // MARK: 開始養：對手、擋開、犒賞自動補

    func testPlantFillsTheRestFromPresets() {
        let s = Store(fileURL: nil, backupDir: nil)
        let m = atBackup()
        m.pickBackup(reading.backup)
        s.plant(floor: m.floor, trigger: m.trigger, estimatedDays: m.days, name: m.name, backup: m.backup)
        let h = s.state.habit
        XCTAssertEqual(h?.name, "看點書")
        XCTAssertEqual(h?.backup, "用手機讀一頁電子書")
        XCTAssertEqual(h?.isOwn(.backup), true, "自己選的備案不算 app 補的")
        XCTAssertEqual(h?.rival.isEmpty, false, "對手自動補")
        XCTAssertEqual(h?.block.isEmpty, false, "擋開自動補")
        XCTAssertEqual(h?.reward.isEmpty, false, "犒賞自動補")
        XCTAssertEqual(h?.presets.contains(HabitPresets.Field.rival.rawValue), true)
        // 備案按了先不用：也補一個，而且記成是 app 補的
        let other = Store(fileURL: nil, backupDir: nil)
        other.plant(floor: "讀一頁書", trigger: "躺上床")
        XCTAssertEqual(other.state.habit?.backup.isEmpty, false)
        XCTAssertEqual(other.state.habit?.isOwn(.backup), false)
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
