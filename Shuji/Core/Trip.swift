import Foundation

// 帶東西出門（docs/史萊姆-帶東西出門-規格.md）：窗外撿到的東西，出遠門時放進便當，換不同的明信片。
// 全部是純函式。存檔只記「哪天出發、去哪、每個便當放了什麼」；到家那天、有哪些東西、看過哪些故事都從紀錄算。

enum TripRule {
    /// 一趟幾個便當
    static let lunches = 2
    /// 手上有幾樣東西，氣球才會來
    static let least = 2
    /// 回家之後歇幾天氣球再來
    static let rest = 14
    /// 停了超過幾天，下一次做完就回家（跟 longAbsence 一樣）
    static let tooLong = 14
    /// 挑東西最多擺幾樣
    static let shown = 3
    /// 去得了的地方
    static let places: [HomeView] = [.jingyu, .shancheng]
}

// MARK: - 東西

/// 編號（rawValue）會進存檔，不准改、不准刪
enum Keepsake: String, Codable, CaseIterable {
    case leaf, petal, shell, ginkgo, sock, cloud, snowball, flag, lantern, star

    var name: String {
        switch self {
        case .leaf: return "大葉子"
        case .petal: return "花瓣"
        case .shell: return "貝殼"
        case .ginkgo: return "銀杏葉"
        case .sock: return "襪子"
        case .cloud: return "一罐雲"
        case .snowball: return "雪球"
        case .flag: return "冰旗"
        case .lantern: return "燈籠"
        case .star: return "海星"
        }
    }

    var image: String { "Trip-\(rawValue)" }

    /// 窗外撿得到的在哪個落腳處（HomeSpot.id）；遠門才有的是 nil
    var spot: String? {
        switch self {
        case .leaf: return "daotian.palm"
        case .petal: return "yinghua.petal"
        case .shell: return "haibian.shell"
        case .ginkgo: return "yinxing.leaves"
        case .sock: return "dingceng.line"
        case .cloud: return "yundao.sea"
        case .snowball: return "xueye.snowman"
        case .flag: return "baobing.flag"
        case .lantern, .star: return nil
        }
    }

    /// 第一次從哪個遠門帶回來
    var from: HomeView? {
        switch self {
        case .lantern: return .shancheng
        case .star: return .jingyu
        default: return nil
        }
    }

    static func at(_ spot: String) -> Keepsake? { allCases.first { $0.spot == spot } }
    static func gift(of place: HomeView) -> Keepsake? { allCases.first { $0.from == place } }
}

// MARK: - 故事

struct FarStory: Equatable {
    /// HomeSpot.id
    var spot: String
    var line: String
}

enum FarStories {
    static func title(_ place: HomeView) -> String {
        place == .jingyu ? "鯨魚那邊" : place.title
    }

    /// 帶了那樣東西去那個地方；從那裡來的東西沒有
    static func story(_ item: Keepsake, at place: HomeView) -> FarStory? {
        switch place {
        case .jingyu: return whale(item)
        case .shancheng: return town(item)
        default: return nil
        }
    }

    /// 只放地瓜，三句輪流
    static func plain(_ place: HomeView, _ n: Int) -> FarStory? {
        let list: [FarStory]
        switch place {
        case .jingyu:
            list = [FarStory(spot: "jingyu.fish", line: "跟著魚群排隊，排到最後也不知道在排什麼。"),
                    FarStory(spot: "jingyu.star", line: "地瓜分海星一口。牠沒說話，可是吃完了。"),
                    FarStory(spot: "jingyu.coral", line: "躺在珊瑚裡，旁邊那位打呼很大聲。")]
        case .shancheng:
            list = [FarStory(spot: "shancheng.eaves", line: "屋頂漏水。我坐在漏的地方，剛好塞住。"),
                    FarStory(spot: "shancheng.awning", line: "老闆問我要買什麼。我說我在等雨停。"),
                    FarStory(spot: "shancheng.far", line: "數窗戶，亮的有七扇。後來又關了一扇。")]
        default:
            return nil
        }
        return list[max(0, n) % list.count]
    }

    private static func whale(_ item: Keepsake) -> FarStory? {
        switch item {
        case .leaf: return FarStory(spot: "jingyu.fish", line: "把葉子舉起來當傘，整群魚都躲進來。海裡又沒下雨。")
        case .petal: return FarStory(spot: "jingyu.whale", line: "牠一噴水，花瓣就飛走了。追了好久。")
        case .shell: return FarStory(spot: "jingyu.coral", line: "寄居蟹的表哥住這裡。牠看了看貝殼，說太小，還我了。")
        case .ginkgo: return FarStory(spot: "jingyu.star", line: "拿葉子搔海星，五隻腳一起縮起來。原來牠醒著。")
        case .sock: return FarStory(spot: "jingyu.coral", line: "襪子掛在珊瑚上晾。晾了一天，更濕。")
        case .cloud: return FarStory(spot: "jingyu.jelly", line: "水母以為罐子裡是牠親戚，聊了一個下午。")
        case .snowball: return FarStory(spot: "jingyu.jelly", line: "雪球一下水就不見了。水母說牠有看到，沒說在哪。")
        case .flag: return FarStory(spot: "jingyu.fish", line: "旗子一插，魚排了一長條。我沒有冰可以賣。")
        case .lantern: return FarStory(spot: "jingyu.whale", line: "這裡好暗。提起燈籠，才看到旁邊有一隻鯨魚。")
        case .star: return nil
        }
    }

