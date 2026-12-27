import XCTest
import SwiftUI
import UIKit
@testable import Shuji

/// 成就徽章總覽（2026-12-27 貼紙改素徽章）。16 枚各三種尺寸，淺深色各一張：
///   Badge-Sheet(-Dark)
///     第 1 排：44 點（櫃門、架子牆上的大小），16 枚
///     第 2 排：72 點、還沒拿到的樣子（剪影加進度環），前 8 枚
///     第 3、4 排：72 點，16 枚
///     再下面：160 點（成就詳情的大小），16 枚，最後多一枚不認得的代號（保底圖樣）
/// 一張手機畫面放不下 16 枚 160 點的，所以這張的視窗比手機大（900×1160）。拍法用 RoomShotKit.swift 的 RoomShot。
@MainActor
final class BadgeShots: XCTestCase {
    private static let sheet = CGSize(width: 900, height: 1160)

    func testBadgeSheet() throws {
        try RoomShot.pair("Badge-Sheet", size: BadgeShots.sheet, settle: 1.0,
                          make: { try RoomShot.store(ShotData.state()) }) { _ in
            BadgeSheet()
        }
    }
}

private struct BadgeSheet: View {
    private let ids: [String] = ShujiAchievements.all.map { $0.id }
    private let locked: [VeggieAchievement] = Array(ShujiAchievements.all.prefix(8))

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            grid(ids, size: 44, perRow: 16, gap: 8)
            lockedRow
            grid(ids, size: 72, perRow: 8, gap: 12)
            grid(ids + ["沒有這個代號"], size: 160, perRow: 5, gap: 12)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.wall.ignoresSafeArea())
    }

    private var lockedRow: some View {
        HStack(spacing: 12) {
            ForEach(0..<locked.count, id: \.self) { i in
                StickerView(item: locked[i], got: false, size: 72, progress: VeggieProgress(value: 1, goal: 3))
            }
        }
    }

    private func grid(_ list: [String], size: CGFloat, perRow: Int, gap: CGFloat) -> some View {
        var rows: [[String]] = []
        var start: Int = 0
        while start < list.count {
            let end: Int = min(start + perRow, list.count)
            rows.append(Array(list[start..<end]))
            start = end
        }
        let fixed: [[String]] = rows
        return VStack(alignment: .leading, spacing: gap) {
            ForEach(0..<fixed.count, id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(fixed[r], id: \.self) { id in
                        StickerArt(id: id)
                            .frame(width: size, height: size)
                    }
                }
            }
        }
    }
}
