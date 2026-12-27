import XCTest
@testable import Shuji

/// 小工具上的那一隻：快照帶的欄位、舊快照相容、牠下面那兩行字（docs/史萊姆-不無聊五樣-規格.md 第三節）
@MainActor
final class WidgetSlimeTests: XCTestCase {
    /// 台北 2026-11-26 中午，編號照順序給
    private func makeStore() -> Store {
        let now = Stamp.date("2026-11-26T04:00:00Z")!
        let zone = TimeZone(identifier: "Asia/Taipei")!
        let s = Store(now: { now }, timeZone: { zone }, fileURL: nil, backupDir: nil)
        var n = 0
        s.makeID = { prefix in
            n += 1
            return "\(prefix)-\(n)"
        }
        return s
    }

    // MARK: 快照

    func testSnapshotCarriesSlime() throws {
        let s = makeStore()
        XCTAssertNil(WidgetSnapshot.make(state: s.state, today: s.today).slimeKind, "還沒開始養就沒有牠")

        s.plant(floor: "讀一頁書", trigger: "上床前")
        let id: String = try XCTUnwrap(s.state.habit?.id)
        let egg: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: s.today)
        XCTAssertEqual(egg.slimeKind, SlimeKind.diedou.rawValue)
        XCTAssertEqual(egg.slimeEgg, true, "一天都還沒做是蛋")
        XCTAssertEqual(egg.slimeName, "青金石", "沒取名字是角色名")
        XCTAssertEqual(egg.title, "讀一頁書")
        XCTAssertEqual(egg.status, .none)

        _ = s.logToday()
        let fed: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: s.today)
        XCTAssertEqual(fed.slimeEgg, false, "做了第一天就孵出來")
        XCTAssertEqual(fed.status, .done)
        XCTAssertEqual(fed.nodes, 1)

        s.renameSlime(id, to: "阿圓")
        XCTAssertEqual(WidgetSnapshot.make(state: s.state, today: s.today).slimeName, "阿圓")
        XCTAssertEqual(WidgetSnapshot.make(state: s.state, today: s.today).slimeKind, SlimeKind.diedou.rawValue, "改名字不換一隻")
    }

    func testSnapshotKindIsOneOfTheTen() {
        // 小工具用 rawValue 找圖（Slime-<rawValue>）與眼睛的表（ShujiWidget/WidgetSlime.swift）
        XCTAssertEqual(Set(SlimeKind.allCases.map(\.rawValue)),
                       ["honey", "mint", "taro", "peach", "xiancao", "diedou", "qishui", "buding", "tangyuan", "zhennai"],
                       "加了新的一隻：小工具的圖與 WidgetSlime.swift 的表也要加")
    }

    func testOldSnapshotStillDecodes() throws {
        // 加欄位之前寫出去的快照：沒有 full，也沒有牠的四欄
        let old = #"{"trigger":"上床前","floor":"讀一頁書","nodes":3,"status":"done","day":"2026-11-26","updated":0}"#
        let snap: WidgetSnapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(old.utf8))
        XCTAssertEqual(snap.floor, "讀一頁書")
        XCTAssertEqual(snap.nodes, 3)
        XCTAssertEqual(snap.status, .done)
        XCTAssertNil(snap.full)
        XCTAssertNil(snap.slimeKind)
        XCTAssertNil(snap.slimeEgg)
        XCTAssertNil(snap.slimeName)
        XCTAssertNil(snap.title)

        // 新欄位寫出去再讀回來一樣
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let new: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: s.today, full: true)
        let back: WidgetSnapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(new))
        XCTAssertEqual(back, new)
        XCTAssertEqual(back.slimeKind, "diedou")
    }

    /// 小工具是完整版才有的（2026-12-25）：沒買、舊快照（沒有 full）、連快照都沒有，都畫鎖卡；買了才畫牠。
    /// 鎖不鎖只看 full，快照裡其他的東西照寫（買了馬上就有得畫）
    func testWidgetIsLockedWithoutFull() throws {
        let s = makeStore()
        s.plant(floor: "讀一頁書", trigger: "上床前")
        let bought: WidgetSnapshot = WidgetSnapshot.make(state: s.state, today: s.today, full: true)
        XCTAssertFalse(bought.locked)
        XCTAssertFalse(WidgetSnapshot.locked(bought))
        XCTAssertTrue(WidgetSnapshot.locked(nil), "還沒打開過 app")
        XCTAssertTrue(WidgetSnapshot.make(state: s.state, today: s.today).locked, "沒講買了沒就是沒買")
        for full in [false, nil] as [Bool?] {
            var snap: WidgetSnapshot = bought
            snap.full = full
            let back: WidgetSnapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snap))
            XCTAssertEqual(back.full, full)
            XCTAssertTrue(back.locked)
            XCTAssertTrue(WidgetSnapshot.locked(back))
            XCTAssertEqual(back.slimeKind, bought.slimeKind)
            XCTAssertEqual(back.trigger, "上床前")
        }
    }

    // MARK: 字

    func testWidgetLinesByStatus() throws {
        let waiting = try XCTUnwrap(GlanceCopy.widgetSlime(name: "阿圓", title: "讀一頁書", nodes: 14, status: .none, egg: false))
        XCTAssertEqual(waiting.top, "阿圓在等你")
        XCTAssertEqual(waiting.bottom, "讀一頁書")
        XCTAssertFalse(waiting.asleep)
        XCTAssertEqual(waiting.spoken, "阿圓在等你，讀一頁書")

        let fed = try XCTUnwrap(GlanceCopy.widgetSlime(name: "阿圓", title: "讀一頁書", nodes: 15, status: .done, egg: false))
        XCTAssertEqual(fed.top, "阿圓吃飽了")
        XCTAssertEqual(fed.bottom, "做了 15 天")
        XCTAssertTrue(fed.asleep, "今天做了閉眼")
        XCTAssertEqual(fed.spoken, "阿圓吃飽了，做了 15 天")

        let egg = try XCTUnwrap(GlanceCopy.widgetSlime(name: "紫水晶", title: "讀一頁書", nodes: 0, status: .none, egg: true))
        XCTAssertEqual(egg.top, "還沒孵出來")
        XCTAssertEqual(egg.bottom, "讀一頁書")
        XCTAssertFalse(egg.asleep)

        let leave = try XCTUnwrap(GlanceCopy.widgetSlime(name: "阿圓", title: "讀一頁書", nodes: 14, status: .leave, egg: false))
        XCTAssertEqual(leave.top, GlanceCopy.t(.widgetLeave))
        XCTAssertEqual(leave.bottom, "讀一頁書")
        XCTAssertFalse(leave.asleep)
    }

    func testWidgetLinesKeepOldWordsForOtherStates() {
        // 還沒開始養、放手中、畢業了：不畫牠，照原本的字
        for status in [WidgetSnapshot.Status.empty, .letgo, .dug] {
            XCTAssertNil(GlanceCopy.widgetSlime(name: "阿圓", title: "讀一頁書", nodes: 14, status: status, egg: false))
        }
    }

    func testWidgetLinesDoNotNag() {
        // 不寫連續幾天，不寫催的話
        let all: [WidgetSnapshot.Status] = [.none, .done, .leave]
        for status in all {
            for egg in [false, true] {
                guard let lines = GlanceCopy.widgetSlime(name: "阿圓", title: "讀一頁書", nodes: 14, status: status, egg: egg) else { continue }
                for word in ["連續", "還沒餵", "還沒做", "記得", "趕快"] {
                    XCTAssertFalse(lines.spoken.contains(word), "「\(lines.spoken)」有「\(word)」")
                }
            }
        }
    }
}
