import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 房間三面牆的元件總表（0 地基）。一張 402×874 放不下全部，拆兩張：
///   Room-Kit(-Dark)     窗台那面牆與共用的：便條（小、大）、「新」、窗把手、果凍罐、蠟燭、木櫃上的細框按鈕、矮櫃的抽屜面板與貼紙小櫃門（3 張、2 張）、地板
///   Room-Kit-2(-Dark)   架子牆與月曆牆的：軟木板、帽架、木架、紙箱、掛曆、一疊信、草帽與鉤子
/// 拍法與資料用 RoomShotKit.swift 的 RoomShot。
@MainActor
final class RoomKitShots: XCTestCase {
    func testRoomKit() throws {
        try RoomShot.pair("Room-Kit", make: { try RoomShot.store(ShotData.state()) }) { _ in
            RoomKitSheetA()
        }
    }

    func testRoomKit2() throws {
        try RoomShot.pair("Room-Kit-2", make: { try RoomShot.store(ShotData.state()) }) { _ in
            RoomKitSheetB()
        }
    }

    /// 版面代號照規格第二節「共用版面」的數字（畫板 393×852、iPhone SE）
    func testRoomLayoutNumbers() {
        let inset: CGFloat = PageTabs.clearance + 34
        let board = RoomLayout(size: CGSize(width: 393, height: 852), top: 59, bottomInset: inset)
        // 地板線：852 −（98 ＋ 24）＝ 730
        XCTAssertEqual(board.floorY, 730, accuracy: 0.5)
        // 2026-12-27 排法 A：木櫃縮成一條，高 8＋22＋12＋60＋12＝114（抽屜、櫃門搬到架子牆）
        // 木櫃頂 730 − 114 ＝ 616；牠站的線 616 − 36 ＝ 580
        XCTAssertEqual(board.cabinetTop, 616, accuracy: 0.5)
        XCTAssertEqual(board.sky, 580, accuracy: 0.5)
        // 成長條 616＋8＝624…646；長按排 646＋12＝658…718；到地板線 730 − 718 ＝ 12
        XCTAssertEqual(board.growRow.minY, board.cabinetTop + 8, accuracy: 0.5)
        XCTAssertEqual(board.growRow.height, 22, accuracy: 0.5)
        XCTAssertEqual(board.holdRow.minY, board.growRow.maxY + 12, accuracy: 0.5, "成長條離長按排 12")
        XCTAssertEqual(board.holdRow.maxY, 718, accuracy: 0.5)
        XCTAssertEqual(board.floorY - board.holdRow.maxY, 12, accuracy: 0.5, "長按排離地板線 12")
        XCTAssertEqual(board.growRow.minY - board.sky, 44, accuracy: 0.5, "成長條離牠站的線 44（墊布底在 20）")
        // 窗頂 59＋20＝79；窗底 580 − 16 ＋ 4 ＝ 568；窗高 568 − 79 ＝ 489（不到上限 600）
        XCTAssertEqual(board.windowTop, 79, accuracy: 0.5)
        XCTAssertEqual(board.windowHeight, 489, accuracy: 0.5)
        XCTAssertEqual(board.corkRows, 2)
        XCTAssertFalse(board.short)
        XCTAssertEqual(board.noteOrigin.y, board.windowTop + 22, accuracy: 0.5)
        XCTAssertEqual(board.noteWidth, 196.5, accuracy: 0.5)

        // iPhone SE：地板線 667 −（64 ＋ 24）＝ 579；牠站的線 579 − 114 − 36 ＝ 429；
        // 窗頂 20＋20＝40，窗底 429 − 16 ＋ 4 ＝ 417，窗高 377
        let se = RoomLayout(size: RoomShot.se, top: 20, bottomInset: PageTabs.clearance)
        XCTAssertEqual(se.floorY, 579, accuracy: 0.5)
        XCTAssertEqual(se.sky, 429, accuracy: 0.5)
        XCTAssertEqual(se.windowHeight, 377, accuracy: 0.5)
        XCTAssertEqual(se.corkRows, 1)
        XCTAssertFalse(se.short, "iPhone SE 的窗高 377，過了 320：便條與把手照一般的排")
        XCTAssertEqual(se.noteOrigin.y, se.windowTop + 22, accuracy: 0.5)

        // 比 SE 還矮的畫面（高 560）：地板線 560 − 88 ＝ 472，牠站的線 322，窗底 310，窗頂 20，窗高 290，算矮窗
        let low = RoomLayout(size: CGSize(width: 375, height: 560), top: 0, bottomInset: PageTabs.clearance)
        XCTAssertEqual(low.windowHeight, 290, accuracy: 0.5)
        XCTAssertTrue(low.short, "矮窗：便條貼到窗框頂，把手換到右邊窗框")
        XCTAssertEqual(low.noteOrigin.y, low.windowTop + 6, accuracy: 0.5)

        // 很高的畫面：地板線 1200 − 122 ＝ 1078，牠站的線 928，窗底 916；窗高封頂 600，窗頂 316，多的留給窗上的牆
        let tall = RoomLayout(size: CGSize(width: 440, height: 1200), top: 62, bottomInset: inset)
        XCTAssertEqual(tall.windowHeight, 600, accuracy: 0.5)
        XCTAssertGreaterThan(tall.windowTop, tall.top + 20)

        // 矮櫃的小櫃門：3 張 36 ＋ 把手 8 ＋ 左右各 6 ＝ 128；2 張是 92
        XCTAssertEqual(StickerDoor.width(slots: 3), 128, accuracy: 0.5)
        XCTAssertEqual(StickerDoor.width(slots: 2), 92, accuracy: 0.5)
    }
}

