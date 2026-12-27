import Foundation

// 牠的穿戴目錄（docs/完整版買斷-規格.md 第 4 項、docs/外觀與擺飾-素材盤點.md）。
// 三格各 4 件，一共 12 件。2026-12-27 起：4 件玩得到（做到第 7、21、45 天、有一隻畢業，WearRule.swift），
// 其餘 8 件是完整版的；買了完整版 12 件全部有。不做抽。
// 圖是 .uiux/外觀與佈置-2026-12-25/穿戴.py 出的（Assets 的 Outfit/Outfit-<id>），app 和小工具各放一份。
// 存檔存的是每一件的 id（SlimeBirth.outfit，FullNine.swift）；id 定了就不改，改了舊存檔會對不到。
// 這裡只有資料和純函式；怎麼畫在 Shuji/Views/SlimeArt.swift 的 SlimeDraw.details()。

/// 穿戴的三格
enum OutfitSlot: String, CaseIterable, Identifiable {
    case hat, head, face

    var id: String { rawValue }

    /// 換裝頁每一排上面的字
    var title: String {
        switch self {
        case .hat: return "帽子"
        case .head: return "頭上"
        case .face: return "臉上"
        }
    }
}

/// 一件穿戴
struct OutfitItem: Identifiable, Equatable {
    /// 存檔存這個
    var id: String
    var name: String
    var slot: OutfitSlot
    /// 圖名（Assets）。圖是 80×80 個單位的畫布，原點在正中間
    var image: String
    /// 深色身體（黑曜石）換這一張：鏡框、鬍子改成淺色。沒有另一張的是 nil
    var lightImage: String? = nil
    /// 這一件實際畫在畫布的哪裡（單位，原點在畫布正中間）：左、上、右、下。換裝頁的小格子照這個裁
    var box: [Double]
}

enum Wardrobe {
    /// 圖的畫布一邊幾個單位（單位是身體寬的 1/100）
    static let canvas: Double = 80
    /// 臉上的圖是照這個眼距畫的，畫的時候照那隻實際的眼距縮放
    static let faceGap: Double = 24.5

    /// 全部 12 件，照換裝頁排的順序
    static let all: [OutfitItem] = [
        OutfitItem(id: "hat-knit", name: "毛線帽", slot: .hat, image: "Outfit-hat-knit", box: [-22.0, -25.2, 22.0, 6.6]),
        OutfitItem(id: "hat-beret", name: "貝雷帽", slot: .hat, image: "Outfit-hat-beret", box: [-21.8, -23.2, 24.8, 4.8]),
        OutfitItem(id: "hat-party", name: "派對帽", slot: .hat, image: "Outfit-hat-party", box: [-11.0, -25.3, 11.0, 2.0]),
        OutfitItem(id: "hat-chef", name: "廚師帽", slot: .hat, image: "Outfit-hat-chef", box: [-17.0, -24.7, 17.0, 3.9]),
        OutfitItem(id: "head-bow", name: "蝴蝶結", slot: .head, image: "Outfit-head-bow", box: [-14.1, -7.7, 13.2, 4.3]),
        OutfitItem(id: "head-crown", name: "小皇冠", slot: .head, image: "Outfit-head-crown", box: [-13.3, -12.0, 11.3, 4.1]),
        OutfitItem(id: "head-cherry", name: "櫻桃", slot: .head, image: "Outfit-head-cherry", box: [-10.8, -18.8, 13.0, 3.9]),
        OutfitItem(id: "head-star", name: "星星髮夾", slot: .head, image: "Outfit-head-star", box: [-10.1, -15.6, 9.1, 4.7]),
        OutfitItem(id: "face-glasses", name: "圓眼鏡", slot: .face, image: "Outfit-face-glasses",
                   lightImage: "Outfit-face-glasses-light", box: [-21.1, -8.9, 21.1, 8.9]),
        OutfitItem(id: "face-shades", name: "墨鏡", slot: .face, image: "Outfit-face-shades",
                   lightImage: "Outfit-face-shades-light", box: [-21.6, -6.4, 21.6, 7.7]),
        OutfitItem(id: "face-bandage", name: "OK 繃", slot: .face, image: "Outfit-face-bandage", box: [4.3, -22.2, 18.7, -12.8]),
        OutfitItem(id: "face-mustache", name: "小鬍子", slot: .face, image: "Outfit-face-mustache",
                   lightImage: "Outfit-face-mustache-light", box: [-14.2, 7.1, 14.2, 13.8]),
    ]

