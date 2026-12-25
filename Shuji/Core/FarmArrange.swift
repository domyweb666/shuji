import Foundation

// 大家頁佈置的規則（docs/完整版買斷-規格.md 第 5 項）：牠們排的順序、架上擺的東西。
// 全部是純函式；存的是 AppState.farmLayout（型別在 FullNine.swift），畫面在 Views/FarmDecorate.swift。
// 沒買完整版、退款：畫面照程式自動排（不看 farmLayout），存檔裡擺好的留著，買回來原樣出現。

/// 一買就有的擺飾（10 件）。圖是寫實質感的那一批：5 件本來就在今天頁的窗台，
/// 4 件從捏捏史萊姆搬來、1 件相框是窗框加窗景拼的（.uiux/外觀與佈置-2026-12-25/擺飾.py）
struct DecorItem: Identifiable, Equatable {
    /// 存檔存這個（FarmDecor.item）
    var id: String
    var name: String
    /// 圖名（Assets），白天夜晚各一張，系統切深色自己換
    var image: String
    /// 在架上畫多大（點）
    var width: Double
    var height: Double
    /// 吊著的（風鈴、晴天娃娃）：掛在上一層木板底下，不是放在木板上
    var hanging: Bool = false
}

enum DecorCatalog {
    /// 一格寬 101（375 寬的手機），最寬的布墊 84 放得下；一層高 80，最高的吊飾 75 放得下
    static let all: [DecorItem] = [
        DecorItem(id: "plant", name: "盆栽", image: "Decor-Plant", width: 44, height: 60),
        DecorItem(id: "books", name: "書", image: "Home-Books", width: 78, height: 53),
        DecorItem(id: "candle", name: "小燈", image: "Home-Candle", width: 43, height: 45),
        DecorItem(id: "frame", name: "相框", image: "Decor-Frame", width: 50, height: 61),
        DecorItem(id: "jar", name: "玻璃罐", image: "Home-Jar", width: 48, height: 58),
        DecorItem(id: "pebbles", name: "石頭碗", image: "Decor-Pebbles", width: 48, height: 32),
        DecorItem(id: "bowl", name: "陶碗", image: "Decor-Bowl", width: 71, height: 50),
        DecorItem(id: "cloth", name: "布墊", image: "Home-Cloth", width: 84, height: 37),
        DecorItem(id: "bell", name: "風鈴", image: "Home-Bell", width: 30, height: 75, hanging: true),
        DecorItem(id: "teru", name: "晴天娃娃", image: "Decor-Teru", width: 42, height: 67, hanging: true),
    ]

    static func item(_ id: String) -> DecorItem? { all.first { $0.id == id } }
}

/// 能擺上架的一樣東西：擺飾，或出遠門帶回來的紀念品
struct FarmThing: Identifiable, Equatable {
    var source: FarmDecorSource
    /// 擺飾的 id 或 Keepsake.rawValue
    var item: String
    var name: String
    var hanging: Bool

    /// 同一樣東西只有一個，所以這個也是 FarmDecor.id
    var id: String { FarmArrange.key(source, item) }
}

enum FarmArrange {
    // MARK: 格子

    /// slot 的編法（FarmDecor.slot）：擺東西的架子在「畢業的」下面，一共三層、一層三格，
    /// 由左到右、由上到下從 0 編到 8：
    ///     0 1 2
    ///     3 4 5
    ///     6 7 8
    /// 一格只放一樣，同一樣東西只能擺一個。
    /// 吊著的（風鈴、晴天娃娃）掛在上一層木板的底下，最上面那一層沒有木板可以掛，所以只能放 3 到 8。
    /// 畫面只畫到有東西的最後一層；編輯時三層都畫出來。
    static let columns: Int = 3
    static let rows: Int = 3
    static var slots: Int { columns * rows }

    static func row(_ slot: Int) -> Int { slot / columns }

    /// 這樣東西能不能放這一格
    static func fits(hanging: Bool, slot: Int) -> Bool {
        guard slot >= 0, slot < slots else { return false }
        return hanging ? row(slot) >= 1 : true
    }

    static func key(_ source: FarmDecorSource, _ item: String) -> String { "\(source.rawValue)-\(item)" }

    /// 認不認得這樣東西。擺飾看目錄；紀念品要是已經拿到的（owned）
    static func thing(_ source: FarmDecorSource, _ item: String, owned: [Keepsake]) -> FarmThing? {
        switch source {
        case .decor:
            guard let d = DecorCatalog.item(item) else { return nil }
            return FarmThing(source: .decor, item: d.id, name: d.name, hanging: d.hanging)
        case .keepsake:
            guard let k = owned.first(where: { $0.rawValue == item }) else { return nil }
            return FarmThing(source: .keepsake, item: k.rawValue, name: k.name, hanging: false)
        }
    }

    /// 全部能擺的：10 件擺飾，後面接已經拿到的紀念品
    static func everything(owned: [Keepsake]) -> [FarmThing] {
        let decor: [FarmThing] = DecorCatalog.all.map {
            FarmThing(source: .decor, item: $0.id, name: $0.name, hanging: $0.hanging)
        }
        let kept: [FarmThing] = owned.map {
            FarmThing(source: .keepsake, item: $0.rawValue, name: $0.name, hanging: false)
        }
        return decor + kept
    }