/// 第一張：窗台那面牆與共用的
private struct RoomKitSheetA: View {

    var body: some View {
        RoomWall {
            VStack(alignment: .leading, spacing: Sp.s5) {
                notes
                sillThings
                cabinet
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, Sp.s6)
        }
        .ignoresSafeArea()
    }

    private var notes: some View {
        HStack(alignment: .top, spacing: Sp.s4) {
            RoomNote(trigger: "咖啡端上桌", floor: "打開檔案寫一句", sub: "每天寫作 · 做了 13 天")
                .frame(width: 176)
            RoomNote(trigger: "咖啡端上桌", floor: "打開檔案寫一句", sub: "每天寫作 · 做了 13 天", big: true) {
                Text("改這個習慣")
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.ink)
            }
        }
        .padding(.top, Sp.s8)
    }

    private var sillThings: some View {
        VStack(alignment: .leading, spacing: Sp.s4) {
            HStack(alignment: .bottom, spacing: Sp.s4) {
                SillCandle(lit: true, image: true)
                SillCandle(lit: false, image: true)
                JellyJar(drops: 0, jar: true)
                JellyJar(drops: 3, jar: true)
                JellyJar(drops: 7, jar: true)
                Spacer(minLength: 0)
            }
            HStack(spacing: Sp.s6) {
                WindowLatch(ready: false)
                WindowLatch(ready: true)
                Spacer(minLength: 0)
                NewBadge()
            }
        }
    }

    private var cabinet: some View {
        VStack(spacing: Sp.s3) {
            HStack(spacing: Sp.s3) {
                PaperButton("養成了", fullWidth: true) {}
                GhostButton("還沒") {}
            }
            // 架子牆矮櫃上的兩片：抽屜面板（寬 68）、貼紙小櫃門 3 張與 2 張（第二扇只拿到一張，另一格空著）
            HStack(spacing: Sp.s2) {
                CabinetDrawer {}
                    .frame(width: RoomSize.lowDrawer)
                StickerDoor(ids: ["node30", "node7", "node1"], slots: 3) {}
                StickerDoor(ids: ["return1"], slots: 2) {}
                Spacer(minLength: 0)
            }
        }
        .padding(Sp.s3)
        .background {
            Image("Home-Front")
                .resizable()
                .scaledToFill()
        }
        .clipped()
    }
}

/// 第二張：架子牆與月曆牆的
private struct RoomKitSheetB: View {
    private let shell: Color = SlimeShape.of(.taro).shell
    private let day = DayKey(year: 2026, month: 11, day: 28)

    private var cards: [Postcard?] {
        let got: [Postcard] = (0..<2).map { i in
            Postcard(spot: HomeSpot.all[i * 7], habit: ShotData.writeID, day: day.adding(-2 + i))
        }
        return RoomRule.corkboard(got, slots: RoomRule.corkRow)
    }

    private var letter: RoomLetter {
        RoomLetter.week(ReviewedWeek(end: day.adding(-6), number: 8, leaves: []))
    }

    var body: some View {
        RoomWall {
            VStack(alignment: .leading, spacing: Sp.s4) {
                Corkboard(cards: cards, isNew: { RoomRule.isNew($0, today: day) }, onCard: { _ in }, onAll: {})
                HatRack(items: [Wardrobe.all[0], nil, Wardrobe.all[2], Wardrobe.all[4]], labels: true,
                        picked: Wardrobe.all[2].id) { _ in }
                shelf
                calendar
                HStack(alignment: .top, spacing: Sp.s2) {
                    LetterStack(top: letter, count: 3, jelly: shell) {}
                    VStack(spacing: Sp.s1) {
                        StrawHatHook(done: 0.55, width: 96) {}
                        StrawHat(done: 1, width: 72)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, Sz.screenMargin)
            .padding(.top, Sp.s12 + Sp.s5)
        }
        .overlay(alignment: .bottomLeading) {
            StorageBox {}
                .padding(.leading, RoomSize.boxLeft)
                .padding(.bottom, Sp.s12)
        }
        .ignoresSafeArea()
    }

    private var shelf: some View {
        let look = SlimeLook(kind: .mint, stage: .adult, ease: 0.6, traits: [])
        let seat: CGFloat = FarmSize.seat(slot: RoomRule.seatGraduate, tallest: FarmSize.graduateTallest, crowned: false)
        return RoomShelf(seat: seat) {
            ShelfSeat(look: look, slot: RoomRule.seatGraduate, tallest: FarmSize.graduateTallest, asleep: false, crowned: false) {
                Text("薄荷 · 做了 6 天")
                    .domyType(Ty.footnote)
                    .foregroundStyle(Theme.sub)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: RoomRule.seatRaising)
            KeepsakeImage(item: .shell, side: RoomRule.seatThing - Sp.s4)
                .frame(width: RoomRule.seatThing, height: seat, alignment: .bottom)
        }
    }

    private var calendar: some View {
        WallCalendar(flipTitle: "翻下一頁", onFlip: {}) {
            HStack {
                Text("11 月")
                    .domyType(Ty.title3)
                    .foregroundStyle(Theme.ink)
                Spacer()
                Text("這個月 13 天")
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
            }
            .padding(.horizontal, Sp.s4)
            .frame(height: RoomSize.monthRow)
        }
        .padding(.horizontal, RoomSize.calendarSide - Sz.screenMargin)
    }
}