    /// 某一格的 4 件
    static func items(_ slot: OutfitSlot) -> [OutfitItem] { all.filter { $0.slot == slot } }

    /// 用 id 找。nil、不認得的（別的版本存的）都是 nil
    static func item(_ id: String?) -> OutfitItem? {
        guard let id else { return nil }
        return all.first { $0.id == id }
    }

    /// 這一格要畫哪一張圖。id 不認得、放錯格（帽子的 id 存在臉上那格）都不畫。
    /// light: 這隻的身體是深色的，有淺色版的就用淺色版
    static func image(_ id: String?, slot: OutfitSlot, light: Bool = false) -> String? {
        guard let item = item(id), item.slot == slot else { return nil }
        if light, let other = item.lightImage { return other }
        return item.image
    }

    /// 身體是深色的那幾隻（深色鏡框、鬍子在牠臉上看不見）。現在只有黑曜石
    static func lightInk(_ kind: SlimeKind) -> Bool { kind == .xiancao }
}

extension SlimeOutfit {
    /// 某一格戴的 id
    subscript(slot: OutfitSlot) -> String? {
        get {
            switch slot {
            case .hat: return hat
            case .head: return head
            case .face: return face
            }
        }
        set {
            switch slot {
            case .hat: hat = newValue
            case .head: head = newValue
            case .face: face = newValue
            }
        }
    }

    /// 只留目錄裡有、而且放對格的。別的版本存的、壞掉的 id 都拿掉
    var known: SlimeOutfit {
        var out = SlimeOutfit()
        for slot in OutfitSlot.allCases {
            if let item = Wardrobe.item(self[slot]), item.slot == slot { out[slot] = item.id }
        }
        return out
    }

    /// 頭上有沒有東西（帽子或頭上的小東西）：有的話牠頭上要多留一截，才不會撞到上面的字
    var onTop: Bool {
        let now: SlimeOutfit = known
        return now.hat != nil || now.head != nil
    }

    /// 讀屏念的：「戴著毛線帽、圓眼鏡」。什麼都沒戴是 nil
    var spoken: String? {
        let names: [String] = OutfitSlot.allCases.compactMap { slot -> String? in
            guard let item = Wardrobe.item(self[slot]), item.slot == slot else { return nil }
            return item.name
        }
        return names.isEmpty ? nil : "戴著" + names.joined(separator: "、")
    }
}

extension SlimeLook {
    /// 畫面上真的要畫的穿戴。full 是完整版能不能用（Purchases.shared.can(.outfit)）：
    /// 沒買、退款了只畫玩到的那幾件（gifts，WearRule.swift），其他的不畫，存檔裡的留著。蛋沒有頭也沒有眼睛，不穿
    func worn(full: Bool) -> SlimeOutfit? {
        guard stage != .egg, let outfit else { return nil }
        let known: SlimeOutfit = outfit.known
        let now: SlimeOutfit = full ? known : known.kept(gifts)
        return now.isEmpty ? nil : now
    }

    /// 戴著帽子或頭上的小東西：牠頭上要多留 SlimeView.headroom 那一截（大家頁的架子、牠的卡、今天頁都看這個）
    func topped(full: Bool) -> Bool { worn(full: full)?.onTop ?? false }
}

extension Store {
    /// 換裝：存這一隻三格各戴什麼。不認得的 id 不存；三格都沒戴就清成 nil。
    /// 能不能換（完整版）由畫面先看過，這裡只管存
    func setOutfit(_ habitID: String, to outfit: SlimeOutfit) {
        // 還沒派到的先補，才有地方記
        if !state.slimes.contains(where: { $0.habit == habitID }) { state.ensureSlimes() }
        guard let i: Int = state.slimes.firstIndex(where: { $0.habit == habitID }) else { return }
        let clean: SlimeOutfit = outfit.known
        let next: SlimeOutfit? = clean.isEmpty ? nil : clean
        guard state.slimes[i].outfit != next else { return }
        state.slimes[i].outfit = next
        save()
    }
}
