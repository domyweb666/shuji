import Foundation

// 完整版九項要存的東西（docs/完整版買斷-規格.md）。這裡只有型別，畫面與規則在各自那一包。
// 全部是選填：舊存檔、舊備份沒有這些鍵，讀進來就是 nil 或預設值。
// 掛在哪：
// - SlimeBirth.outfit      每隻的穿戴（第 4 項）
// - AppState.farmLayout    大家頁佈置（第 5 項）
// - Habit.health           健康 App 幫忙記（第 6 項）
// - Settings.streakOn      連續天數開關，預設開（第 7 項）
// - RecordSource.widget／watch／health  這一筆是小工具、手錶、健康 App 記的（第 1、3、6 項）

// MARK: - 穿戴

/// 牠身上戴的：帽子、頭上的小東西、臉上的小東西，各一格。存的是那一件的 id，沒戴是 nil。
/// 買了又退款也留著，畫不畫看 Purchases.shared.can(.outfit)；玩到的那 4 件沒買也畫（WearRule.swift）；收掉的那幾件（Wardrobe.retiredIDs）存檔裡留著，但不畫
struct SlimeOutfit: Codable, Equatable {
    var hat: String? = nil
    var head: String? = nil
    var face: String? = nil

    /// 三格都沒戴
    var isEmpty: Bool { hat == nil && head == nil && face == nil }

    init(hat: String? = nil, head: String? = nil, face: String? = nil) {
        self.hat = hat
        self.head = head
        self.face = face
    }

    enum CodingKeys: String, CodingKey { case hat, head, face }

    /// 哪一格讀不出來就當沒戴，不讓整隻史萊姆讀失敗
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hat = try? c.decodeIfPresent(String.self, forKey: .hat)
        head = try? c.decodeIfPresent(String.self, forKey: .head)
        face = try? c.decodeIfPresent(String.self, forKey: .face)
    }
}

// MARK: - 大家頁佈置

/// 架上擺的東西從哪來
enum FarmDecorSource: String, Codable {
    /// 出遠門帶回來的紀念品（item 是 Keepsake.rawValue）
    case keepsake
    /// 完整版一買就有的擺飾（item 是擺飾的 id）
    case decor
}

/// 架上擺的一樣東西
struct FarmDecor: Codable, Equatable, Identifiable {
    var id: String
    var source: FarmDecorSource
    /// 哪一樣：Keepsake.rawValue 或擺飾的 id
    var item: String
    /// 擺在第幾格。格子怎麼編由佈置那一包定
    var slot: Int
}

/// 大家頁自己排的樣子。沒排過是 nil（AppState.farmLayout），畫面照程式自動排。
/// 買了又退款也留著，畫面回到自動排
struct FarmLayout: Codable, Equatable {
    /// 牠們的位置順序（習慣 id）。沒列到的照原本的順序排在後面
    var order: [String] = []
    /// 架上擺的東西
    var decor: [FarmDecor] = []

    init(order: [String] = [], decor: [FarmDecor] = []) {
        self.order = order
        self.decor = decor
    }

    enum CodingKeys: String, CodingKey { case order, decor }

    /// 某一樣讀不出來只丟那一樣
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let ids: [String]? = try? c.decodeIfPresent([String].self, forKey: .order)
        order = ids ?? []
        let things: [Lenient<FarmDecor>]? = try? c.decodeIfPresent([Lenient<FarmDecor>].self, forKey: .decor)
        decor = things?.compactMap(\.value) ?? []
    }
}

// MARK: - 健康 App

/// 健康 App 幫忙記的種類，只做這兩種
enum HealthKind: String, Codable, CaseIterable {
    /// 走路滿幾步
    case steps
    /// 睡滿幾小時（算昨晚，記在起床那一天）
    case sleep
}

/// 這個習慣交給健康 App 記：當天達標就記今天做了。沒設是 nil（Habit.health）
struct HealthLink: Codable, Equatable {
    var kind: HealthKind
    /// 門檻：steps 是步數，sleep 是小時
    var goal: Double
    /// 哪一天開始交給健康 App 的。這天之前的日子不補記；舊資料沒有就從種下去那天算
    var since: DayKey? = nil
}