    private static func town(_ item: Keepsake) -> FarStory? {
        switch item {
        case .leaf: return FarStory(spot: "shancheng.eaves", line: "整條街都在下雨，只有我這一塊沒有。")
        case .petal: return FarStory(spot: "shancheng.stairs", line: "石階有水流下來，花瓣比我先到樓下。")
        case .shell: return FarStory(spot: "shancheng.stairs", line: "把貝殼放在耳朵旁邊，樓下的雨聲變成海浪。我好像沒有耳朵。")
        case .ginkgo: return FarStory(spot: "shancheng.awning", line: "有一隻貓追著葉子跑，跑過三家店。老闆都認識牠。")
        case .sock: return FarStory(spot: "shancheng.eaves", line: "屋頂漏水，拿襪子塞住了。晚上有人來敲門，問另一隻在哪。")
        case .cloud: return FarStory(spot: "shancheng.far", line: "打開罐子看一下，雨就變大了。趕快蓋回去。")
        case .snowball: return FarStory(spot: "shancheng.awning", line: "下雨天抱著雪球，大家都讓我先走。")
        case .flag: return FarStory(spot: "shancheng.awning", line: "在雨棚下插旗子，有人來問有沒有熱的。")
        case .star: return FarStory(spot: "shancheng.lantern", line: "第三盞燈籠壞了，海星掛上去，遠遠看差不多。")
        case .lantern: return nil
        }
    }
}

// MARK: - 存檔

/// 一個便當。item 是 nil 就是只放地瓜
struct Lunch: Codable, Equatable {
    var day: DayKey
    var item: Keepsake?
}

/// 一趟遠門
struct Trip: Codable, Equatable {
    var habit: String
    var start: DayKey
    /// HomeView.rawValue
    var place: String
    var packs: [Lunch] = []
    /// 看過幾張明信片。nil 當成 0
    var seen: Int? = nil

    var view: HomeView? { HomeView(rawValue: place) }
}

/// 遠門寄回來的一張
struct FarCard: Identifiable, Equatable {
    var habit: String
    var start: DayKey
    /// 做到、寄了便當的那天
    var day: DayKey
    var place: HomeView
    var item: Keepsake?
    var story: FarStory
    var id: String { "\(habit)/\(day.string)" }
}

// MARK: - 算

extension AppState {
    /// 寄出去的便當是哪幾天：出發之後做過的，補記的不算。
    /// 滿兩個就停；隔了太久才做的那一次也停（那次之後就回家）
    private func lunchDays(_ trip: Trip, today: DayKey) -> (days: [DayKey], done: Bool) {
        var days = Set<DayKey>()
        for r in records where r.habit == trip.habit && r.isActive {
            guard r.kind == .done, r.source != .backfill, r.day > trip.start, r.day <= today else { continue }
            days.insert(r.day)
        }
        let fed: [DayKey] = days.sorted()
        var out: [DayKey] = []
        var last: DayKey = trip.start
        for d in fed {
            out.append(d)
            if out.count >= TripRule.lunches || DayKey.days(from: last, to: d) > TripRule.tooLong { return (out, true) }
            last = d
        }
        return (out, false)
    }

    /// 到家那天：最後一個便當的隔天。還不知道是 nil
    func tripHome(_ trip: Trip, today: DayKey) -> DayKey? {
        let l = lunchDays(trip, today: today)
        return l.done ? l.days.last?.adding(1) : nil
    }

    /// 現在在外面的那一趟，一次最多一趟。收起來、畢業的習慣不算在外面
    func currentTrip(today: DayKey) -> Trip? {
        let raising: Set<String> = Set(growing.map(\.id))
        return trips.last { trip in
            guard trip.start <= today, raising.contains(trip.habit) else { return false }
            guard let home = tripHome(trip, today: today) else { return true }
            return home > today
        }
    }

    func isTraveling(_ habitID: String, today: DayKey) -> Bool { currentTrip(today: today)?.habit == habitID }

    /// 手上有的東西，先拿到的在前。今天撿的明天才有
    func keepsakes(today: DayKey) -> [Keepsake] {
        var got: [(item: Keepsake, day: DayKey)] = []
        for o in outings where o.day < today {
            if let item = Keepsake.at(o.spot) { got.append((item: item, day: o.day.adding(1))) }
        }
        for trip in trips {
            if let home = tripHome(trip, today: today), home <= today, let place = trip.view, let item = Keepsake.gift(of: place) {
                got.append((item: item, day: home))
            }
        }
        var seen = Set<Keepsake>()
        // 同一天的照原本的先後，每次算都一樣
        return got.enumerated()
            .sorted { ($0.element.day.dayNumber, $0.offset) < ($1.element.day.dayNumber, $1.offset) }
            .map { $0.element.item }
            .filter { seen.insert($0).inserted }
    }

