import Foundation

/// 版本號逐段比數字：1.10 比 1.9 新，1.2 等於 1.2.0
enum AppVersion {
    /// 左邊比右邊新是 orderedDescending。有任何一段不是數字就比不了，回 nil（呼叫的人當成「不提示」）
    static func compare(_ left: String, _ right: String) -> ComparisonResult? {
        guard let one = parts(left), let two = parts(right) else { return nil }
        for index in 0 ..< max(one.count, two.count) {
            let here = index < one.count ? one[index] : 0
            let there = index < two.count ? two[index] : 0
            if here != there {
                return here > there ? .orderedDescending : .orderedAscending
            }
        }
        return .orderedSame
    }

    static func isNewer(_ left: String, than right: String) -> Bool {
        compare(left, right) == .orderedDescending
    }

    /// 最後一段加一（「模擬有新版本」用）；不是數字的版本照原樣回
    static func bumped(_ version: String) -> String {
        guard var pieces = parts(version), let last = pieces.popLast() else { return version }
        pieces.append(last + 1)
        return pieces.map(String.init).joined(separator: ".")
    }

    /// 每段都要是非空的純數字（不收正負號、空白、全形數字），不然整個當作比不了
    private static func parts(_ text: String) -> [Int]? {
        let digits = UInt8(ascii: "0") ... UInt8(ascii: "9")
        var made: [Int] = []
        for piece in text.split(separator: ".", omittingEmptySubsequences: false) {
            guard !piece.isEmpty, piece.utf8.allSatisfy({ digits.contains($0) }), let number = Int(piece) else { return nil }
            made.append(number)
        }
        return made
    }
}
