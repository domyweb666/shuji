import XCTest
@testable import Shuji

/// 完整版九項加的存檔欄位（Shuji/Core/FullNine.swift）：舊存檔、舊備份沒有這些鍵也要讀得回來，
/// 新欄位存了要讀得回來，壞掉的只丟那一欄。
final class FullNineFieldsTests: XCTestCase {
    /// 2026-12-25 之前的存檔長這樣：沒有 outfit、farmLayout、health、streakOn，來源也沒有 widget／watch／health
    private let oldSave = """
    {
      "v": 2,
      "habit": {
        "id": "hab-1", "name": "閱讀", "floor": "讀一頁書", "trigger": "上床前",
        "travelFloor": "", "obstacle": "", "backup": "", "why": "",
        "planted": "2026-11-20", "plantedAt": "2026-11-20T13:00:00Z", "tz": "Asia/Taipei",
        "rival": "", "block": "", "reward": "", "presets": []
      },
      "others": [
        { "id": "hab-2", "floor": "走一圈", "trigger": "吃完晚餐", "planted": "2026-12-01" }
      ],
      "pastHabits": [],
      "records": [
        { "id": "rec-1", "habit": "hab-1", "kind": "done", "day": "2026-11-20",
          "at": "2026-11-20T13:05:00Z", "tz": "Asia/Taipei", "source": "hold" },
        { "id": "rec-2", "habit": "hab-1", "kind": "done", "day": "2026-11-21", "source": "shortcut" },
        { "id": "rec-3", "habit": "hab-1", "kind": "leave", "day": "2026-11-22", "source": "backfill", "reason": "旅行" }
      ],
      "reviews": [], "marks": [], "changes": [], "observations": [], "trials": [], "seen": [],
      "gaps": [], "checks": [], "basket": [], "queue": ["坐上蒲團"],
      "slimes": [
        { "habit": "hab-1", "kind": "diedou", "name": "小豆", "asked": true },
        { "habit": "hab-2", "kind": "taro" }
      ],
      "outings": [], "trips": [],
      "settings": {
        "sound": false, "reviewDay": 1, "leave": 2, "check": true, "checkHour": 22, "checkMinute": 30,
        "weekCard": true, "skipReasons": ["旅行", "生病"], "slimeOn": true, "homeView": "haibian"
      },
      "dayOffset": 0
    }
    """

    private func decode(_ text: String) throws -> AppState {
        try JSONDecoder().decode(AppState.self, from: Data(text.utf8))
    }

    private func json(_ state: AppState) throws -> [String: Any] {
        let data: Data = try JSONEncoder().encode(state)
        let raw: Any = try JSONSerialization.jsonObject(with: data)
        return try XCTUnwrap(raw as? [String: Any])
    }

    private func decode(_ obj: [String: Any]) throws -> AppState {
        let data: Data = try JSONSerialization.data(withJSONObject: obj)
        return try JSONDecoder().decode(AppState.self, from: data)
    }

    // MARK: 舊的讀得回來

    func testOldSaveStillDecodes() throws {
        let s = try decode(oldSave)
        // 原本的東西都在
        XCTAssertEqual(s.habit?.id, "hab-1")
        XCTAssertEqual(s.habit?.floor, "讀一頁書")
        XCTAssertEqual(s.habit?.planted, DayKey("2026-11-20"))
        XCTAssertEqual(s.others.map(\.id), ["hab-2"])
        XCTAssertEqual(s.records.map(\.id), ["rec-1", "rec-2", "rec-3"])
        XCTAssertEqual(s.records.map(\.source), [.hold, .shortcut, .backfill])
        XCTAssertEqual(s.records.last?.reason, "旅行")
        XCTAssertEqual(s.queue, ["坐上蒲團"])
        XCTAssertEqual(s.slimes.map(\.kind), [.diedou, .taro])
        XCTAssertEqual(s.slimes.first?.name, "小豆")
        XCTAssertEqual(s.slimes.first?.asked, true)
        XCTAssertFalse(s.settings.sound)
        XCTAssertTrue(s.settings.check)
        XCTAssertEqual(s.settings.checkHour, 22)
        XCTAssertEqual(s.settings.skipReasons, ["旅行", "生病"])
        XCTAssertEqual(s.settings.homeView, "haibian")
        // 新欄位：沒有就是 nil 或預設
        XCTAssertNil(s.habit?.health)
        XCTAssertNil(s.others.first?.health)
        XCTAssertNil(s.slimes.first?.outfit)
        XCTAssertNil(s.slimes.last?.outfit)
        XCTAssertNil(s.farmLayout)
        XCTAssertTrue(s.settings.streakOn, "連續天數預設開")
    }

    /// 舊存檔讀進來再存、再讀，一樣
    func testOldSaveSurvivesRoundTrip() throws {
        let s = try decode(oldSave)
        let back = try decode(json(s))
        XCTAssertEqual(back, s)
    }

