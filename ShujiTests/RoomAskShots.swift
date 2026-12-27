import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 牠在窗台開口問（房間三面牆 E 包，Shuji/Views/SillAsk.swift）。各有 -Dark：
///   Room-Ask-Dig        泡泡「養成了嗎？」，木櫃上「養成了｜還沒」
///   Room-Ask-Pressure   泡泡是壓力週那一句，紙卡上兩顆長按鈕、右上「晚點再說」
///   Room-Ask-Review1    泡泡是四問第 1 題，紙卡上四段進度與七格
///   Room-Ask-LetGoEnd   放手兩週到了（12/8）：泡泡是那一題，紙卡上點天數
///   Room-Ask-RemindOff  泡泡「你已經不需要我提醒了」，木櫃上「好｜繼續提醒」
/// 背景不靠窗台那一頁（A 包同時在改）：一面牆、一塊木櫃、站在線上的牠，上面疊 SillAskLayer。
/// 2026-12-27 木櫃縮成一條（114）：紙卡照舊至少 243 高（RoomSize.askPaper），會蓋過窗台與牠的下半身。
@MainActor
final class RoomAskShots: XCTestCase {
    func testAskDig() throws {
        try shootAsk("Room-Ask-Dig", ask: .dig)
    }

    func testAskPressure() throws {
        try shootAsk("Room-Ask-Pressure", ask: .pressure)
    }

    func testAskReview1() throws {
        try shootAsk("Room-Ask-Review1", ask: .review)
    }

    func testAskRemindOff() throws {
        try shootAsk("Room-Ask-RemindOff", ask: .remindOff)
    }

    /// 11/24 開始放手，12/8 那天到期：不是自動問的那幾張，ask 是空的也會問
    func testAskLetGoEnd() throws {
        let due = DayKey(year: 2026, month: 12, day: 8)
        try RoomShot.pair("Room-Ask-LetGoEnd", settle: 2.5,
                          make: { try RoomShot.store(ShotData.state(.letgo), day: due) }) { _ in
            RoomAskStage(ask: nil)
        }
    }

    /// 這一層說了算的三件事：有一張要問就佔掉長按排；沒有就不佔；版面跟共用的 RoomLayout 同一組數字
    func testAskingFlag() {
        XCTAssertFalse(SillAskLayer.asking(nil))
        XCTAssertTrue(SillAskLayer.asking(.dig))
        XCTAssertTrue(SillAskLayer.asking(.review))
        XCTAssertTrue(SillAskLayer.asking(.back))
        XCTAssertTrue(SillAskScene.review.isCard)
        XCTAssertTrue(SillAskScene.pressure.isCard)
        XCTAssertTrue(SillAskScene.letGoEnd.isCard)
        XCTAssertFalse(SillAskScene.dig.isCard)
        XCTAssertFalse(SillAskScene.back.isCard)
        // 紙卡的最小高不跟著木櫃縮
        XCTAssertEqual(RoomSize.askPaper, 243, accuracy: 0.5)
        XCTAssertGreaterThan(RoomSize.askPaper, RoomSize.cabinet)
    }

    private func shootAsk(_ name: String, ask: AutoAsk) throws {
        try RoomShot.pair(name, settle: 2.5,
                          make: { try RoomShot.store(ShotData.state(doneToday: true)) }) { _ in
            RoomAskStage(ask: ask)
        }
    }
}

/// 截圖用的窗台：牆與地板、木櫃、牠，上面疊牠開口問的那一層
private struct RoomAskStage: View {
    var ask: AutoAsk?
    @Environment(Store.self) private var store

    /// 分頁膠囊加手勢條那一段（RootView 給三面牆的就是這個值）
    private var inset: CGFloat { PageTabs.clearance + RoomShot.phoneSafe.bottom }

    private var look: SlimeLook? {
        guard let h = store.state.habit else { return nil }
        return store.state.slimeProfile(h.id, today: store.today)?.look
    }

    var body: some View {
        RoomWall {
            Color.clear
        }
        .overlay { backdrop }
        .overlay { SillAskLayer(ask: .constant(ask)) }
        .environment(\.domyBottomInset, inset)
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private var backdrop: some View {
        GeometryReader { geo in
            let room: RoomLayout = SillAskLayer.layout(geo, bottomInset: inset)
            ZStack(alignment: .topLeading) {
                // 木頭從牠站的線鋪到地板線：窗台那一段 36 加木櫃 114
                Image("Home-Front")
                    .resizable()
                    .scaledToFill()
                    .frame(width: room.size.width, height: RoomSize.cabinet + RoomSize.strip)
                    .clipped()
                    .offset(y: room.sky)
                if let look {
                    let width: CGFloat = 150
                    let height: CGFloat = SlimeView.height(look.kind, width: width)
                    SlimeView(look: look, width: width)
                        .frame(width: width, height: height)
                        .offset(x: (room.size.width - width) / 2, y: room.sky - height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
        }
        .accessibilityHidden(true)
    }
}