    /// 架上真的要畫的：第幾格放什麼。不認得的、還沒拿到的紀念品、格子不合的（超出範圍、吊飾放第一層）都不畫；
    /// 同一格、同一樣東西重複的只留前面那個
    static func shown(_ decor: [FarmDecor], owned: [Keepsake]) -> [Int: FarmThing] {
        var out: [Int: FarmThing] = [:]
        var used = Set<String>()
        for d in decor {
            guard let t = thing(d.source, d.item, owned: owned) else { continue }
            guard fits(hanging: t.hanging, slot: d.slot), out[d.slot] == nil, !used.contains(t.id) else { continue }
            out[d.slot] = t
            used.insert(t.id)
        }
        return out
    }

    /// 平常要畫幾層：到有東西的最後一層為止；什麼都沒擺是 0
    static func shownRows(_ shown: [Int: FarmThing]) -> Int {
        guard let last = shown.keys.max() else { return 0 }
        return row(last) + 1
    }

    /// 還沒擺上去的（托盤裡的）
    static func tray(_ decor: [FarmDecor], owned: [Keepsake]) -> [FarmThing] {
        let placed = Set(shown(decor, owned: owned).values.map(\.id))
        return everything(owned: owned).filter { !placed.contains($0.id) }
    }

    /// 這樣東西還能放哪幾格（空的、而且合規則的）
    static func openSlots(for thing: FarmThing, decor: [FarmDecor], owned: [Keepsake]) -> [Int] {
        let taken: [Int: FarmThing] = shown(decor, owned: owned)
        return (0..<slots).filter { fits(hanging: thing.hanging, slot: $0) && taken[$0] == nil }
    }

    /// 把一樣東西擺到某一格，回新的清單；不能放（吊飾放第一層、格子超出範圍）回 nil。
    /// 那一格已經有東西：這樣東西原本在架上、對方也放得進它原本那格，就兩個互換；不然對方回托盤。
    /// 順便把畫不出來的舊資料（重複的、不認得的）清掉，還沒拿回來的紀念品不動
    static func place(_ thing: FarmThing, at slot: Int, in decor: [FarmDecor], owned: [Keepsake]) -> [FarmDecor]? {
        guard fits(hanging: thing.hanging, slot: slot) else { return nil }
        var now: [Int: FarmThing] = shown(decor, owned: owned)
        let from: Int? = now.first(where: { $0.value.id == thing.id })?.key
        if from == slot { return nil }
        let other: FarmThing? = now[slot]
        if let from { now[from] = nil }
        now[slot] = thing
        if let other, let from, fits(hanging: other.hanging, slot: from) { now[from] = other }
        return rebuilt(now, keeping: decor, owned: owned)
    }

    /// 從架上拿掉（回托盤）
    static func remove(_ id: String, from decor: [FarmDecor], owned: [Keepsake]) -> [FarmDecor] {
        var now: [Int: FarmThing] = shown(decor, owned: owned)
        for (slot, t) in now where t.id == id { now[slot] = nil }
        return rebuilt(now, keeping: decor, owned: owned)
    }

    /// 照格子順序寫回清單。畫面上看不到、但之後可能回來的也留著：
    /// 紀念品是從紀錄算出來的，資料還原、換手機時可能晚一點才對得上
    private static func rebuilt(_ now: [Int: FarmThing], keeping old: [FarmDecor], owned: [Keepsake]) -> [FarmDecor] {
        var out: [FarmDecor] = now.keys.sorted().compactMap { slot -> FarmDecor? in
            guard let t = now[slot] else { return nil }
            return FarmDecor(id: t.id, source: t.source, item: t.item, slot: slot)
        }
        let ids = Set(out.map(\.id))
        let taken = Set(out.map(\.slot))
        for d in old where d.source == .keepsake {
            let known: Bool = Keepsake(rawValue: d.item) != nil
            let mine: Bool = owned.contains { $0.rawValue == d.item }
            if known, !mine, !ids.contains(d.id), !taken.contains(d.slot) { out.append(d) }
        }
        return out
    }

    // MARK: 牠們的順序

    /// 照自己排的順序：order 裡有的照 order，沒列到的（後來才養的）照原本的先後接在後面。
    /// order 裡已經不在的 id 不理
    static func sorted(_ ids: [String], by order: [String]) -> [String] {
        let have = Set(ids)
        var seen = Set<String>()
        var out: [String] = []
        for id in order where have.contains(id) && seen.insert(id).inserted { out.append(id) }
        for id in ids where seen.insert(id).inserted { out.append(id) }
        return out
    }

    /// 把一隻移到第 index 個（0 起算），其他的照原本的先後補上。id 不在裡面就原樣回去
    static func moved(_ id: String, to index: Int, in ids: [String]) -> [String] {
        guard let from = ids.firstIndex(of: id) else { return ids }
        var out: [String] = ids
        out.remove(at: from)
        out.insert(id, at: max(0, min(index, out.count)))
        return out
    }
}

extension AppState {
    /// 大家頁現在用的佈置。full 是完整版能不能用（Purchases.shared.can(.decor)）：沒買、退款是 nil，畫面照自動排
    func farmArrangement(full: Bool) -> FarmLayout? {
        full ? farmLayout : nil
    }
}

extension Store {
    /// 存大家頁的佈置。順序和東西都空的就清成 nil（回到自動排）。
    /// 能不能佈置（完整版）由畫面先看過，這裡只管存
    func setFarmLayout(_ layout: FarmLayout) {
        let next: FarmLayout? = layout.order.isEmpty && layout.decor.isEmpty ? nil : layout
        guard state.farmLayout != next else { return }
        state.farmLayout = next
        save()
    }
}