    /// 沒設的不寫鍵出去：舊版 app 讀新備份不會多看到東西
    func testUnsetFieldsWriteNoKeys() throws {
        let obj = try json(try decode(oldSave))
        XCTAssertNil(obj["farmLayout"])
        let habit = try XCTUnwrap(obj["habit"] as? [String: Any])
        XCTAssertNil(habit["health"])
        let slimes = try XCTUnwrap(obj["slimes"] as? [[String: Any]])
        XCTAssertNil(slimes.first?["outfit"])
        let settings = try XCTUnwrap(obj["settings"] as? [String: Any])
        XCTAssertEqual(settings["streakOn"] as? Bool, true)
    }

    // MARK: 新的存得進去

    func testNewFieldsRoundTrip() throws {
        var s = try decode(oldSave)
        s.habit?.health = HealthLink(kind: .steps, goal: 8000)
        s.others[0].health = HealthLink(kind: .sleep, goal: 7.5)
        s.slimes[0].outfit = SlimeOutfit(hat: "hat-straw", head: nil, face: "face-glasses")
        s.farmLayout = FarmLayout(order: ["hab-2", "hab-1"],
                                  decor: [FarmDecor(id: "dec-1", source: .keepsake, item: Keepsake.shell.rawValue, slot: 0),
                                          FarmDecor(id: "dec-2", source: .decor, item: "plant", slot: 3)])
        s.settings.streakOn = false
        s.records.append(DayRecord(id: "rec-4", habit: "hab-1", kind: .done, day: DayKey("2026-11-23")!,
                                   at: nil, tz: nil, source: .watch))
        s.records.append(DayRecord(id: "rec-5", habit: "hab-1", kind: .done, day: DayKey("2026-11-24")!,
                                   at: nil, tz: nil, source: .widget))
        s.records.append(DayRecord(id: "rec-6", habit: "hab-1", kind: .done, day: DayKey("2026-11-25")!,
                                   at: nil, tz: nil, source: .health))

        let back = try decode(json(s))
        XCTAssertEqual(back, s)
        XCTAssertEqual(back.habit?.health, HealthLink(kind: .steps, goal: 8000))
        XCTAssertEqual(back.others.first?.health?.kind, .sleep)
        XCTAssertEqual(back.slimes.first?.outfit?.hat, "hat-straw")
        XCTAssertNil(back.slimes.first?.outfit?.head)
        XCTAssertEqual(back.slimes.first?.outfit?.isEmpty, false)
        XCTAssertEqual(back.farmLayout?.order, ["hab-2", "hab-1"])
        XCTAssertEqual(back.farmLayout?.decor.map(\.item), ["shell", "plant"])
        XCTAssertFalse(back.settings.streakOn)
        XCTAssertEqual(back.records.suffix(3).map(\.source), [.watch, .widget, .health])
        // 存檔鍵的名字
        let obj = try json(s)
        XCTAssertNotNil(obj["farmLayout"])
        XCTAssertNotNil((obj["habit"] as? [String: Any])?["health"])
        XCTAssertNotNil((obj["slimes"] as? [[String: Any]])?.first?["outfit"])
    }

    // MARK: 壞掉的只丟那一欄

    func testBrokenNewFieldsDoNotBreakTheFile() throws {
        var obj = try json(try decode(oldSave))
        obj["farmLayout"] = "壞的"
        var habit = try XCTUnwrap(obj["habit"] as? [String: Any])
        habit["health"] = ["kind": "沒有這種", "goal": 1] as [String: Any]
        obj["habit"] = habit
        var settings = try XCTUnwrap(obj["settings"] as? [String: Any])
        settings["streakOn"] = "壞的"
        obj["settings"] = settings
        var slimes = try XCTUnwrap(obj["slimes"] as? [[String: Any]])
        slimes[0]["outfit"] = ["hat": 3, "face": "face-glasses"] as [String: Any]
        obj["slimes"] = slimes

        var back = try decode(obj)
        XCTAssertNil(back.farmLayout)
        XCTAssertNil(back.habit?.health)
        XCTAssertEqual(back.habit?.floor, "讀一頁書")
        XCTAssertTrue(back.settings.streakOn)
        XCTAssertEqual(back.slimes.count, 2, "牠沒有被丟掉")
        XCTAssertNil(back.slimes.first?.outfit?.hat)
        XCTAssertEqual(back.slimes.first?.outfit?.face, "face-glasses")
        XCTAssertEqual(back.records.count, 3)

        // 擺飾某一樣壞掉只丟那一樣
        obj["farmLayout"] = ["order": ["hab-1"],
                             "decor": [["id": "dec-1", "source": "decor", "item": "plant", "slot": 1],
                                       ["id": "dec-2", "source": "沒有這種", "item": "x", "slot": 2]]] as [String: Any]
        back = try decode(obj)
        XCTAssertEqual(back.farmLayout?.order, ["hab-1"])
        XCTAssertEqual(back.farmLayout?.decor.map(\.id), ["dec-1"])
    }
}