    /// 這個落腳處還有東西可以撿嗎。撿到以後（含今天剛撿到的）就不畫了
    func keepsakeLeft(at spot: String) -> Keepsake? {
        guard let item = Keepsake.at(spot), !outings.contains(where: { $0.spot == spot }) else { return nil }
        return item
    }

    /// 帶去過那個地方的東西（今天放的也算）
    private func told(_ place: HomeView, today: DayKey) -> Set<Keepsake> {
        var out = Set<Keepsake>()
        for trip in trips where trip.view == place {
            let days: [DayKey] = lunchDays(trip, today: today).days
            for p in trip.packs where days.contains(p.day) {
                if let item = p.item { out.insert(item) }
            }
        }
        return out
    }

    private func untold(_ place: HomeView, today: DayKey) -> [Keepsake] {
        let done: Set<Keepsake> = told(place, today: today)
        return keepsakes(today: today).filter { !done.contains($0) && FarStories.story($0, at: place) != nil }
    }

    /// 氣球來了的話可以去哪；空的就是氣球沒來。outside 是這週窗外那一扇，已經在眼前的不列
    func tripPlaces(today: DayKey, outside: HomeView?) -> [HomeView] {
        guard currentTrip(today: today) == nil, keepsakes(today: today).count >= TripRule.least else { return [] }
        let home: DayKey? = trips.compactMap { tripHome($0, today: today) }.max()
        if let home, DayKey.days(from: home, to: today) < TripRule.rest { return [] }
        return TripRule.places.filter { $0 != outside && !untold($0, today: today).isEmpty }
    }

    /// 氣球是今天才來的：昨天還沒有。「氣球來了。」只在這一天說
    func balloonCame(today: DayKey, outside: HomeView?) -> Bool {
        !tripPlaces(today: today, outside: outside).isEmpty && tripPlaces(today: today.adding(-1), outside: nil).isEmpty
    }

    /// 停了太久、牠自己搭氣球回來的那天
    func rodeHome(_ habitID: String, today: DayKey) -> Bool {
        guard let trip = trips.last(where: { $0.habit == habitID }), tripHome(trip, today: today) == today else { return false }
        let days: [DayKey] = lunchDays(trip, today: today).days
        guard let last = days.last else { return false }
        return DayKey.days(from: days.dropLast().last ?? trip.start, to: last) > TripRule.tooLong
    }

    /// 今天放進便當的那樣，窗台上先不擺
    func packedToday(_ today: DayKey) -> Keepsake? {
        currentTrip(today: today)?.packs.first { $0.day == today }?.item
    }

    /// 今天做過了、便當還沒決定放什麼
    func lunchWaiting(_ habitID: String, today: DayKey) -> Bool {
        guard let trip = currentTrip(today: today), trip.habit == habitID else { return false }
        return lunchDays(trip, today: today).days.contains(today) && !trip.packs.contains { $0.day == today }
    }

    /// 便當可以放的，沒帶去過那裡的排前面
    func lunchChoices(today: DayKey) -> [Keepsake] {
        guard let place = currentTrip(today: today)?.view else { return [] }
        let fresh: [Keepsake] = untold(place, today: today)
        let again: [Keepsake] = keepsakes(today: today).filter { !fresh.contains($0) && FarStories.story($0, at: place) != nil }
        return Array((fresh + again).prefix(TripRule.shown))
    }

    /// 遠門寄回來的，照日子。今天寄的明天才有
    func farCards(today: DayKey) -> [FarCard] {
        var plains: [HomeView: Int] = [:]
        var out: [FarCard] = []
        for trip in trips {
            guard let place = trip.view else { continue }
            for day in lunchDays(trip, today: today).days where day < today {
                let item: Keepsake? = trip.packs.first { $0.day == day }?.item
                var story: FarStory? = item.flatMap { FarStories.story($0, at: place) }
                if story == nil {
                    story = FarStories.plain(place, plains[place, default: 0])
                    plains[place, default: 0] += 1
                }
                guard let story else { continue }
                out.append(FarCard(habit: trip.habit, start: trip.start, day: day, place: place, item: item, story: story))
            }
        }
        return out
    }

    /// 還沒看過的最新一張
    func newFarCard(_ habitID: String, today: DayKey) -> FarCard? {
        guard let trip = trips.last(where: { $0.habit == habitID }) else { return nil }
        let cards: [FarCard] = farCards(today: today).filter { $0.habit == habitID && $0.start == trip.start }
        return cards.count > (trip.seen ?? 0) ? cards.last : nil
    }

    /// 這張是到家那天的，而且那樣東西是這一趟才有的
    func giftWith(_ card: FarCard, today: DayKey) -> Keepsake? {
        guard let i = trips.firstIndex(where: { $0.habit == card.habit && $0.start == card.start }),
              tripHome(trips[i], today: today) == card.day.adding(1),
              !trips[..<i].contains(where: { $0.place == trips[i].place && tripHome($0, today: today) != nil })
        else { return nil }
        return Keepsake.gift(of: card.place)
    }
}
